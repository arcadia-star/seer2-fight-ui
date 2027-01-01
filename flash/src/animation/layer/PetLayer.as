package animation.layer {
import animation.event.Events;
import animation.pet.MovePlayer;
import animation.pet.PetActionPlayer;
import animation.pet.PetModel;

import com.greensock.TweenLite;
import com.greensock.easing.Strong;

import data.FightPet;
import data.pet.ChangeData;
import data.pet.EventData;
import data.pet.FrameData;
import data.pet.FramesData;
import data.pet.PetData;

import enums.FightPosition;
import enums.FightSide;
import enums.FighterActionType;

import flash.display.DisplayObject;
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.ErrorEvent;
import flash.utils.setTimeout;

import utils.CacheUtils;
import utils.Utils;
import utils.an.DisplayUtil;

public class PetLayer extends Sprite {
    public static const IDLE:String = FighterActionType.IDLE;
    public static const LEFT_SUB:int = 0;
    public static const RIGHT_SUB:int = 1;
    public static const LEFT_MAIN:int = 2;
    public static const RIGHT_MAIN:int = 3;

    private var movePlayer:MovePlayer;
    private var _timeDriven:Boolean = false;
    private var fighters:Vector.<FightPet>;
    private const _requests:Array = [];

    private function cancelLoads():void {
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
            addChild(fighter.slot);
        }
    }

    public function setAnimationMode(mode:int):void {
        _timeDriven = mode === FramesData.ANIMATION_MODE_TIME;
        for each (var fighter:FightPet in fighters) {
            if (fighter.model) fighter.model.player.timeDriven = _timeDriven;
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
        var source:PetData = left ? frame.data.left.master : frame.data.right.master;
        var target:PetData = left ? frame.data.right.master : frame.data.left.master;
        setChildIndex(defender.slot, numChildren - 2);
        setChildIndex(attacker.slot, numChildren - 1);

        prewarmMoveTarget(attacker, source);
        prewarmMoveTarget(defender, target);

        movePlayer = new MovePlayer(bgLayer, fgLayer, soundLayer, settleMoveFighter);
        movePlayer.play(frame, attacker, defender, notify, ifCurrent(function ():void {
            movePlayer = null;
            complete();
        }));
    }

    private static function needsMoveModelSwap(fighter:FightPet, petData:PetData):Boolean {
        return Boolean(
            petData &&
            petData.position > 0 &&
            petData.petSwf &&
            (!fighter.model || fighter.model.url !== petData.petSwf)
        );
    }

    private function prewarmMoveTarget(fighter:FightPet, petData:PetData):void {
        if (!needsMoveModelSwap(fighter, petData)) return;
        var cancel:Function = CacheUtils.preloadPet(petData.petSwf, null, function (error:ErrorEvent):void {
        }, CacheUtils.ACTIVE);
        if (cancel != null) _requests.push(cancel);
    }

    private function settleMoveFighter(fighter:FightPet, petData:PetData, done:Function):void {
        if (!needsMoveModelSwap(fighter, petData)) {
            if (fighter.model && petData) fighter.model.player.setPose(petData.pose);
            done();
            return;
        }
        var version:int = _version;
        var url:String = petData.petSwf;
        var cancel:Function = CacheUtils.loadPet(url, function (asset:DisplayObject, s1:Boolean):void {
            applySwap(PetModel.fromAsset(url, asset, s1));
        }, function (error:ErrorEvent):void {
            dispatchEvent(Events.resourceWarning("精灵加载失败，使用默认精灵", error));
            applySwap(PetModel.missing(url));
        });
        if (cancel != null) _requests.push(cancel);

        function applySwap(model:PetModel):void {
            if (version !== _version) {
                retire(model.clip);
                return;
            }
            clearPet(fighter);
            placePet(fighter, model);
            fighter.model.player.setPose(petData.pose);
            done();
        }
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
                clearPet(fighters[RIGHT_MAIN]);
            }));
        }
    }

    private function exchangePets(side:int, complete:Function):void {
        var main:FightPet = fighters[side === FightSide.RIGHT ? RIGHT_MAIN : LEFT_MAIN];
        var sub:FightPet = fighters[side === FightSide.RIGHT ? RIGHT_SUB : LEFT_SUB];
        Utils.promiseAll([moveTo(main, sub), moveTo(sub, main)], ifCurrent(function ():void {
            // 位置保留自己的显示层级，模型连同地址和播放器一起换位。
            main.slot.addChild(sub.model.clip);
            sub.slot.addChild(main.model.clip);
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

    public function dispose():void {
        cancelLoads();
        for each (var fighter:FightPet in fighters) clearPet(fighter);
    }

    private function clearPet(fighter:FightPet):void {
        if (fighter.model) fighter.model.player.cancel();
        fighter.model = null;
        // 换宠期间，旧模型可能还在滑出。
        while (fighter.slot.numChildren) {
            retire(fighter.slot.getChildAt(0) as MovieClip);
        }
    }

    private static function retire(clip:MovieClip):void {
        TweenLite.killTweensOf(clip);
        PetActionPlayer.stopClip(clip);
        // PPAPI 在换宠、退场时调用原生 stopAllMovieClips 会崩溃。
        DisplayUtil.stopAllMovieClip(clip);
        if (clip.parent) clip.parent.removeChild(clip);
    }

    private function syncPet(fighter:FightPet, petData:PetData, change:int, done:Function, missing:Boolean, notify:Function):void {
        if (!petData) {
            clearPet(fighter);
            done();
            return;
        }
        if (!change && fighter.model && fighter.model.url === petData.petSwf) {
            fighter.model.player.setPose(petData.pose);
            done();
            return;
        }

        var version:int = _version;
        var url:String = petData.petSwf;
        if (missing) {
            show(PetModel.missing(url));
            return;
        }
        var cancel:Function = CacheUtils.loadPet(url, function (asset:DisplayObject, s1:Boolean):void {
            show(PetModel.fromAsset(url, asset, s1));
        }, function (error:ErrorEvent):void {
            dispatchEvent(Events.resourceWarning("精灵加载失败，使用默认精灵", error));
            show(PetModel.missing(url));
        });
        if (cancel != null) _requests.push(cancel);

        function show(model:PetModel):void {
            var pet:MovieClip = model.clip;
            if (version !== _version) {
                retire(pet);
                return;
            }
            // 胶囊或变身播完前，新模型尚未挂到位置上，取消时也要停止。
            _requests.push(function ():void {
                if (!pet.parent) retire(pet);
            });
            if (change === ChangeData.REPLACE) {
                replacePet(fighter, petData, model, done, notify);
            } else if (change === ChangeData.MORPH && fighter.model && fighter.model.player.hasAction(FighterActionType.CHANGE_STATUS)) {
                setChildIndex(fighter.slot, numChildren - 1);
                fighter.model.player.play(FighterActionType.CHANGE_STATUS, ifCurrent(swap));
            } else {
                swap();
            }

            function swap():void {
                clearPet(fighter);
                placePet(fighter, model);
                fighter.model.player.setPose(petData.pose);
                done();
            }
        }
    }

    private function placePet(fighter:FightPet, model:PetModel):void {
        var pet:MovieClip = model.clip;
        fighter.slot.addChild(pet);
        pet.x = fighter.x;
        pet.y = fighter.y;
        pet.scaleX = fighter.scaleX;
        pet.scaleY = fighter.scaleY;
        model.player.timeDriven = _timeDriven;
        fighter.model = model;
    }

    private function replacePet(fighter:FightPet, petData:PetData, model:PetModel, done:Function, notify:Function):void {
        var version:int = _version;
        var left:Boolean = fighter.side === FightSide.LEFT;
        var hasPrevious:Boolean = fighter.model != null;
        var remaining:int = left ? 0 : (hasPrevious ? 2 : 1);
        if (hasPrevious) {
            var previous:PetModel = fighter.model;
            previous.player.cancel();
            fighter.model = null;
            TweenLite.to(previous.clip, 0.5, {
                x: left ? -200 : 1160, ease: Strong.easeIn,
                onComplete: function ():void {
                    retire(previous.clip);
                    if (!left) finishRight();
                }
            });
        }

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

        function onEnter():void {
            if (version !== _version) return;
            if (left) soundLayer.playPetSound(petData.petSound);
            placePet(fighter, model);
            // 模型上场时刷新面板，动画播完后才允许下一次操作。
            if (notify != null) notify(Events.framePetEnter());
            if (!left && model.player.hasAction(FighterActionType.PRESENT)) {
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
