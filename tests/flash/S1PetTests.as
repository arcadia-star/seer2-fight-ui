package {
import animation.ext.S1Pet;
import animation.pet.PetActionPlayer;
import enums.FighterActionType;
import flash.display.MovieClip;
import flash.events.Event;
import flash.utils.setTimeout;
import ui.PetFallback;

public class S1PetTests {
    public static function register(t:TestRunner):void {
        t.addSync("S1Pet/pollHit safely ignores sealed non-dynamic MovieClip", function ():void {
            var sealedClip:MovieClip = new PetFallback.Pet0();
            var host:MovieClip = new MockS1Timeline(sealedClip);
            var s1:S1Pet = new S1Pet(host);
            t.assertEqual(s1.pollHit(sealedClip), false, "sealed MovieClip must not throw #1069");
            t.assertEqual(s1.pollHit(null), false, "null clip returns false");
            s1.cancelAction();
        });

        t.add("S1Pet/IDLE stays frozen on frame 1 in both frame and time modes", function (done:Function):void {
            var env:Object = createMockS1(t, FighterActionType.ATK_PHY);
            var player:PetActionPlayer = new PetActionPlayer(env.s1, false);
            player.setPose(FighterActionType.IDLE);
            setTimeout(function ():void {
                if (env.child.currentFrame !== 1) {
                    env.cleanup();
                    done("frame mode IDLE moved to " + env.child.currentFrame);
                    return;
                }
                player.timeDriven = true;
                player.setPose(FighterActionType.IDLE);
                setTimeout(function ():void {
                    var cf:int = env.child.currentFrame;
                    player.cancel();
                    env.cleanup();
                    if (cf !== 1) done("time mode IDLE moved to " + cf);
                    else done();
                }, 250);
            }, 250);
        });

        // 回归 #36 卡死：帧模式下 S1Pet 攻击不得因监听顺序卡死，且正确派发 hit 并完成一次。
        t.add("S1Pet/frame mode attack fires hit and completes (regression #36)", function (done:Function):void {
            var env:Object = createMockS1(t, FighterActionType.ATK_PHY);
            var player:PetActionPlayer = new PetActionPlayer(env.s1, false);
            t.root.stage.frameRate = 24;
            var hits:int = 0;
            var doneCount:int = 0;
            env.s1.addEventListener("hit", function (e:Event):void { ++hits; });
            env.child.addFrameScript(11, function ():void { env.child["hit"] = true; });
            player.play(FighterActionType.ATK_PHY, function ():void {
                ++doneCount;
                env.child.addFrameScript(11, null);
                setTimeout(function ():void {
                    player.cancel();
                    env.cleanup();
                    if (hits !== 1) done("expected 1 hit (got " + hits + ")");
                    else if (doneCount !== 1) done("expected 1 done (got " + doneCount + ")");
                    else done();
                }, 120);
            }, null, true);
        });

        // 回归 demo idx=17 卡死：帧模式下 S1Pet 受击首帧带 stop() 不得卡死。
        t.add("S1Pet/frame mode hurt with frame-1 stop() completes (regression idx=17)", function (done:Function):void {
            var env:Object = createMockS1(t, FighterActionType.UNDER_ATK);
            var player:PetActionPlayer = new PetActionPlayer(env.s1, false);
            t.root.stage.frameRate = 24;
            var doneCount:int = 0;
            env.child.addFrameScript(0, function ():void { env.child.stop(); });
            player.restart(FighterActionType.UNDER_ULTRA, function ():void {
                ++doneCount;
                env.child.addFrameScript(0, null);
                setTimeout(function ():void {
                    player.cancel();
                    env.cleanup();
                    if (doneCount !== 1) done("expected 1 hurt done (got " + doneCount + ")");
                    else done();
                }, 120);
            });
        });

        t.add("S1Pet/time mode 10fps attack steps across skipped hit frame", function (done:Function):void {
            var env:Object = createMockS1(t, FighterActionType.ATK_PHY);
            var player:PetActionPlayer = new PetActionPlayer(env.s1, true);
            t.root.stage.frameRate = 10;
            var hits:int = 0;
            env.s1.addEventListener("hit", function (e:Event):void {
                ++hits;
                player.stopStepping();
            });
            env.child.addFrameScript(11, function ():void { env.child["hit"] = true; });
            player.play(FighterActionType.ATK_PHY, function ():void {
                env.child.addFrameScript(11, null);
                player.cancel();
                env.cleanup();
                t.root.stage.frameRate = 24;
                if (hits !== 1) done("expected 1 hit at 10fps (got " + hits + ")");
                else done();
            }, null, true);
        });

        t.add("S1Pet/cancel mid-attack suppresses hit and done", function (done:Function):void {
            var env:Object = createMockS1(t, FighterActionType.ATK_PHY);
            var player:PetActionPlayer = new PetActionPlayer(env.s1, false);
            t.root.stage.frameRate = 24;
            var hits:int = 0;
            var completed:Boolean = false;
            env.s1.addEventListener("hit", function (e:Event):void { ++hits; });
            env.child.addFrameScript(25, function ():void { env.child["hit"] = true; });
            player.play(FighterActionType.ATK_PHY, function ():void { completed = true; }, null, true);
            setTimeout(function ():void {
                player.cancel();
                setTimeout(function ():void {
                    env.child.addFrameScript(25, null);
                    env.cleanup();
                    if (completed) done("cancelled S1Pet attack completed");
                    else if (hits > 0) done("cancelled S1Pet attack still fired hit");
                    else done();
                }, 400);
            }, 80);
        });
    }

    // 复用 PetFallback 的动态内层动作片段构造可控 S1Pet 测试桩（不依赖外网资源）。
    private static function createMockS1(t:TestRunner, sourceLabel:String):Object {
        var donor:PetFallback = new PetFallback();
        donor.gotoAndStop(sourceLabel);
        var child:MovieClip = donor.timeline.getChildAt(0) as MovieClip;
        child.gotoAndStop(1);
        var origin:MovieClip = new MockS1Timeline(child);
        var s1:S1Pet = new S1Pet(origin);
        t.root.addChild(s1);
        return {
            s1: s1,
            child: child,
            cleanup: function ():void {
                s1.cancelAction();
                if (s1.parent) t.root.removeChild(s1);
            }
        };
    }
}
}

import flash.display.MovieClip;

class MockS1Timeline extends MovieClip {
    public function MockS1Timeline(child:MovieClip) {
        addChild(child);
    }
    override public function gotoAndStop(frame:Object, scene:String = null):void {
    }
}
