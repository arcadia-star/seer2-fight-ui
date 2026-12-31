#!/bin/sh
set -eu
cd "$(dirname "$0")"
sh build.sh --frame-only
mv out/FramePlayer.swf /E/sync/seer2/res/ui
