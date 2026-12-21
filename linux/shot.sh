#!/bin/sh
# A picture of the test screen
if command -v import >/dev/null; then import -window root shot.png; else magick import -window root shot.png; fi || true
