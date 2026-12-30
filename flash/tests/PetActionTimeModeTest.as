package {
import animation.pet.PetActionClock;
import animation.pet.PetActionPlayer;
import enums.FighterActionType;
import data.pet.FramesData;
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;
import flash.external.ExternalInterface;
import flash.utils.getTimer;
import flash.utils.setTimeout;
import ui.PetFallback;

// Standalone Ruffle/Flash smoke test using the project's built-in pet timeline.
[SWF(width="600", height="400", frameRate="24")]
public class PetActionTimeModeTest extends Sprite {
    private var player:PetActionPlayer;
    private var model:PetFallback;
    private var results:Array = [];

    public function PetActionTimeModeTest() {
        addEventListener(Event.ADDED_TO_STAGE, begin);
        if (stage) begin(null);
    }

    private function begin(event:Event):void {
        removeEventListener(Event.ADDED_TO_STAGE, begin);
        assert(FramesData.ANIMATION_MODE_FRAME == 0 && FramesData.ANIMATION_MODE_TIME == 1, "numeric contract");
        assert(FramesData.parseAnimationMode("0") == FramesData.ANIMATION_MODE_FRAME, "FlashVars frame");
        assert(FramesData.parseAnimationMode("1") == FramesData.ANIMATION_MODE_TIME, "FlashVars time");
        assert(FramesData.parseAnimationMode(null) == FramesData.ANIMATION_MODE_FRAME, "missing mode");
        assert(FramesData.parseAnimationMode(99) == FramesData.ANIMATION_MODE_FRAME, "invalid mode");
        assert(FramesData.parseAnimationMode(2) == FramesData.ANIMATION_MODE_FRAME, "old experimental value 2 falls back to frame");
        assert(FramesData.parseAnimationMode(true) == FramesData.ANIMATION_MODE_FRAME, "invalid boolean mode");
        assert(FramesData.from({}).animationMode == FramesData.ANIMATION_MODE_FRAME, "legacy replay");
        assert(FramesData.from({}, FramesData.ANIMATION_MODE_TIME).animationMode == FramesData.ANIMATION_MODE_TIME, "replay inherits config");
        assert(FramesData.from({animationMode: 0}, FramesData.ANIMATION_MODE_TIME).animationMode == FramesData.ANIMATION_MODE_FRAME, "explicit zero overrides config");
        assert(FramesData.from({animationMode: 1}).animationMode == FramesData.ANIMATION_MODE_TIME, "replay time");
        assert(FramesData.from({animationMode: 2}, FramesData.ANIMATION_MODE_TIME).animationMode == FramesData.ANIMATION_MODE_FRAME, "invalid explicit value overrides config with frame");
        assert(PetActionClock.frameAt(1, 10, 0) == 1, "start");
        assert(PetActionClock.frameAt(1, 10, 39) == 1, "39ms");
        assert(PetActionClock.frameAt(1, 10, 40) == 2, "40ms");
        assert(PetActionClock.frameAt(1, 10, 200) == 6, "catch-up");
        assert(PetActionClock.frameAt(3, 10, 2000) == 10, "clamp");
        assert(PetActionClock.frameAt(3, 10, -10) == 3, "negative elapsed");
        model = new PetFallback();
        addChild(model);
        player = new PetActionPlayer(model);
        runAttack(false, 24, function ():void {
            runAttack(true, 24, function ():void {
                runAttack(true, 10, function ():void {
                    runHurt();
                });
            });
        });
    }

    private function runAttack(timed:Boolean, fps:Number, done:Function):void {
        stage.frameRate = fps;
        player.setPose(FighterActionType.IDLE);
        var points:Array = [1, 3, 5, 8];
        var reached:Array = [];
        var last:int = 0;
        var total:int;
        var started:int = getTimer();
        var completeCount:int = 0;
        var skipped:Boolean = false;
        var mode:String = timed ? "time" : "frame";
        player.play(FighterActionType.ATK_PHY, function ():void {
            ++completeCount;
            assert(last == total, mode + " final frame");
            assert(reached.length == points.length, mode + " explicit hit points");
            if (timed && fps == 10) assert(skipped, "10fps time mode catches up");
            var elapsed:int = getTimer() - started;
            results.push({mode:mode, fps:fps, elapsed:elapsed, total:total, skipped:skipped,
                          hits:reached.join(",")});
            setTimeout(function ():void {
                assert(completeCount == 1, mode + " complete once");
                done();
            }, 150);
        }, function (clip:MovieClip):void {
            total = clip.totalFrames;
            if (last > 0 && clip.currentFrame - last > 1) skipped = true;
            assert(clip.currentFrame >= last, "monotonic");
            last = clip.currentFrame;
            while (reached.length < points.length && points[reached.length] <= last) {
                reached.push(points[reached.length]);
            }
        }, timed);
    }

    private function runHurt():void {
        stage.frameRate = 24;
        var firstCompleted:Boolean = false;
        var finishCount:int = 0;
        player.restart(FighterActionType.UNDER_ATK, function ():void { firstCompleted = true; }, true);
        setTimeout(function ():void {
            player.restart(FighterActionType.UNDER_ATK, function ():void {
                ++finishCount;
                assert(!firstCompleted, "superseded hurt callback cleared");
                setTimeout(function ():void {
                    assert(finishCount == 1, "restarted hurt completes once");
                    runCancel();
                }, 150);
            }, true);
        }, 80);
    }

    private function runCancel():void {
        var completed:Boolean = false;
        player.play(FighterActionType.ATK_PHY, function ():void { completed = true; }, null, true);
        setTimeout(function ():void {
            player.cancel();
            setTimeout(function ():void {
                assert(!completed, "cancelled action not completed");
                report("PASS", results);
            }, 2000);
        }, 50);
    }

    private function assert(condition:Boolean, label:String):void {
        if (!condition) {
            report("FAIL", label);
            throw new Error(label);
        }
    }

    private function report(status:String, data:Object):void {
        trace(status, JSON.stringify(data));
        if (ExternalInterface.available) ExternalInterface.call("testResult", status, data);
    }
}
}
