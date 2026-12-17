package animation.layer {
import animation.event.Events;

import com.greensock.TweenLite;
import com.greensock.easing.Strong;

import data.FightPet;
import data.pet.ArenaData;
import data.pet.ChangeData;
import data.pet.EventData;
import data.pet.FrameData;
import data.pet.MoveData;
import data.pet.PetData;

import enums.FightPosition;
import enums.FightSide;
import enums.FighterActionType;
import enums.SkillCategoryName;

import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;
import flash.utils.setTimeout;

import utils.CacheUtils;
import utils.Utils;

public class PetLayer extends Sprite {
    public static const IDLE:String = FighterActionType.IDLE;
    public static const LEFT_SUB:int = 0;
    public static const RIGHT_SUB:int = 1;
    public static const LEFT_MAIN:int = 2;
    public static const RIGHT_MAIN:int = 3;
    private static const COMBO_INTERVAL_MS:int = 100;

    private var fighters:Vector.<FightPet>;

    public var bgLayer:BackLayer;
    public var fgLayer:FrontLayer;
    public var soundLayer:SoundLayer;

    public var _version:int;

    public function PetLayer() {
        fighters = new <FightPet>[
            FightPet.build(FightSide.LEFT, FightPosition.SUB),
            FightPet.build(FightSide.RIGHT, FightPosition.SUB),
            FightPet.build(FightSide.LEFT, FightPosition.MAIN),
            FightPet.build(FightSide.RIGHT, FightPosition.MAIN)
        ];
        for each (var fighter:FightPet in fighters) {
            addChild(fighter.pet);
        }
    }

    public function initData(frame:FrameData, cb:Function):void {
        ++_version;
        var complete:Function = ifCurrent(function ():void {
            if (cb != null) cb(Events.framePlayEnd());
        });
        if (frame.move) {
            playMove(frame, cb, complete);
        } else if (frame.event) {
            playEvent(frame, complete);
        } else {
            syncPets(frame, complete);
        }
    }

    // 只在登记异步回调时捕获当前帧。切帧后，旧回调不再改变舞台。
    private function ifCurrent(callback:Function):Function {
        var version:int = _version;
        return function ():void {
            if (version === _version) callback();
        };
    }

    // 攻击动作和受击序列并行，双方都收尾后才能进入下一帧。
    private function playMove(frame:FrameData, notify:Function, complete:Function):void {
        var move:MoveData = frame.move;
        var fromLeft:Boolean = move.side === FightSide.LEFT;
        var attacker:FightPet = fighters[fromLeft ? LEFT_MAIN : RIGHT_MAIN];
        var defender:FightPet = fighters[fromLeft ? RIGHT_MAIN : LEFT_MAIN];
        var source:PetData = fromLeft ? frame.data.left.master : frame.data.right.master;
        var target:PetData = fromLeft ? frame.data.right.master : frame.data.left.master;
        var label:String = SkillCategoryName.atkLabel(move.category);
        var remaining:int = 0;
        for each (var point:Object in move.hits) remaining += point.damages.length;

        var first:Boolean = true;
        var pending:int = 2;
        var cancelHurt:Function;
        var moveVersion:int = _version;

        setChildIndex(defender.pet, numChildren - 2);
        setChildIndex(attacker.pet, numChildren - 1);
        watchModelHits(attacker.pet, move.hits, onHit);
        startAttack(attacker, move, label, source.pose, partDone);

        function onHit(damage:int, moreInPoint:Boolean):void {
            // 不同打击点的连击可以交错，最后播放的一段才是整次攻击的末段。
            remaining--;
            if (notify != null) notify(Events.frameMoveHit());
            if (first) playHitStart(move, label, defender.side);
            if (!remaining) fgLayer.playSkillEffect(move.effectUrl, attacker.side);

            if (label === FighterActionType.ATK_BUF) {
                first = false;
                updateStatus(defender.pet, target.pose);
                if (!remaining) partDone();
                return;
            }

            showDamage(move, defender.side, damage);
            if (first) playImpact(move, label, source.maxHp);
            if (cancelHurt != null) cancelHurt();
            var hurt:String = moreInPoint ? FighterActionType.UNDER_ATK : hurtLabel(move);
            if (!Utils.hasLabel(defender.pet, hurt)) hurt = FighterActionType.UNDER_ATK;
            first = false;
            cancelHurt = HurtPlayback.start(defender.pet, hurt, function ():Boolean {
                return moveVersion === _version;
            }, moreInPoint ? null : finishHurt);
        }

        function finishHurt():void {
            finishAction(defender.pet, target.pose);
            if (!remaining) partDone();
        }

        function partDone():void {
            if (--pending === 0) Utils.async(complete);
        }
    }

    private function startAttack(attacker:FightPet, move:MoveData, label:String, pose:String, done:Function):void {
        if (FighterActionType.superAtk().indexOf(label) >= 0) {
            fgLayer.playSuperAtkStart(attacker.side);
            bgLayer.vibrate();
            soundLayer.playSkillSound(move.soundUrl);
        }
        updateStatus(attacker.pet, label);
        onActionEnd(attacker.pet, function ():void {
            finishAction(attacker.pet, pose);
            done();
            // 对没有原生命中事件的模型，收招即命中。已命中的一次性监听已被移除。
            attacker.pet.dispatchEvent(new Event("hit"));
        });
    }

    private function playHitStart(move:MoveData, label:String, side:int):void {
        if (move.hitTipIds) fgLayer.playHitTips(move.hitTipIds, side);
        if (FighterActionType.superAtk().indexOf(label) < 0) soundLayer.playSkillSound(move.soundUrl);
    }

    private function watchModelHits(pet:MovieClip, points:Array, hit:Function):void {
        if (points[0].frame === 0) {
            Utils.once(pet, "hit", ifCurrent(function ():void {
                playPoint(points[0].damages, hit);
            }));
            return;
        }

        var next:int = 0;
        watchAction(pet, function (action:MovieClip):Boolean {
            while (next < points.length && points[next].frame <= action.currentFrame) {
                playPoint(points[next++].damages, hit);
            }
            if (next < points.length && action.currentFrame === action.totalFrames) {
                throw new RangeError("打击帧 " + points[next].frame + " 超出动作总帧数 " + action.totalFrames);
            }
            return next === points.length;
        });
    }

    // 每个打击点独立开始，首段立即播放，后续段不阻塞模型时间轴。
    private function playPoint(damages:Array, hit:Function):void {
        var index:int = 0;
        var next:Function = ifCurrent(play);
        play();

        function play():void {
            var damage:int = damages[index++];
            var more:Boolean = index < damages.length;
            hit(damage, more);
            if (more) setTimeout(next, COMBO_INTERVAL_MS);
        }
    }

    private function showDamage(move:MoveData, side:int, damage:int):void {
        if (move.miss > 0) {
            fgLayer.playMiss(side);
        } else if (damage > 0) {
            fgLayer.playHpReduceSplash(side, damage, move.critical, move.rate);
        } else {
            fgLayer.playAbsorb(side);
        }
    }

    private function playImpact(move:MoveData, label:String, maxHp:int):void {
        if (move.miss <= 0 && move.critical > 0) {
            fgLayer.playCriticalHit();
            if (label === FighterActionType.ATK_PHY) bgLayer.drift(move.side);
        }
        if (move.totalDamage() / maxHp > 0.33) bgLayer.vibrate();
    }

    private function hurtLabel(move:MoveData):String {
        if (move.miss > 0) return FighterActionType.MISS;
        if (move.critical > 0) return FighterActionType.UNDER_ULTRA;
        return FighterActionType.UNDER_ATK;
    }

    private function playEvent(frame:FrameData, complete:Function):void {
        var event:EventData = frame.event;
        var side:int = event.side;
        switch (event.type) {
            case EventData.CATCH_FAILED:
                fgLayer.playCatchFailed(ifCurrent(refresh));
                return;
            case EventData.CATCH_SUCCESS:
                fgLayer.playCatchSuccess(ifCurrent(onCapture), complete);
                return;
            case EventData.PET_EXCHANGE:
                exchangePets(side, refresh);
                return;
            case EventData.HP_INCREASE:
                fgLayer.playHPIncrease(side, event.change);
                break;
            case EventData.HP_DECREASE:
                fgLayer.playHPDecrease(side, event.change);
                break;
            case EventData.ITEM_HP:
                fgLayer.playItemUse(side, 0, 1, event.change);
                break;
            case EventData.ITEM_ANGER:
                fgLayer.playItemUse(side, 0, 2, event.change);
                break;
        }
        setTimeout(ifCurrent(refresh), event.delay);

        function refresh():void {
            syncPets(frame, complete);
        }

        function onCapture():void {
            syncPets(frame, ifCurrent(function ():void {
                hidePet(fighters[RIGHT_MAIN]);
            }));
        }
    }

    private function exchangePets(side:int, complete:Function):void {
        var main:FightPet = fighters[side === FightSide.RIGHT ? RIGHT_MAIN : LEFT_MAIN];
        var sub:FightPet = fighters[side === FightSide.RIGHT ? RIGHT_SUB : LEFT_SUB];
        Utils.promiseAll([moveTo(main, sub), moveTo(sub, main)], ifCurrent(function ():void {
            var temp:MovieClip = main.pet;
            main.pet = sub.pet;
            sub.pet = temp;
            complete();
        }));

        function moveTo(from:FightPet, to:FightPet):Function {
            return function (done:Function):void {
                TweenLite.to(from.pet, 0.5, {
                    x: to.x, y: to.y, scaleX: to.scaleX, scaleY: to.scaleY,
                    ease: Strong.easeIn, onComplete: done
                });
            };
        }
    }

    private function syncPets(frame:FrameData, complete:Function):void {
        var arena:ArenaData = frame.data;
        var change:ChangeData = frame.change || new ChangeData();
        Utils.promiseAll([
            slot(LEFT_SUB, arena.left.slave),
            slot(RIGHT_SUB, arena.right.slave),
            slot(LEFT_MAIN, arena.left.master, change.left),
            slot(RIGHT_MAIN, arena.right.master, change.right)
        ], complete);

        function slot(index:int, petData:PetData, action:int = ChangeData.DEFAULT):Function {
            return function (done:Function):void {
                syncPet(fighters[index], petData, frame.start ? ChangeData.REPLACE : action, done);
            };
        }
    }

    private function hidePet(fighter:FightPet):void {
        fighter.url = FightPet.UNREACHABLE_URL;
        fighter.pet.visible = false;
    }

    private function syncPet(fighter:FightPet, petData:PetData, change:int, done:Function):void {
        if (!petData) {
            hidePet(fighter);
            done();
            return;
        }
        if (!change && fighter.url === petData.petSwf) {
            updateStatus(fighter.pet, petData.pose);
            done();
            return;
        }

        var version:int = _version;
        CacheUtils.loadPet(petData.petSwf, function (pet:MovieClip):void {
            if (version !== _version) return;
            var previous:MovieClip = fighter.pet;
            if (change === ChangeData.REPLACE) {
                replacePet(fighter, petData, pet, done);
            } else if (change === ChangeData.MORPH && Utils.hasLabel(previous, FighterActionType.CHANGE_STATUS)) {
                setChildIndex(previous, numChildren - 1);
                updateStatus(previous, FighterActionType.CHANGE_STATUS);
                onActionEnd(previous, swap);
            } else {
                swap();
            }

            function swap():void {
                removeChild(previous);
                placePet(fighter, pet, petData.petSwf);
                updateStatus(pet, petData.pose);
                done();
            }
        });
    }

    private function placePet(fighter:FightPet, pet:MovieClip, url:String):void {
        addChildAt(pet, fighter.depth);
        pet.x = fighter.x;
        pet.y = fighter.y;
        pet.scaleX = fighter.scaleX;
        pet.scaleY = fighter.scaleY;
        fighter.url = url;
        fighter.pet = pet;
    }

    private function replacePet(fighter:FightPet, petData:PetData, pet:MovieClip, done:Function):void {
        var previous:MovieClip = fighter.pet;
        var version:int = _version;
        var left:Boolean = fighter.side === FightSide.LEFT;
        var exiting:Boolean = true;
        TweenLite.to(previous, 0.5, {x: left ? -200 : 1160, ease: Strong.easeIn, onComplete: onExit});

        // 左侧等胶囊打开再放入精灵，胶囊播完才结束本帧。右侧直接出场。
        if (left) {
            fgLayer.playLeftPresent(fighter, onEnter, done);
        } else {
            onEnter();
            done();
        }

        // 退场和入场并行。先退完就暂时隐藏，先入场则等旧模型滑出后移除。
        function onExit():void {
            exiting = false;
            previous.visible = false;
            if (fighter.pet !== previous) removeChild(previous);
        }

        function onEnter():void {
            if (version !== _version) {
                previous.x = fighter.x;
                previous.visible = true;
                return;
            }
            if (left) soundLayer.playPetSound(petData.petSound);
            if (!exiting) removeChild(previous);
            placePet(fighter, pet, petData.petSwf);
            if (!left && Utils.hasLabel(pet, FighterActionType.PRESENT)) {
                pet.gotoAndStop(FighterActionType.PRESENT);
                onActionEnd(pet, function ():void {
                    finishAction(pet, petData.pose);
                });
            } else {
                updateStatus(pet, petData.pose);
            }
        }
    }

    private function finishAction(pet:MovieClip, pose:String):void {
        if (pose) {
            updateStatus(pet, pose);
        } else {
            var action:MovieClip = pet.numChildren > 0 ? pet.getChildAt(0) as MovieClip : null;
            if (action) action.stop();
        }
    }

    private function updateStatus(pet:MovieClip, label:String):void {
        if (!label) return;
        if (!Utils.hasLabel(pet, label)) {
            if (FighterActionType.atk().indexOf(label) >= 0) {
                label = FighterActionType.ATK_PHY;
            } else if (FighterActionType.hurt().indexOf(label) >= 0) {
                label = FighterActionType.UNDER_ATK;
            } else {
                label = IDLE;
            }
        }
        var stopAtLastFrame:Boolean = FighterActionType.stopAtLastFrame().indexOf(label) >= 0;
        // 状态快照可能跨多个播放帧；同一濒死/死亡/胜利动作不应重新从头播放。
        if (stopAtLastFrame && pet.currentFrameLabel === label) {
            return;
        }
        pet.gotoAndStop(label);
        if (stopAtLastFrame) {
            stopActionAtLastFrame(pet, label);
        }
    }

    private function stopActionAtLastFrame(pet:MovieClip, label:String):void {
        // 停止属于当前动作，不属于某个数据帧。切换到其他动作时撤销旧监听。
        pet.addEventListener(Event.ENTER_FRAME, onActionFrame);

        function onActionFrame(event:Event):void {
            if (pet.currentFrameLabel !== label) {
                pet.removeEventListener(Event.ENTER_FRAME, onActionFrame);
                return;
            }
            var action:MovieClip = pet.getChildAt(0) as MovieClip;
            if (action && action.currentFrame === action.totalFrames) {
                pet.removeEventListener(Event.ENTER_FRAME, onActionFrame);
                action.stop();
            }
        }
    }

    private function onActionEnd(pet:MovieClip, done:Function):Function {
        return watchAction(pet, function (action:MovieClip):Boolean {
            if (action.currentFrame !== action.totalFrames) return false;
            done();
            return true;
        });
    }

    // 持续监听与一次性回调不同：动作完成或切帧时都要解绑。
    private function watchAction(pet:MovieClip, visit:Function):Function {
        var version:int = _version;
        pet.addEventListener(Event.ENTER_FRAME, onFrame);
        return onFrame;

        function onFrame(event:Event):void {
            if (version !== _version) {
                pet.removeEventListener(Event.ENTER_FRAME, onFrame);
                return;
            }
            var action:MovieClip = pet.getChildAt(0) as MovieClip;
            if (action && visit(action)) pet.removeEventListener(Event.ENTER_FRAME, onFrame);
        }
    }
}
}
