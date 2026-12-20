package animation.layer {
import animation.event.Events;
import animation.pet.MovePlayer;
import animation.pet.PetModel;

import com.greensock.TweenLite;
import com.greensock.easing.Strong;

import data.FightPet;
import data.pet.ChangeData;
import data.pet.EventData;
import data.pet.FrameData;
import data.pet.PetData;

import enums.FightPosition;
import enums.FightSide;
import enums.FighterActionType;

import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;
import flash.events.ErrorEvent;
import flash.utils.setTimeout;

import ui.PetFallback;
import utils.CacheUtils;
import utils.Utils;

public class PetLayer extends Sprite {
    public static const IDLE:String = FighterActionType.IDLE;
    public static const LEFT_SUB:int = 0;
    public static const RIGHT_SUB:int = 1;
    public static const LEFT_MAIN:int = 2;
    public static const RIGHT_MAIN:int = 3;

    private var movePlayer:MovePlayer;
    private var fighters:Vector.<FightPet>;
    private const _requests:Array = [];

    public function cancelLoads():void {
        ++_version;
        if (movePlayer) {
            movePlayer.cancel();
            movePlayer = null;
        }
        for each (var cancel:Function in _requests) cancel();
        _requests.length = 0;
    }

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
            addChild(fighter.model.clip);
        }
    }

    public function initData(frame:FrameData, cb:Function):void {
        cancelLoads();
        var complete:Function = ifCurrent(function ():void {
            if (cb != null) cb(Events.framePlayEnd());
        });
        if (frame.move) {
            playMove(frame, cb, complete);
        } else if (frame.event) {
            playEvent(frame, complete);
        } else {
            syncPets(frame, complete, frame.start ? null : cb);
        }
    }

    // 只在登记异步回调时捕获当前帧。切帧后，旧回调不再改变舞台。
    private function ifCurrent(callback:Function):Function {
        var version:int = _version;
        return function ():void {
            if (version === _version) callback();
        };
    }

    private function playMove(frame:FrameData, notify:Function, complete:Function):void {
        var left:Boolean = frame.move.side === FightSide.LEFT;
        var attacker:FightPet = fighters[left ? LEFT_MAIN : RIGHT_MAIN];
        var defender:FightPet = fighters[left ? RIGHT_MAIN : LEFT_MAIN];
        setChildIndex(defender.model.clip, numChildren - 2);
        setChildIndex(attacker.model.clip, numChildren - 1);
        movePlayer = new MovePlayer(bgLayer, fgLayer, soundLayer);
        movePlayer.play(frame, attacker, defender, notify, ifCurrent(function ():void {
            movePlayer = null;
            complete();
        }));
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
            // 位置保留自己的显示层级，模型连同地址和播放器一起换位。
            swapChildren(main.model.clip, sub.model.clip);
            var temp:PetModel = main.model;
            main.model = sub.model;
            sub.model = temp;
            complete();
        }));

        function moveTo(from:FightPet, to:FightPet):Function {
            return function (done:Function):void {
                TweenLite.to(from.model.clip, 0.5, {
                    x: to.x, y: to.y, scaleX: to.scaleX, scaleY: to.scaleY,
                    ease: Strong.easeIn, onComplete: done
                });
            };
        }
    }

    private function syncPets(frame:FrameData, complete:Function, notify:Function = null):void {
        var pets:Vector.<PetData> = frame.data.activePets;
        var remaining:int = pets.length;
        var change:ChangeData = frame.change;
        for (var i:int = 0; i < pets.length; ++i) {
            var action:int = ChangeData.DEFAULT;
            if (frame.start) action = ChangeData.REPLACE;
            else if (change && i == LEFT_MAIN) action = change.left;
            else if (change && i == RIGHT_MAIN) action = change.right;
            var pet:PetData = pets[i];
            var missing:Boolean = frame.start && pet && frame.start.missingPets[pet.petSwf];
            syncPet(fighters[i], pet, action, done, missing, notify);
        }

        function done():void {
            if (--remaining == 0) Utils.async(complete);
        }
    }

    private function hidePet(fighter:FightPet):void {
        fighter.model.player.cancel();
        fighter.model.clip.visible = false;
    }

    private function syncPet(fighter:FightPet, petData:PetData, change:int, done:Function, missing:Boolean, notify:Function):void {
        if (!petData) {
            hidePet(fighter);
            done();
            return;
        }
        if (!change && fighter.model.clip.visible && fighter.model.url === petData.petSwf) {
            fighter.model.player.setPose(petData.pose);
            done();
            return;
        }

        var version:int = _version;
        if (missing) {
            show(new PetFallback());
            return;
        }
        var cancel:Function = CacheUtils.loadPet(petData.petSwf, show, 0, function(error:ErrorEvent):void {
            dispatchEvent(Events.resourceWarning("精灵加载失败，使用默认精灵", error));
            show(new PetFallback());
        });
        if (cancel != null) _requests.push(cancel);

        function show(pet:MovieClip):void {
            if (version !== _version) return;
            var previous:MovieClip = fighter.model.clip;
            if (change === ChangeData.REPLACE) {
                replacePet(fighter, petData, pet, done, notify);
            } else if (change === ChangeData.MORPH && Utils.hasLabel(previous, FighterActionType.CHANGE_STATUS)) {
                setChildIndex(previous, numChildren - 1);
                fighter.model.player.play(FighterActionType.CHANGE_STATUS, ifCurrent(swap));
            } else {
                swap();
            }

            function swap():void {
                removeChild(previous);
                placePet(fighter, pet, petData.petSwf);
                fighter.model.player.setPose(petData.pose);
                done();
            }
        }
    }

    private function placePet(fighter:FightPet, pet:MovieClip, url:String):void {
        addChildAt(pet, fighter.depth);
        pet.x = fighter.x;
        pet.y = fighter.y;
        pet.scaleX = fighter.scaleX;
        pet.scaleY = fighter.scaleY;
        fighter.model.player.cancel();
        fighter.model = new PetModel(url, pet);
    }

    private function replacePet(fighter:FightPet, petData:PetData, pet:MovieClip, done:Function, notify:Function):void {
        var self:PetLayer = this;
        var previous:MovieClip = fighter.model.clip;
        var version:int = _version;
        var left:Boolean = fighter.side === FightSide.LEFT;
        var exiting:Boolean = true;
        var remaining:int = left ? 0 : 2;
        TweenLite.to(previous, 0.5, {x: left ? -200 : 1160, ease: Strong.easeIn, onComplete: onExit});

        // 左侧等胶囊打开再放入精灵，胶囊播完才结束本帧。右侧等退场滑出与出场动作播完才结束本帧。
        if (left) {
            fgLayer.playLeftPresent(fighter, onEnter, done);
        } else {
            onEnter();
        }

        function finishRight():void {
            if (version !== _version) return;
            if (--remaining === 0) done();
        }

        // 退场和入场并行。先退完就暂时隐藏，先入场则等旧模型滑出后移除。
        function onExit():void {
            exiting = false;
            previous.visible = false;
            if (fighter.model.clip !== previous && previous.parent === self) removeChild(previous);
            if (!left) finishRight();
        }

        function onEnter():void {
            if (version !== _version) {
                previous.x = fighter.x;
                previous.visible = true;
                return;
            }
            if (left) soundLayer.playPetSound(petData.petSound);
            if (!exiting && previous.parent === self) removeChild(previous);
            placePet(fighter, pet, petData.petSwf);
            // 模型上场时刷新面板，动画播完后才允许下一次操作。
            if (notify != null) notify(Events.framePetEnter());
            if (!left && Utils.hasLabel(pet, FighterActionType.PRESENT)) {
                var model:PetModel = fighter.model;
                model.player.play(FighterActionType.PRESENT, function ():void {
                    model.player.setPose(petData.pose);
                    finishRight();
                });
            } else {
                fighter.model.player.setPose(petData.pose);
                if (!left) finishRight();
            }
        }
    }

}
}
