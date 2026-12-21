#!/bin/bash
# The licence texts and the list of sources that go into every download
set -euo pipefail
cd "$(dirname "$0")"; . ./versions.sh
rm -rf licenses; mkdir licenses
for p in libsigrok libsigrokdecode sigrok-cli pulseview; do cp src/$p/COPYING licenses/$p-COPYING.txt; done
cp texts/*.txt licenses/
cat > licenses/README.txt <<T
PulseView and sigrok-cli with the Logic Boole 16 driver, download $VERSION, by Near Field Supply.

These are the sigrok project's programs (https://sigrok.org), not made or supported by that project in this form. The only
change is one more driver in libsigrok. Problems: https://github.com/mgwalkerjr95/logic-boole-16/issues

Free software under the GNU GPL, version 3 or later. Built from exactly these sources:
  libsigrok        $LIBSIGROK_REPO $LIBSIGROK
  libsigrokdecode  $DECODERS_REPO $DECODERS
  sigrok-cli       $CLI_REPO $CLI
  PulseView        $PULSEVIEW_REPO $PULSEVIEW
The build scripts are in the source archive beside the downloads. Also inside, each under its own licence: Qt 6 (LGPL 3), Python (PSF),
GLib, glibmm, libsigc++ and libusb (LGPL 2.1), Boost (BSL 1.0), libzip (BSD) and the libraries those need.
T
