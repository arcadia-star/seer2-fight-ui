package animation.layer {
import flash.display.MovieClip;
import flash.events.Event;

/** Drive a hurt clip independently of its own play/stop frame scripts. */
public final class HurtPlayback {
    public static function start(pet:MovieClip, label:String, isCurrent:Function, done:Function):Function {
        var previous:MovieClip = childAction();
        var sameLabel:Boolean = pet.currentFrameLabel === label;
        var constructed:Boolean = false;
        var closed:Boolean = false;
        var attempts:int = 0;
        var action:MovieClip;
        var frame:int = 1;
        var total:int = 0;

        // SWF9 can defer replacement of the action child until frame construction.
        // Register before seeking so synchronous construction is covered too.
        pet.addEventListener(Event.FRAME_CONSTRUCTED, onConstructed);
        pet.addEventListener(Event.EXIT_FRAME, onExitFrame);
        try {
            if (!sameLabel) pet.gotoAndStop(label);
        } catch (error:Error) {
            // Missing/malformed hurt labels must not block the move.
            if (isCurrent()) finish();
            else cancel();
        }
        return cancel;

        function childAction():MovieClip {
            return pet.numChildren > 0 ? pet.getChildAt(0) as MovieClip : null;
        }

        function onConstructed(event:Event):void {
            if (pet.currentFrameLabel === label) constructed = true;
        }

        function onExitFrame(event:Event):void {
            if (closed) return;
            if (!isCurrent()) {
                cancel();
                return;
            }
            if (pet.currentFrameLabel !== label) {
                if (++attempts >= 3) finish();
                return;
            }

            // EXIT_FRAME follows construction and frame scripts. Never read the
            // old child immediately after gotoAndStop() on the outer timeline.
            var current:MovieClip = childAction();
            if (!action) {
                if (!current || (!sameLabel && !constructed && current === previous)) {
                    if (++attempts >= 3) finish();
                    return;
                }
                action = current;
                pet.removeEventListener(Event.FRAME_CONSTRUCTED, onConstructed);
                total = action.totalFrames;
                action.gotoAndStop(1);
                return;
            }
            if (current !== action || frame >= total) {
                finish();
                return;
            }
            // The counter is ours: a stop() on any authored frame cannot
            // suppress progress. Leave the final pose visible until next tick.
            action.gotoAndStop(++frame);
        }

        function finish():void {
            cancel();
            if (done != null) done();
        }

        function cancel():void {
            if (closed) return;
            closed = true;
            pet.removeEventListener(Event.FRAME_CONSTRUCTED, onConstructed);
            pet.removeEventListener(Event.EXIT_FRAME, onExitFrame);
        }
    }
}
}
