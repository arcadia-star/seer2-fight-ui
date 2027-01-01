package {
import animation.event.Events;
import animation.ext.ImgPet;
import animation.layer.BackLayer;
import animation.layer.FrontLayer;
import animation.layer.SoundLayer;
import animation.pet.MovePlayer;
import animation.pet.PetModel;
import data.FightPet;
import data.pet.ChangeData;
import data.pet.EndData;
import data.pet.EventData;
import data.pet.FrameData;
import data.pet.FramesData;
import enums.FightPosition;
import enums.FightSide;
import enums.FighterActionType;
import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;
import flash.geom.Rectangle;
import flash.utils.setTimeout;
import ui.PetFallback;

public class MoveAndFrameTests {
    public static function register(t:TestRunner):void {
        t.add("MovePlayer/explicit multi-hit and 100ms combo notify count", function (done:Function):void {
            var env:Object = createMoveEnv(t, new PetFallback(), new PetFallback(), true);
            var hitEvents:int = 0;
            var frame:FrameData = makeMoveFrame({
                side: FightSide.LEFT, skill: "多段连击", category: "物理",
                critical: 0, miss: 0, rate: 100, soundUrl: "", effectUrl: "",
                hits: [
                    {frame: 4, damages: [12, 35]},
                    {frame: 24, damages: [8]}
                ]
            });
            env.movePlayer.play(frame, env.left, env.right, function (e:Event):void {
                if (e.type === Events.FRAME_MOVE_HIT) ++hitEvents;
            }, function ():void {
                env.cleanup();
                if (hitEvents !== 3) done("expected 3 hit notifications (got " + hitEvents + ")");
                else done();
            });
        });

        t.add("MovePlayer/ImgPet vs ImgPet frame:0 native hit, crit, miss, ATK_BUF, ATK_POW", function (done:Function):void {
            var scenarios:Array = [
                {category: "物理", critical: 0, miss: 0, damages: [50]},
                {category: "属性", critical: 0, miss: 0, damages: [0]},
                {category: "特殊", critical: 1, miss: 0, damages: [120]},
                {category: "必杀", critical: 0, miss: 1, damages: [0]}
            ];
            var i:int = 0;
            nextScenario();

            function nextScenario():void {
                if (i >= scenarios.length) { done(); return; }
                var sc:Object = scenarios[i++];
                var env:Object = createMoveEnv(t, makeImgPet(), makeImgPet(), i % 2 === 0);
                var hits:int = 0;
                var frame:FrameData = makeMoveFrame({
                    side: FightSide.LEFT, skill: sc.category, category: sc.category,
                    critical: sc.critical, miss: sc.miss, rate: 100, soundUrl: "", effectUrl: "",
                    hits: [{frame: 0, damages: sc.damages}]
                });
                env.movePlayer.play(frame, env.left, env.right, function (e:Event):void {
                    if (e.type === Events.FRAME_MOVE_HIT) ++hits;
                }, function ():void {
                    env.cleanup();
                    if (hits !== 1) { done(sc.category + " expected 1 hit (got " + hits + ")"); return; }
                    nextScenario();
                });
            }
        });

        t.add("MovePlayer/fallback hit fires on attack finish when SWF emits no native hit", function (done:Function):void {
            var silentPet:MovieClip = new SilentAttackPet();
            var env:Object = createMoveEnv(t, silentPet, makeImgPet(), true);
            var hits:int = 0;
            var frame:FrameData = makeMoveFrame({
                side: FightSide.LEFT, skill: "无事件攻击", category: "物理",
                critical: 0, miss: 0, rate: 100, soundUrl: "", effectUrl: "",
                hits: [{frame: 0, damages: [40]}]
            });
            env.movePlayer.play(frame, env.left, env.right, function (e:Event):void {
                if (e.type === Events.FRAME_MOVE_HIT) ++hits;
            }, function ():void {
                env.cleanup();
                if (hits !== 1) done("expected fallback hit on finish (got " + hits + ")");
                else done();
            });
        });

        t.add("MovePlayer/cancel mid-combo clears pending combo timers", function (done:Function):void {
            var env:Object = createMoveEnv(t, new PetFallback(), new PetFallback(), true);
            var hits:int = 0;
            var completed:Boolean = false;
            var frame:FrameData = makeMoveFrame({
                side: FightSide.LEFT, skill: "长连击", category: "物理",
                critical: 0, miss: 0, rate: 100, soundUrl: "", effectUrl: "",
                hits: [{frame: 1, damages: [10, 10, 10, 10, 10]}]
            });
            env.movePlayer.play(frame, env.left, env.right, function (e:Event):void {
                if (e.type === Events.FRAME_MOVE_HIT) {
                    ++hits;
                    if (hits === 1) {
                        env.movePlayer.cancel();
                        // 若 100ms 连击定时器未清理，600ms 内剩余 4 段都会触发。
                        setTimeout(function ():void {
                            env.cleanup();
                            if (completed) done("cancelled MovePlayer completed");
                            else if (hits !== 1) done("combo timers not cleared after cancel (hits=" + hits + ")");
                            else done();
                        }, 600);
                    }
                }
            }, function ():void {
                completed = true;
            });
        });

        t.add("FramePlayer/buildVersion, modes, uiStyle, sleep preemption, move, event, and end", function (done:Function):void {
            var fp:FramePlayer = new FramePlayer();
            t.root.addChild(fp);
            t.assert(fp.buildVersion() != null && fp.buildVersion().length > 0, "buildVersion non-empty");
            fp.updateAnimationMode(FramesData.ANIMATION_MODE_TIME);
            fp.updateUiStyle(1);
            fp.updateUiStyle(0);
            fp.updateGlobalSound(0);
            fp.updateMapSound(0);

            // 1. 抢占测试：sleep 帧被新帧打断后旧回调不得触发
            var staleFired:Boolean = false;
            fp.playFrame(FrameData.from({sleep: 200}), function ():void { staleFired = true; });
            fp.playFrame(FrameData.from({sleep: 50}), function ():void {
                // 2. 数据初始化帧（空 petSwf 离线回退到 PetFallback，零外网请求）
                fp.playFrame(FrameData.from({data: offlineArenaObj(1)}), function ():void {
                    // 3. 离线 Move 帧（验证 FramePlayer -> PetLayer -> MovePlayer -> UILayer 完整链路）
                    var moveFrame:FrameData = FrameData.from({
                        move: {
                            side: FightSide.LEFT, skill: "离线撞击", category: "物理",
                            critical: 0, miss: 0, rate: 100, soundUrl: "", effectUrl: "",
                            hits: [{frame: 0, damages: [35]}]
                        },
                        data: offlineArenaObj(2)
                    });
                    fp.playFrame(moveFrame, function ():void {
                        // 4. Event 帧 (HP_INCREASE)
                        var eventFrame:FrameData = FrameData.from({
                            event: {side: FightSide.LEFT, type: EventData.HP_INCREASE, change: 30, delay: 40},
                            data: offlineArenaObj(3)
                        });
                        fp.playFrame(eventFrame, function ():void {
                            // 5. End 帧 (HIDDEN，播完 KO 后自动结束，无需人工点击弹窗)
                            var endFrame:FrameData = FrameData.from({
                                end: {winner: FightSide.LEFT, alert: EndData.HIDDEN},
                                data: offlineArenaObj(4)
                            });
                            fp.playFrame(endFrame, function ():void {
                                setTimeout(function ():void {
                                    t.root.removeChild(fp);
                                    if (staleFired) done("preempted sleep callback still fired");
                                    else done();
                                }, 220);
                            });
                        });
                    });
                });
            });
        });

        t.add("FramePlayer/change REPLACE completes left capsule and right entrance", function (done:Function):void {
            var fp:FramePlayer = new FramePlayer();
            t.root.addChild(fp);
            fp.updateAnimationMode(FramesData.ANIMATION_MODE_TIME);
            fp.updateGlobalSound(0);
            fp.updateMapSound(0);
            fp.playFrame(FrameData.from({data: offlineArenaObj(1)}), function ():void {
                var changeFrame:FrameData = FrameData.from({
                    change: {left: ChangeData.REPLACE, right: ChangeData.REPLACE},
                    data: offlineArenaObj(2)
                });
                fp.playFrame(changeFrame, function ():void {
                    t.root.removeChild(fp);
                    done();
                });
            });
        });

        // 回归 ShrinkBar 溢出卡死：怒气/血量超出上限或 maxAnger=0 时，smooth 过渡必须正常收敛并触发 whenSettled。
        t.add("FramePlayer/ShrinkBar clamps over-max anger and ATK_BUF without hanging", function (done:Function):void {
            var fp:FramePlayer = new FramePlayer();
            t.root.addChild(fp);
            fp.updateUiStyle(1);
            fp.updateAnimationMode(FramesData.ANIMATION_MODE_TIME);
            fp.updateGlobalSound(0);
            fp.updateMapSound(0);

            var initArena:Object = offlineArenaObj(1);
            initArena.left.pets[0].anger = 80;
            initArena.right.pets[0].anger = 100;
            fp.playFrame(FrameData.from({data: initArena}), function ():void {
                var overflowArena:Object = offlineArenaObj(2);
                overflowArena.left.pets[0].anger = 120;
                overflowArena.right.pets[0].anger = 140;
                overflowArena.right.pets[0].hp = 600;
                var bufFrame:FrameData = FrameData.from({
                    move: {
                        side: FightSide.LEFT, skill: "属性", category: "属性",
                        critical: 0, miss: 0, rate: 100, soundUrl: "", effectUrl: "",
                        hits: [{frame: 0, damages: [0]}]
                    },
                    data: overflowArena
                });
                fp.playFrame(bufFrame, function ():void {
                    var zeroMaxArena:Object = offlineArenaObj(3);
                    zeroMaxArena.left.pets[0].anger = 0;
                    zeroMaxArena.left.pets[0].maxAnger = 0;
                    zeroMaxArena.right.pets[0].anger = -10;
                    fp.playFrame(FrameData.from({smooth: FrameData.SMOOTH_TRUE, data: zeroMaxArena}), function ():void {
                        t.root.removeChild(fp);
                        done();
                    });
                });
            });
        });

        // 回归单帧 Move 内合体/变身原地换模与低怒气禁用态技能仍可点击派发 OperateEvent
        t.add("FramePlayer/Move frame swaps morphed/fused attacker model in-place and allows clicking disabled skills", function (done:Function):void {
            var fp:FramePlayer = new FramePlayer();
            t.root.addChild(fp);
            fp.updateAnimationMode(FramesData.ANIMATION_MODE_TIME);
            fp.updateGlobalSound(0);
            fp.updateMapSound(0);

            var initArena:Object = offlineArenaObj(1);
            initArena.left.pets[0].skills = [{
                id: 10001, name: "怒气不足技能", power: 80, anger: 50,
                category: "物理", typeIcon: "internal://UI_PetTypeIcon_1", tips: "", enable: false
            }];
            fp.playFrame(FrameData.from({data: initArena}), function ():void {
                var operatedSkill:int = 0;
                fp.addEventListener("operateEnd", function (e:Object):void {
                    if (e.data) operatedSkill = e.data.skill;
                });
                var uiLayer:Object = fp.getChildAt(2);
                uiLayer.controlPanel.skills.skill0.dispatchEvent(new flash.events.MouseEvent(flash.events.MouseEvent.CLICK, true, true));
                if (operatedSkill !== 10001) {
                    t.root.removeChild(fp);
                    done("expected disabled skill click to dispatch 10001 (got " + operatedSkill + ")");
                    return;
                }

                var fusedArena:Object = offlineArenaObj(1);
                fusedArena.left.pets[0].pid = 104;
                fusedArena.left.pets[0].name = "凯伊";
                fusedArena.left.pets[0].petSwf = "/offline-fused-2999.swf";
                var fuseMoveFrame:FrameData = FrameData.from({
                    move: {
                        side: FightSide.LEFT, skill: "雷鸣炎破斩", category: "合体",
                        critical: 0, miss: 0, rate: 100, soundUrl: "", effectUrl: "",
                        hits: [{frame: 0, damages: [227]}]
                    },
                    data: fusedArena
                });
                fp.playFrame(fuseMoveFrame, function ():void {
                    t.root.removeChild(fp);
                    done();
                });
            });
        });
    }

    private static function createMoveEnv(t:TestRunner, leftClip:MovieClip, rightClip:MovieClip, timeDriven:Boolean):Object {
        var container:Sprite = new Sprite();
        var bg:BackLayer = new BackLayer();
        var fg:FrontLayer = new FrontLayer();
        var sound:SoundLayer = new SoundLayer();
        sound.updateGlobalSound(0);
        sound.updateMapSound(0);
        container.addChild(bg);
        var left:FightPet = FightPet.build(FightSide.LEFT, FightPosition.MAIN);
        var right:FightPet = FightPet.build(FightSide.RIGHT, FightPosition.MAIN);
        left.slot.addChild(leftClip);
        right.slot.addChild(rightClip);
        left.model = new PetModel("test://left", leftClip, timeDriven);
        right.model = new PetModel("test://right", rightClip, timeDriven);
        container.addChild(left.slot);
        container.addChild(right.slot);
        container.addChild(fg);
        t.root.addChild(container);
        var mp:MovePlayer = new MovePlayer(bg, fg, sound);
        return {
            left: left,
            right: right,
            movePlayer: mp,
            cleanup: function ():void {
                mp.cancel();
                left.model.player.cancel();
                right.model.player.cancel();
                if (container.parent) t.root.removeChild(container);
            }
        };
    }

    private static function makeImgPet():ImgPet {
        var bd:BitmapData = new BitmapData(100, 100, true, 0);
        bd.fillRect(new Rectangle(5, 5, 90, 90), 0xff44cc88);
        return new ImgPet(new Bitmap(bd));
    }

    private static function makeMoveFrame(moveObj:Object):FrameData {
        return FrameData.from({
            move: moveObj,
            data: {
                round: 1,
                left: {pets: [{pid: 1, position: 1, hp: 500, maxHp: 500, anger: 50, maxAnger: 100}]},
                right: {pets: [{pid: 2, position: 1, hp: 500, maxHp: 500, anger: 50, maxAnger: 100}]}
            }
        });
    }

    private static function offlineArenaObj(round:int):Object {
        return {
            round: round,
            mapSwf: "",
            mapSound: "",
            weatherIcon: "internal://UI_WeatherIcon1",
            weatherTips: "",
            left: {
                pets: [{
                    pid: 1, petIcon: "internal://UI_WeatherIcon1", petSwf: "", petSound: "",
                    name: "LeftPet", level: 100, typeIcon: "internal://UI_PetTypeIcon_1",
                    position: 1, alive: 1, anger: 40, maxAnger: 100, hp: 400, maxHp: 500, rate: 100,
                    skills: [], buffs: []
                }]
            },
            right: {
                pets: [{
                    pid: 2, petIcon: "internal://UI_WeatherIcon1", petSwf: "", petSound: "",
                    name: "RightPet", level: 100, typeIcon: "internal://UI_PetTypeIcon_2",
                    position: 1, alive: 1, anger: 40, maxAnger: 100, hp: 400, maxHp: 500, rate: 100,
                    skills: [], buffs: []
                }]
            }
        };
    }
}
}

import enums.FighterActionType;
import flash.display.MovieClip;

class SilentAttackPet extends MovieClip {
    private var child:MovieClip = new MovieClip();
    public function SilentAttackPet() {
        addChild(child);
    }
    override public function get currentLabels():Array {
        return [
            {name: FighterActionType.IDLE},
            {name: FighterActionType.ATK_PHY},
            {name: FighterActionType.UNDER_ATK}
        ];
    }
    override public function gotoAndStop(frame:Object, scene:String = null):void {
    }
}
