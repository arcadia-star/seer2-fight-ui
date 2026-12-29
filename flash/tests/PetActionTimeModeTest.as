package {
import animation.pet.PetActionClock;
import animation.pet.PetActionPlayer;
import enums.AnimationMode;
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
        assert(AnimationMode.DEFAULT == 0 && AnimationMode.TIME == 1 && AnimationMode.FRAME == 2, "numeric contract");
        assert(!AnimationMode.isTime(AnimationMode.DEFAULT), "default frame mode");
        assert(AnimationMode.isTime(AnimationMode.TIME), "explicit time mode");
        assert(!AnimationMode.isTime(AnimationMode.FRAME), "explicit frame mode");
        assert(AnimationMode.from("1") == AnimationMode.TIME, "FlashVars time");
        assert(AnimationMode.from("2") == AnimationMode.FRAME, "FlashVars frame");
        assert(AnimationMode.from("0") == AnimationMode.DEFAULT, "FlashVars default");
        assert(AnimationMode.from(null) == AnimationMode.DEFAULT, "missing mode");
        assert(AnimationMode.from(99) == AnimationMode.DEFAULT, "invalid mode");
        assert(FramesData.from({}).animationMode == AnimationMode.DEFAULT, "legacy replay");
        assert(FramesData.from({}, AnimationMode.TIME).animationMode == AnimationMode.TIME, "replay inherits config");
        assert(FramesData.from({animationMode: 0}, AnimationMode.TIME).animationMode == AnimationMode.DEFAULT, "explicit zero overrides config");
        assert(FramesData.from({animationMode: 1}).animationMode == AnimationMode.TIME, "replay time");
        assert(FramesData.from({animationMode: 2}, AnimationMode.TIME).animationMode == AnimationMode.FRAME, "replay frame");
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
