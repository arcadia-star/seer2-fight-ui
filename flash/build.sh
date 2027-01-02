#!/bin/sh
set -eu
cd "$(dirname "$0")"
: "${AIR_SDK_HOME:?Set AIR_SDK_HOME to the AIR SDK directory}"

compile() {
  # Link the UI as a unit so shared timeline symbols retain their class bindings.
  input=$1; output=$2; main_class=$3; shift 3
  verify_args=""
  case " $* " in *"battle-ui.swc"*) verify_args="--require-ui" ;; esac

  attempt=1
  while :; do
    rm -f "$output"
    java -Xms512m -Xmx1024m -XX:SoftRefLRUPolicyMSPerMB=1000000 -XX:ActiveProcessorCount=1 \
      "-Dflexlib=$AIR_SDK_HOME/frameworks" \
      -jar "$AIR_SDK_HOME/lib/mxmlc-cli.jar" \
      -single-thread=true \
      +configname=flex -target-player=32 \
      -source-path src \
      -external-library-path lib/playerglobal.swc \
      -library-path lib/greensock-taomee.swc \
      -library-path+=lib/as3corelib.swc \
      -library-path+=foundation/foundation.swc \
      -library-path+=resource/battle-resource.swc \
      "$@" \
      -warnings=false "-output=$output" "$input"
    if node ../tests/verify-swf.mjs "$output" "$main_class" $verify_args; then
      break
    fi
    if [ "$attempt" -ge 3 ]; then
      echo "SWF verification failed for $output after $attempt attempts" >&2
      exit 1
    fi
    echo "Retrying compilation of $output (attempt $((attempt + 1))/3)..." >&2
    attempt=$((attempt + 1))
  done
}

sh resource/build.sh
mkdir -p out
compile src/FramePlayer.as out/FramePlayer.swf FramePlayer -include-libraries+=ui/battle-ui.swc
if [ "${1:-}" = "--frame-only" ]; then exit 0; fi

mkdir -p ../public/demo
compile src/FightPlayer.as ../public/FightPlayer.swf FightPlayer -include-libraries+=ui/battle-ui.swc
compile src/DemoPlayer.as ../public/demo/DemoPlayer.swf DemoPlayer -include-libraries+=ui/battle-ui.swc
compile src/fonts/FallbackFont.as ../public/FallbackFont.swf fonts.FallbackFont
