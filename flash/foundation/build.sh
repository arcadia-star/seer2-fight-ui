#!/bin/sh
set -eu
cd "$(dirname "$0")"
: "${AIR_SDK_HOME:?Set AIR_SDK_HOME to the AIR SDK directory}"

java "-Dflexlib=$AIR_SDK_HOME/frameworks" \
  -jar "$AIR_SDK_HOME/lib/compc-cli.jar" \
  +configname=flex -target-player=32 \
  -external-library-path ../lib/playerglobal.swc \
  -source-path src -include-sources src \
  -output foundation.swc
