#!/bin/sh
set -eu
cd "$(dirname "$0")"
: "${AIR_SDK_HOME:?Set AIR_SDK_HOME to the AIR SDK directory}"

compile() {
  # Link the UI as a unit so shared timeline symbols retain their class bindings.
  input=$1; output=$2; shift 2
  java -XX:ActiveProcessorCount=1 "-Dflexlib=$AIR_SDK_HOME/frameworks" \
    -jar "$AIR_SDK_HOME/lib/mxmlc-cli.jar" \
    +configname=flex -target-player=32 \
    -source-path src \
    -external-library-path lib/playerglobal.swc \
    -library-path lib/greensock-taomee.swc \
    -library-path+=lib/as3corelib.swc \
    -library-path+=foundation/foundation.swc \
    -library-path+=resource/battle-resource.swc \
    "$@" \
    -warnings=false "-output=$output" "$input"
}

sh resource/build.sh
mkdir -p out
compile src/FramePlayer.as out/FramePlayer.swf -include-libraries+=ui/battle-ui.swc
if [ "${1:-}" = "--frame-only" ]; then exit 0; fi

mkdir -p ../public/demo
compile src/FightPlayer.as ../public/FightPlayer.swf -include-libraries+=ui/battle-ui.swc
compile src/DemoPlayer.as ../public/demo/DemoPlayer.swf -include-libraries+=ui/battle-ui.swc
compile src/fonts/FallbackFont.as ../public/FallbackFont.swf
