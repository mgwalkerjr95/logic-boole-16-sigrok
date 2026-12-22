#!/bin/bash
# Builds libsigrok (with the Logic Boole 16 driver), sigrok's decoders, sigrok-cli and PulseView into ./prefix,
# from the commits in versions.sh.  The packages they need are installed already (see the workflow).
set -euo pipefail
cd "$(dirname "$0")"; here=$PWD; prefix=$here/prefix
. ./versions.sh
jobs=$(getconf _NPROCESSORS_ONLN)
export PKG_CONFIG_PATH=$prefix/lib/pkgconfig:${PKG_CONFIG_PATH:-}
qt=""
if [ -n "${CONDA_PREFIX:-}" ]; then                 # macos/packages.sh made this one
    export PKG_CONFIG_PATH=$PKG_CONFIG_PATH:$CONDA_PREFIX/lib/pkgconfig; qt=";$CONDA_PREFIX"
    export LDFLAGS="-Wl,-rpath,$CONDA_PREFIX/lib"; rpath=" $LDFLAGS"
elif [ "$(uname)" = Darwin ]; then
    export PKG_CONFIG_PATH=$PKG_CONFIG_PATH:$(brew --prefix glibmm@2.66)/lib/pkgconfig:$(brew --prefix libsigc++@2)/lib/pkgconfig
    qt=";$(brew --prefix qt);$(brew --prefix)"
fi
mkdir -p src
fetch() {   # folder repo commit
    [ -d src/$1/.git ] || git clone -q "$2" src/$1
    git -C src/$1 checkout -q "$3"
}
fetch libsigrok $LIBSIGROK_REPO $LIBSIGROK
fetch libsigrokdecode $DECODERS_REPO $DECODERS
fetch sigrok-cli $CLI_REPO $CLI
fetch pulseview $PULSEVIEW_REPO $PULSEVIEW

(cd src/libsigrok && ./autogen.sh && ./configure --prefix=$prefix --disable-all-drivers --enable-logic-boole-16 \
    --enable-demo --enable-cxx --disable-python --disable-ruby --disable-java \
    --without-libserialport --without-libftdi --without-libhidapi --without-libbluez --without-libnettle \
    --without-librevisa --without-libgpib --without-libieee1284 && make -j$jobs && make install)
(cd src/libsigrokdecode && ./autogen.sh && ./configure --prefix=$prefix && make -j$jobs && make install)
(cd src/sigrok-cli && ./autogen.sh && ./configure --prefix=$prefix LDFLAGS="-Wl,-rpath,$prefix/lib${rpath:-}" \
    && make -j$jobs && make install)
cmake -S src/pulseview -B build-pv -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$prefix \
    -DCMAKE_PREFIX_PATH="$prefix$qt" -DCMAKE_INSTALL_RPATH=$prefix/lib -DDISABLE_WERROR=TRUE -DENABLE_TESTS=FALSE
# Some Qt builds still name a framework that current macOS no longer has
[ "$(uname)" = Darwin ] && sed -i '' 's/ -framework AGL//g' build-pv/build.ninja
ninja -C build-pv && ninja -C build-pv install
$prefix/bin/sigrok-cli --version
