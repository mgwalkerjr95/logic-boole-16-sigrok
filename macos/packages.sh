#!/bin/bash
# Fetches everything the Mac build needs from conda-forge into tools/conda, and runs a command with it:
#     macos/packages.sh arm64|x86_64 ./build.sh
# conda-forge's libraries run on older macOS versions too, and exist for Intel.  On Apple silicon, x86_64 runs under Rosetta.
set -euo pipefail
cd "$(dirname "$0")/.."; arch=$1; shift
[ $arch = arm64 ] && sub=osx-arm64 || sub=osx-64
export MAMBA_ROOT_PREFIX=${LB16_CONDA:-$PWD/tools/conda}; env=$MAMBA_ROOT_PREFIX/envs/lb16-$sub
if [ ! -d $env ]; then
    mkdir -p tools/mm
    [ "$(uname -m)" = arm64 ] && host=osx-arm64 || host=osx-64
    [ -x tools/mm/bin/micromamba ] || curl -fsSL https://micro.mamba.pm/api/micromamba/$host/latest | tar -xj -C tools/mm bin/micromamba
    tools/mm/bin/micromamba create -y -q -n lb16-$sub --platform $sub -c conda-forge --override-channels python=3.13 qt6-main glib \
        glibmm=2.66 libzip libusb libboost-devel cmake ninja doxygen autoconf automake libtool pkg-config autoconf-archive make
fi
exec env -i HOME="$HOME" LANG=en_US.UTF-8 PATH=$env/bin:/usr/bin:/bin:/usr/sbin:/sbin CONDA_PREFIX=$env \
    MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-13.0} CC="clang -arch $arch" CXX="clang++ -arch $arch" \
    arch -$arch /bin/bash "$@"
