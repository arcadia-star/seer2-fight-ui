#!/bin/sh
set -eu
cd "$(dirname "$0")"
: "${AIR_SDK_HOME:?Set AIR_SDK_HOME to the AIR SDK directory}"

java -Xms512m -Xmx1024m -XX:SoftRefLRUPolicyMSPerMB=1000000 -XX:ActiveProcessorCount=1 \
  "-Dflexlib=$AIR_SDK_HOME/frameworks" \
  -jar "$AIR_SDK_HOME/lib/compc-cli.jar" \
  -single-thread=true \
  +configname=flex -target-player=32 \
  -external-library-path ../lib/playerglobal.swc \
  -source-path src -include-sources src \
  -output foundation.swc
