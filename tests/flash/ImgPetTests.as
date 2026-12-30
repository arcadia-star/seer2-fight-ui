package {
import animation.ext.ImgPet;
import animation.pet.PetActionPlayer;
import enums.FighterActionType;
import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.Sprite;
import flash.events.Event;
import flash.geom.Rectangle;
import flash.utils.getTimer;
import flash.utils.setTimeout;

public class ImgPetTests {
    private static const ALL_ACTION_LABELS:Array = [
        FighterActionType.ATK_PHY,
        FighterActionType.ATK_SPE,
        FighterActionType.ATK_BUF,
        FighterActionType.ATK_POW,
        FighterActionType.INTERCOURSE,
        FighterActionType.UNDER_ATK,
        FighterActionType.UNDER_ULTRA,
        FighterActionType.MISS,
        FighterActionType.WIN,
        FighterActionType.DEAD,
        FighterActionType.ABOUT_TO_DIE,
        FighterActionType.PRESENT,
        FighterActionType.BLANK
    ];

    public static function register(t:TestRunner):void {
        t.addSync("ImgPet/transparent bounds trimming, scale, smoothing, and 14 labels", function ():void {
            var padded:BitmapData = new BitmapData(200, 180, true, 0);
            padded.fillRect(new Rectangle(30, 20, 100, 120), 0xff24a8ee);
            var bmp:Bitmap = new Bitmap(padded);
            var pet:ImgPet = new ImgPet(bmp);
            var body:Sprite = pet.getChildByName("imageBody") as Sprite;
            t.assert(body != null, "imageBody exists");
            t.assertEqual(bmp.scaleX, 2, "scaleX fits 240 height");
            t.assertEqual(bmp.scaleY, 2, "scaleY fits 240 height");
            t.assert(bmp.smoothing, "smoothing enabled");
            t.assert(Math.abs(bmp.x + 160) < 0.01 && Math.abs(bmp.y + 280) < 0.01, "bottom-center anchor");
            t.assertEqual(pet.currentLabels.length, 14, "14 labels exposed");

            // 全透明位图回退完整尺寸，不产生 Infinity/NaN 缩放
            var blankBmp:Bitmap = new Bitmap(new BitmapData(100, 100, true, 0));
            var blankPet:ImgPet = new ImgPet(blankBmp);
            t.assert(isFinite(blankBmp.scaleX) && blankBmp.scaleX > 0, "empty alpha bitmap scales safely");
            pet.cancelAction();
            blankPet.cancelAction();
        });

        t.add("ImgPet/IDLE breathing and live timeDriven switch", function (done:Function):void {
            var pet:ImgPet = makePet();
            t.root.addChild(pet);
            var player:PetActionPlayer = new PetActionPlayer(pet, false);
            var body:Sprite = pet.getChildByName("imageBody") as Sprite;
            t.root.stage.frameRate = 24;
            player.setPose(FighterActionType.IDLE);

            var p0:String = poseOf(body);
            setTimeout(function ():void {
                var p1:String = poseOf(body);
                if (p1 === p0) { cleanup(); done("frame mode breathing did not move"); return; }
                player.timeDriven = true;
                setTimeout(function ():void {
                    var p2:String = poseOf(body);
                    cleanup();
                    if (p2 === p1) done("time mode breathing stalled after switch");
                    else done();
                }, 220);
            }, 220);

            function cleanup():void {
                player.cancel();
                if (pet.parent) t.root.removeChild(pet);
            }
        });

        t.add("ImgPet/all 13 actions in frame mode (24fps)", function (done:Function):void {
            runAllLabels(t, false, 24, done);
        });

        t.add("ImgPet/all 13 actions in time mode (10fps catch-up)", function (done:Function):void {
            runAllLabels(t, true, 10, done);
        });

        t.add("ImgPet/prepareAttack suppresses default effect when effectUrl provided", function (done:Function):void {
            var pet:ImgPet = makePet();
            t.root.addChild(pet);
            var player:PetActionPlayer = new PetActionPlayer(pet, true);
            var effectsLayer:Sprite = pet.getChildAt(2) as Sprite;
            t.root.stage.frameRate = 24;

            var maxW:Number = 0;
            pet.prepareAttack([{frame: 0, damages: [100]}], false, false);
            player.play(FighterActionType.ATK_PHY, function ():void {
                player.cancel();
                t.root.removeChild(pet);
                if (maxW > 0) done("default effect rendered despite custom effectUrl (w=" + maxW + ")");
                else done();
            }, function (cur:int, tot:int):void {
                var b:Rectangle = effectsLayer.getBounds(pet);
                if (b.width > maxW) maxW = b.width;
            });
        });

        t.add("ImgPet/prepareAttack miss suppresses post-impact default effect", function (done:Function):void {
            var pet:ImgPet = makePet();
            t.root.addChild(pet);
            var player:PetActionPlayer = new PetActionPlayer(pet, true);
            var effectsLayer:Sprite = pet.getChildAt(2) as Sprite;
            t.root.stage.frameRate = 24;

            var visibleAfterImpact:Boolean = false;
            pet.prepareAttack([{frame: 0, damages: [0]}], true, true);
            player.play(FighterActionType.ATK_PHY, function ():void {
                player.cancel();
                t.root.removeChild(pet);
                if (visibleAfterImpact) done("default attack effect remained visible after miss impact");
                else done();
            }, function (cur:int, tot:int):void {
                if (cur >= Math.ceil(tot * 0.65) && effectsLayer.numChildren > 0 && effectsLayer.getChildAt(0).visible) {
                    visibleAfterImpact = true;
                }
            });
        });

        t.add("ImgPet/2v2 reparent preserves DEAD and resumes IDLE", function (done:Function):void {
            var slotA:Sprite = new Sprite();
            var slotB:Sprite = new Sprite();
            t.root.addChild(slotA);
            t.root.addChild(slotB);
            var pet:ImgPet = makePet();
            slotA.addChild(pet);
            var player:PetActionPlayer = new PetActionPlayer(pet, true);
            var body:Sprite = pet.getChildByName("imageBody") as Sprite;
            t.root.stage.frameRate = 24;

            player.setPose(FighterActionType.DEAD);
            setTimeout(function ():void {
                if (pet.currentFrameLabel !== FighterActionType.DEAD || body.alpha >= 0.25) {
                    cleanup();
                    done("DEAD did not hold faded pose");
                    return;
                }
                slotB.addChild(pet);
                setTimeout(function ():void {
                    if (pet.currentFrameLabel !== FighterActionType.DEAD || body.alpha >= 0.25) {
                        cleanup();
                        done("reparent resurrected DEAD pet to " + pet.currentFrameLabel + " alpha=" + body.alpha);
                        return;
                    }
                    // 切回 IDLE 再换槽位应继续呼吸
                    player.setPose(FighterActionType.IDLE);
                    slotA.addChild(pet);
                    var p0:String = poseOf(body);
                    setTimeout(function ():void {
                        var p1:String = poseOf(body);
                        cleanup();
                        if (p1 === p0) done("IDLE did not resume breathing after reparent");
                        else done();
                    }, 220);
                }, 250);
            }, 1200);

            function cleanup():void {
                player.cancel();
                if (slotA.parent) t.root.removeChild(slotA);
                if (slotB.parent) t.root.removeChild(slotB);
            }
        });

        t.add("ImgPet/cancel and repeated hurt restart", function (done:Function):void {
            var pet:ImgPet = makePet();
            t.root.addChild(pet);
            var player:PetActionPlayer = new PetActionPlayer(pet, true);
            t.root.stage.frameRate = 24;
            var oldDone:Boolean = false;
            var newDone:int = 0;

            player.play(FighterActionType.ATK_POW, function ():void { oldDone = true; });
            setTimeout(function ():void {
                player.cancel();
                player.restart(FighterActionType.UNDER_ATK, function ():void {
                    ++newDone;
                    setTimeout(function ():void {
                        player.cancel();
                        t.root.removeChild(pet);
                        if (oldDone) done("cancelled ImgPet callback fired");
                        else if (newDone !== 1) done("expected 1 hurt done (got " + newDone + ")");
                        else done();
                    }, 120);
                });
            }, 80);
        });
    }

    private static function runAllLabels(t:TestRunner, timed:Boolean, fps:Number, done:Function):void {
        var pet:ImgPet = makePet();
        t.root.addChild(pet);
        var player:PetActionPlayer = new PetActionPlayer(pet, timed);
        var body:Sprite = pet.getChildByName("imageBody") as Sprite;
        var effectsLayer:Sprite = pet.getChildAt(2) as Sprite;
        t.root.stage.frameRate = fps;

        var i:int = 0;
        step();

        function step():void {
            if (i >= ALL_ACTION_LABELS.length) {
                player.cancel();
                t.root.removeChild(pet);
                t.root.stage.frameRate = 24;
                done();
                return;
            }
            var label:String = ALL_ACTION_LABELS[i++];
            var hits:int = 0;
            var last:int = 0;
            var total:int = 0;
            var unique:int = 0;
            var seen:Object = {};
            var maxEffW:Number = 0;
            var started:int = getTimer();

            var onHit:Function = function (e:Event):void {
                ++hits;
                if (label === FighterActionType.ATK_SPE) pet.pulseImpact();
            };
            pet.addEventListener("hit", onHit);

            player.play(label, function ():void {
                pet.removeEventListener("hit", onHit);
                var elapsed:int = getTimer() - started;
                var isAtk:Boolean = FighterActionType.atk().indexOf(label) >= 0;
                try {
                    t.assertEqual(last, total, label + " reached final frame");
                    t.assertEqual(hits, isAtk ? 1 : 0, label + " hit count");
                    if (label !== FighterActionType.BLANK) t.assert(unique > 1, label + " transform changes");
                    if (label === FighterActionType.BLANK) t.assert(!body.visible, "BLANK hides body");
                    if (label === FighterActionType.DEAD) t.assert(body.alpha < 0.25, "DEAD fades alpha");
                    if (label === FighterActionType.ATK_PHY || label === FighterActionType.ATK_SPE ||
                        label === FighterActionType.ATK_BUF || label === FighterActionType.ATK_POW ||
                        label === FighterActionType.UNDER_ATK || label === FighterActionType.UNDER_ULTRA ||
                        label === FighterActionType.MISS) {
                        t.assert(maxEffW > 20, label + " default effect visible");
                    }
                    t.assert(effectsLayer.getBounds(pet).isEmpty(), label + " effect cleared");
                    if (timed && total >= 16) {
                        var expected:int = total * PetActionPlayer.FRAME_MS;
                        t.assert(elapsed >= expected - 200 && elapsed <= expected + 700,
                            label + " elapsed " + elapsed + "ms vs " + expected + "ms");
                    }
                } catch (e:Error) {
                    player.cancel();
                    t.root.removeChild(pet);
                    t.root.stage.frameRate = 24;
                    done(e.message);
                    return;
                }
                step();
            }, function (cur:int, tot:int):void {
                t.assert(cur >= last, label + " monotonic");
                last = cur;
                total = tot;
                var k:String = poseOf(body);
                if (!seen[k]) { seen[k] = true; ++unique; }
                if (label !== FighterActionType.BLANK) {
                    var b:Rectangle = effectsLayer.getBounds(pet);
                    if (b.width > maxEffW) maxEffW = b.width;
                }
                if (FighterActionType.atk().indexOf(label) >= 0) {
                    var pts:Array = [{frame: 27, damages: [10]}, {frame: 37, damages: [20]}, {frame: 55, damages: [30]}];
                    var a:int = pet.mappedHitFrame(pts, 0);
                    var b2:int = pet.mappedHitFrame(pts, 1);
                    var c:int = pet.mappedHitFrame(pts, 2);
                    t.assert(a >= 1 && a <= b2 && b2 <= c && c <= tot, label + " mappedHitFrame order");
                }
            });
        }
    }

    private static function makePet():ImgPet {
        var bd:BitmapData = new BitmapData(120, 120, true, 0);
        bd.fillRect(new Rectangle(10, 10, 100, 100), 0xff3399ff);
        return new ImgPet(new Bitmap(bd));
    }

    private static function poseOf(body:Sprite):String {
        return [body.x.toFixed(2), body.y.toFixed(2), body.scaleX.toFixed(3),
            body.scaleY.toFixed(3), body.rotation.toFixed(2), body.alpha.toFixed(2), body.visible].join(",");
    }
}
}
