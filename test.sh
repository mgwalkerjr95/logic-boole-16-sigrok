#!/bin/bash
# Checks a finished sigrok-cli and PulseView with no board: test.sh SIGROK_CLI PULSEVIEW
set -euo pipefail
cli=$1 pv=$2; t=$(mktemp -d); here=$(cd "$(dirname "$0")" && pwd)
export HOME=$t XDG_DATA_HOME=$t/data; unset PYTHONHOME PYTHONPATH SIGROKDECODE_DIR || true
"$cli" --version | sed -n 1,3p
"$cli" -L > $t/list 2> $t/err; cat $t/err
grep -q logic-boole-16 $t/list || { echo "FAIL: no driver"; exit 1; }
want=${DECODERS_WANTED:-0}; have=$(sed -n '/Supported protocol decoders/,$p' $t/list | grep -c '^  ')
echo "decoders: $have of $want"; [ "$have" -ge "$want" ] || { echo FAIL; exit 1; }
! grep -iE "failed|error|traceback" $t/err || { echo "FAIL: errors while listing"; exit 1; }
[ -s $XDG_DATA_HOME/sigrok-firmware/logic-boole-16-firmware.img ] || { echo "FAIL: firmware not fetched"; exit 1; }
"$cli" -d demo --config samplerate=1m --samples 20000 -o $t/demo.sr
"$cli" -i $t/demo.sr -P uart:rx=D0 > /dev/null
n=$("$cli" -i "$here/i2c.sr" -P i2c:sda=A0:scl=A1 -A i2c=address-write:address-read | tee $t/i2c | wc -l); head -3 $t/i2c
[ $n -gt 0 ] || { echo "FAIL: no I2C decoded"; exit 1; }
"$cli" -d logic-boole-16 --scan 2>&1 | sed -n 1,5p || true
export QT_QPA_PLATFORM=${QPA:-offscreen}      # or "xcb" and "cocoa", with a screen
"$pv" --version | sed -n 1,4p
"$pv" -c -D "$t/demo.sr" > $t/pv 2>&1 & p=$!; sleep 8
if kill -0 $p 2>/dev/null; then echo "PulseView opens a capture and stays up"; ${SHOT:-true}; kill $p; else echo "FAIL: PulseView ended"; cat $t/pv; exit 1; fi
echo "ALL PASSED"
