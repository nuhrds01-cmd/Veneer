#!/bin/sh
set -e
cd "$(dirname "$0")"
base64 -d icon_32x32_2x.b64 > icon_32x32_2x.png
file icon_32x32_2x.png
