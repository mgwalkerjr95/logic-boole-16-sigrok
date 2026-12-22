#!/bin/bash
# Checks the downloads with a real board plugged in: board-test.sh SIGROK_CLI
set -euo pipefail
cli=$1; t=$(mktemp -d)
"$cli" -d logic-boole-16 --scan | tee $t/scan; grep -q "Logic Boole 16" $t/scan || { echo "FAIL: no board found"; exit 1; }
"$cli" -d logic-boole-16 --show | sed -n 1,12p
for r in 10m 100m 200m; do
    "$cli" -d logic-boole-16 --config samplerate=$r --samples 1m -o $t/$r.sr
    n=$("$cli" -i $t/$r.sr -O binary | wc -c | tr -d ' ')
    echo "$r: $n bytes"; [ "$n" -eq 2000000 ] || { echo "FAIL: 2000000 expected"; exit 1; }
done
echo "BOARD TEST PASSED, captures in $t"
