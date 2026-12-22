#!/bin/bash
# Makes dist/*.AppImage from ./prefix: one for PulseView, one for sigrok-cli.
set -euo pipefail
cd "$(dirname "$0")/.."; here=$PWD; . ./versions.sh
arch=$(uname -m)
export APPIMAGE_EXTRACT_AND_RUN=1 LD_LIBRARY_PATH=$here/prefix/lib QMAKE=$(command -v qmake6) ARCH=$arch NO_STRIP=1
export EXTRA_PLATFORM_PLUGINS="libqoffscreen.so;libqwayland-generic.so;libqwayland-egl.so" EXTRA_QT_MODULES="svg;waylandcompositor"
mkdir -p tools dist; cd tools
for u in linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-$arch.AppImage \
         linuxdeploy/linuxdeploy-plugin-qt/releases/download/continuous/linuxdeploy-plugin-qt-$arch.AppImage \
         AppImage/appimagetool/releases/download/continuous/appimagetool-$arch.AppImage; do
    [ -f "$(basename $u)" ] || curl -fsSLO https://github.com/$u
done
chmod +x *.AppImage; cd ..; export PATH=$here/tools:$PATH
py=$(python3 -c 'import sys; print("python%d.%d" % sys.version_info[:2])')
base='linux-vdso|ld-linux|libc\.so|libm\.so|libpthread|libdl\.so|libutil|librt\.so|libpython3|libffi'
lib() { ldconfig -p | sed -n "s/.*$1 .* => //p" | head -1; }      # where this system keeps a library

make_one() {   # program desktop-file icon output extra-linuxdeploy-arguments
    local prog=$1 d=$here/AppDir-$1; shift; rm -rf $d; mkdir -p $d/usr/lib $d/usr/share/libsigrokdecode $d/usr/share/sigrok-firmware
    cp -a /usr/lib/$py $d/usr/lib/$py
    ( cd $d/usr/lib/$py; rm -rf test tests idlelib tkinter turtledemo ensurepip lib2to3 dist-packages site-packages config-*
      find . -name __pycache__ -prune -exec rm -rf {} +
      for so in lib-dynload/*.so; do if ldd $so | grep -vE "$base" | grep -q '=>'; then rm $so; fi; done
      find . -type l ! -exec test -e {} \; -delete
      for so in lib-dynload/_ctypes.*.so; do patchelf --set-rpath '$ORIGIN/../..' $so; done )
    cp -a prefix/share/libsigrokdecode/decoders $d/usr/share/libsigrokdecode/
    find $d/usr/share/libsigrokdecode -name __pycache__ -prune -exec rm -rf {} +
    cp board/logic-boole-16-gateware.bin $d/usr/share/sigrok-firmware/logic-boole-16-gateware.bin
    cp -r licenses $d/usr/share/licenses; cp get-firmware.sh linux/60-logic-boole.rules $d/
    sed "s/@PROGRAM@/$prog/" linux/AppRun > linux/AppRun.$prog; chmod +x linux/AppRun.$prog $d/get-firmware.sh
    linuxdeploy-$arch.AppImage --appdir $d -e prefix/bin/$prog -d $1 -i $2 --custom-apprun linux/AppRun.$prog \
        -l "$(lib libusb-1.0.so.0)" -l "$(lib libffi.so.8)" -l "$(lib libexpat.so.1)" "${@:4}"
    echo "$prog expects these from the system:"
    find $d/usr -type f \( -name '*.so*' -o -path '*/bin/*' \) -exec patchelf --print-needed {} + 2>/dev/null | sort -u \
        | while read n; do [ -e $d/usr/lib/$n ] || echo "    $n"; done || true
    appimagetool-$arch.AppImage --no-appstream $d dist/$3
}
make_one pulseview linux/pulseview.desktop src/pulseview/icons/pulseview.svg PulseView-LB16-$VERSION-linux-$arch.AppImage \
    -l "$(lib libOpenGL.so.0)" -l "$(lib libgpg-error.so.0)" -l "$(lib libcom_err.so.2)" --plugin qt
make_one sigrok-cli linux/sigrok-cli.desktop linux/sigrok-cli.svg sigrok-cli-LB16-$VERSION-linux-$arch.AppImage
ls -la dist
