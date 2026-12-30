package {
import animation.pet.PetActionPlayer;
import enums.FighterActionType;
import flash.display.MovieClip;
import flash.events.Event;
import flash.utils.getTimer;
import flash.utils.setTimeout;
import ui.PetFallback;

public class PetActionTests {
    public static function register(t:TestRunner):void {
        t.add("PetAction/frame mode 24fps attack completes once", function (done:Function):void {
            runAttackCase(t, false, 24, done);
        });

        t.add("PetAction/time mode 24fps attack aligns to 40ms per frame", function (done:Function):void {
            runAttackCase(t, true, 24, done);
        });

        t.add("PetAction/time mode 10fps catches up across skipped frames", function (done:Function):void {
            runAttackCase(t, true, 10, done);
        });

        t.add("PetAction/time mode 60fps does not speed up beyond 25fps", function (done:Function):void {
            runAttackCase(t, true, 60, done);
        });

        t.add("PetAction/time mode 10fps watchHit steps through skipped native hit frame", function (done:Function):void {
            var model:PetFallback = new PetFallback();
            t.root.addChild(model);
            var player:PetActionPlayer = new PetActionPlayer(model, true);
            t.root.stage.frameRate = 10;
            player.setPose(FighterActionType.IDLE);

            var hitCount:int = 0;
            var hitFrame:int = 0;
            var injected:Boolean = false;

            var onHit:Function = function (e:Event):void {
                ++hitCount;
                player.stopStepping();
                var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
                hitFrame = act ? act.currentFrame : -1;
            };
            model.addEventListener("hit", onHit);

            var onExit:Function = function (e:Event):void {
                var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
                if (!act || injected) return;
                injected = true;
                model.removeEventListener(Event.EXIT_FRAME, onExit);
                act.addFrameScript(11, function ():void {
                    act.dispatchEvent(new Event("hit", true));
                });
            };
            model.addEventListener(Event.EXIT_FRAME, onExit);

            player.play(FighterActionType.ATK_SPE, function ():void {
                model.removeEventListener("hit", onHit);
                var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
                if (act) act.addFrameScript(11, null);
                player.cancel();
                t.root.removeChild(model);
                t.root.stage.frameRate = 24;
                try {
                    t.assertEqual(hitCount, 1, "native hit fired once");
                    t.assertEqual(hitFrame, 12, "native hit fired on frame 12");
                    done();
                } catch (e:Error) {
                    done(e.message);
                }
            }, null, true);
        });

        t.add("PetAction/IDLE time loop, non-reset on repeated setPose, and live toggle", function (done:Function):void {
            var model:PetFallback = new PetFallback();
            t.root.addChild(model);
            var player:PetActionPlayer = new PetActionPlayer(model, true);
            t.root.stage.frameRate = 10;
            player.setPose(FighterActionType.IDLE);

            var framesSeen:Array = [];
            var spy:Function = function (e:Event):void {
                var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
                if (!act) return;
                if (!framesSeen.length || framesSeen[framesSeen.length - 1] !== act.currentFrame) {
                    framesSeen.push(act.currentFrame);
                }
            };
            t.root.addEventListener(Event.ENTER_FRAME, spy);

            setTimeout(function ():void {
                try {
                    var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
                    var before:int = act ? act.currentFrame : -1;
                    player.setPose(FighterActionType.IDLE);
                    t.assert(before > 0 && act.currentFrame === before, "repeated setPose(IDLE) does not reset frame");
                } catch (e:Error) {
                    cleanup();
                    done(e.message);
                    return;
                }

                setTimeout(function ():void {
                    t.root.removeEventListener(Event.ENTER_FRAME, spy);
                    try {
                        t.assert(framesSeen.length >= 4, "IDLE advances in time mode");
                    } catch (e:Error) {
                        cleanup();
                        done(e.message);
                        return;
                    }
                    t.root.stage.frameRate = 24;
                    player.timeDriven = false;
                    var f0:int = (model.timeline.getChildAt(0) as MovieClip).currentFrame;
                    setTimeout(function ():void {
                        var f1:int = (model.timeline.getChildAt(0) as MovieClip).currentFrame;
                        if (f1 === f0) {
                            cleanup();
                            done("live switch to frame mode stalled IDLE");
                            return;
                        }
                        player.timeDriven = true;
                        setTimeout(function ():void {
                            var f2:int = (model.timeline.getChildAt(0) as MovieClip).currentFrame;
                            cleanup();
                            if (f2 === f1) done("live switch back to time mode stalled IDLE");
                            else done();
                        }, 250);
                    }, 250);
                }, 400);
            }, 350);

            function cleanup():void {
                t.root.removeEventListener(Event.ENTER_FRAME, spy);
                player.cancel();
                if (model.parent) t.root.removeChild(model);
                t.root.stage.frameRate = 24;
            }
        });

        t.add("PetAction/hurt frame-1 stop() and combo restart in frame mode", function (done:Function):void {
            runHurtRestartCase(t, false, done);
        });

        t.add("PetAction/hurt frame-1 stop() and combo restart in time mode", function (done:Function):void {
            runHurtRestartCase(t, true, done);
        });

        t.add("PetAction/hold pose DEAD stops at last frame and does not replay", function (done:Function):void {
            var model:PetFallback = new PetFallback();
            t.root.addChild(model);
            var player:PetActionPlayer = new PetActionPlayer(model, true);
            t.root.stage.frameRate = 10;
            player.setPose(FighterActionType.DEAD);

            setTimeout(function ():void {
                var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
                if (!act) { cleanup(); done("DEAD clip missing"); return; }
                var total:int = act.totalFrames;
                setTimeout(function ():void {
                    if (act.currentFrame !== total) {
                        cleanup();
                        done("DEAD did not stop at last frame (" + act.currentFrame + "/" + total + ")");
                        return;
                    }
                    player.setPose(FighterActionType.DEAD);
                    setTimeout(function ():void {
                        var stayed:Boolean = act.currentFrame === total;
                        cleanup();
                        if (!stayed) done("repeated setPose(DEAD) replayed");
                        else done();
                    }, 200);
                }, total * PetActionPlayer.FRAME_MS + 350);
            }, 120);

            function cleanup():void {
                player.cancel();
                if (model.parent) t.root.removeChild(model);
                t.root.stage.frameRate = 24;
            }
        });

        t.add("PetAction/cancel stops time-driven action and suppresses done", function (done:Function):void {
            var model:PetFallback = new PetFallback();
            t.root.addChild(model);
            var player:PetActionPlayer = new PetActionPlayer(model, true);
            t.root.stage.frameRate = 24;
            var completed:Boolean = false;
            player.play(FighterActionType.ATK_PHY, function ():void { completed = true; });
            setTimeout(function ():void {
                player.cancel();
                var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
                var frozenAt:int = act ? act.currentFrame : -1;
                setTimeout(function ():void {
                    var nowFrame:int = act ? act.currentFrame : -1;
                    t.root.removeChild(model);
                    if (completed) done("cancelled action still completed");
                    else if (nowFrame !== frozenAt) done("cancelled clip kept moving (" + frozenAt + " -> " + nowFrame + ")");
                    else done();
                }, 350);
            }, 120);
        });

        t.add("PetAction/1-frame clip completes cleanly in time mode", function (done:Function):void {
            var host:MovieClip = new SingleFramePet();
            t.root.addChild(host);
            var player:PetActionPlayer = new PetActionPlayer(host, true);
            t.root.stage.frameRate = 24;
            var progressCalls:int = 0;
            var doneCalls:int = 0;
            player.play(FighterActionType.ATK_PHY, function ():void {
                ++doneCalls;
                setTimeout(function ():void {
                    player.cancel();
                    t.root.removeChild(host);
                    if (progressCalls < 1) done("expected progress on frame 1");
                    else if (doneCalls !== 1) done("expected done once (got " + doneCalls + ")");
                    else done();
                }, 100);
            }, function (cur:int, tot:int):void {
                ++progressCalls;
                t.assertEqual(cur, 1, "1-frame current");
                t.assertEqual(tot, 1, "1-frame total");
            });
        });
    }

    private static function runAttackCase(t:TestRunner, timed:Boolean, fps:Number, done:Function):void {
        var model:PetFallback = new PetFallback();
        t.root.addChild(model);
        var player:PetActionPlayer = new PetActionPlayer(model, timed);
        t.root.stage.frameRate = fps;
        player.setPose(FighterActionType.IDLE);

        var points:Array = [1, 3, 5, 8, 68];
        var reached:Array = [];
        var last:int = 0;
        var total:int = 0;
        var skipped:Boolean = false;
        var completeCount:int = 0;
        var started:int = getTimer();

        player.play(FighterActionType.ATK_PHY, function ():void {
            ++completeCount;
            var elapsed:int = getTimer() - started;
            setTimeout(function ():void {
                player.cancel();
                t.root.removeChild(model);
                t.root.stage.frameRate = 24;
                try {
                    t.assertEqual(completeCount, 1, "completed once");
                    t.assertEqual(last, total, "reached last frame");
                    t.assertEqual(reached.length, points.length, "all explicit hits reached");
                    if (timed && fps === 10) t.assert(skipped, "10fps time mode skipped frames");
                    if (timed) {
                        var expected:int = total * PetActionPlayer.FRAME_MS;
                        t.assert(elapsed >= expected - 200 && elapsed <= expected + 800,
                            "elapsed " + elapsed + "ms outside range around " + expected + "ms");
                    }
                    done();
                } catch (e:Error) {
                    done(e.message);
                }
            }, 100);
        }, function (cur:int, tot:int):void {
            total = tot;
            if (last > 0 && cur - last > 1) skipped = true;
            t.assert(cur >= last, "monotonic frame");
            last = cur;
            while (reached.length < points.length && points[reached.length] <= last) {
                reached.push(points[reached.length]);
            }
        });
    }

    private static function runHurtRestartCase(t:TestRunner, timed:Boolean, done:Function):void {
        var model:PetFallback = new PetFallback();
        t.root.addChild(model);
        var player:PetActionPlayer = new PetActionPlayer(model, timed);
        t.root.stage.frameRate = 24;
        var firstDone:Boolean = false;
        var secondCount:int = 0;

        player.restart(FighterActionType.UNDER_ATK, function ():void { firstDone = true; });
        setTimeout(function ():void {
            var act:MovieClip = model.timeline.getChildAt(0) as MovieClip;
            if (act) act.addFrameScript(0, function ():void { act.stop(); });
            player.restart(FighterActionType.UNDER_ATK, function ():void {
                ++secondCount;
                if (act) act.addFrameScript(0, null);
                setTimeout(function ():void {
                    player.cancel();
                    t.root.removeChild(model);
                    if (firstDone) done("superseded hurt callback fired");
                    else if (secondCount !== 1) done("restarted hurt completed " + secondCount + " times");
                    else done();
                }, 120);
            });
        }, 80);
    }
}
}

import enums.FighterActionType;
import flash.display.MovieClip;

class SingleFramePet extends MovieClip {
    private var child:MovieClip = new MovieClip();
    public function SingleFramePet() {
        addChild(child);
    }
    override public function get currentLabels():Array {
        return [{name: FighterActionType.ATK_PHY}, {name: FighterActionType.IDLE}];
    }
    override public function gotoAndStop(frame:Object, scene:String = null):void {
    }
}
