#!/bin/sh
# Puts the Logic Boole 16's firmware image where sigrok looks for it, once.  The image holds Infineon's library
# code, so it is not part of this download: it comes from the board's own release page, and is checked.
sum=5298025a05187da7420a5c2709c6649be7edf4914ceb15d4023c8d79e6f7f9ee
url=https://github.com/mgwalkerjr95/logic-boole-16/releases/download/firmware-3/logic-boole-16-firmware-3.img
dir=${XDG_DATA_HOME:-$HOME/.local/share}/sigrok-firmware
file=$dir/logic-boole-16-firmware.img
[ -s "$file" ] && exit 0
check() { { shasum -a 256 "$1" 2>/dev/null || sha256sum "$1"; } | grep -q "^$sum"; }
mkdir -p "$dir" || exit 1
part=$file.part.$$
trap 'rm -f "$part"' EXIT
# The board's own software may have it already
for kept in "$HOME/Library/Caches/logicboole/firmware-3-5298025a0518.img" \
            "${XDG_CACHE_HOME:-$HOME/.cache}/logicboole/firmware-3-5298025a0518.img"; do
    if [ -s "$kept" ] && cp "$kept" "$part" && check "$part"; then mv "$part" "$file"; exit 0; fi
done
{ curl -fsSL --connect-timeout 10 --max-time 60 -o "$part" "$url" || wget -q -T 20 -O "$part" "$url"; } 2>/dev/null
if [ -s "$part" ] && check "$part"; then
    mv "$part" "$file"; echo "Logic Boole 16: firmware downloaded to $file" >&2
else
    echo "Logic Boole 16: the firmware could not be downloaded. Save $url as $file" >&2; exit 1
fi
