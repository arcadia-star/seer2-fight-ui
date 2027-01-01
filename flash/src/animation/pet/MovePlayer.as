package animation.pet {
import animation.event.Events;
import animation.layer.BackLayer;
import animation.layer.FrontLayer;
import animation.layer.SoundLayer;

import data.FightPet;
import data.pet.FrameData;
import data.pet.MoveData;
import data.pet.PetData;

import enums.FightSide;
import enums.FighterActionType;
import enums.SkillCategoryName;

import flash.utils.clearTimeout;
import flash.utils.setTimeout;

import utils.Utils;

// 一次技能释放。攻击动作和受击序列各完成一次，才交还播放权。
public class MovePlayer {
    private static const COMBO_INTERVAL_MS:int = 100;

    private var bgLayer:BackLayer;
    private var fgLayer:FrontLayer;
    private var soundLayer:SoundLayer;
    private var settleFighter:Function;
    private var attacker:FightPet;
    private var defender:FightPet;
    private var source:PetData;
    private var target:PetData;
    private var move:MoveData;
    private var label:String;
    private var notify:Function;
    private var complete:Function;

    private var nextHit:int;
    private var remaining:int;
    private var first:Boolean = true;
    private var pending:int = 2;
    private var cancelled:Boolean;
    private const timers:Array = [];

    public function MovePlayer(bg:BackLayer, fg:FrontLayer, sound:SoundLayer, settleFighter:Function = null) {
        bgLayer = bg;
        fgLayer = fg;
        soundLayer = sound;
        this.settleFighter = settleFighter;
    }

    public function play(frame:FrameData, attacker:FightPet, defender:FightPet,
                         notify:Function, complete:Function):void {
        this.attacker = attacker;
        this.defender = defender;
        this.notify = notify;
        this.complete = complete;
        move = frame.move;
        var fromLeft:Boolean = move.side === FightSide.LEFT;
        source = fromLeft ? frame.data.left.master : frame.data.right.master;
        target = fromLeft ? frame.data.right.master : frame.data.left.master;
        label = SkillCategoryName.atkLabel(move.category);
        for each (var point:Object in move.hits) remaining += point.damages.length;

        if (FighterActionType.superAtk().indexOf(label) >= 0) {
            fgLayer.playSuperAtkStart(attacker.side);
            bgLayer.vibrate();
            if (move.miss <= 0) soundLayer.playSkillSound(move.soundUrl);
        }
        attacker.model.player.playAttack(label, move, onNativeHit, onAttackFrame, finishAttack);
    }

    private function onNativeHit():void {
        playPoint(move.hits[nextHit++].damages);
    }

    private function onAttackFrame(current:int, total:int):void {
        var points:Array = move.hits;
        while (!cancelled && nextHit < points.length) {
            var frame:int = attacker.model.player.hitFrame(points, nextHit, total);
            if (frame > total) {
                cancel();
                throw new RangeError("打击帧 " + frame + " 超出动作总帧数 " + total);
            }
            if (frame > current) break;
            playPoint(points[nextHit++].damages);
        }
    }

    private function finishAttack():void {
        if (cancelled) return;
        // 单点模型没有派发原生命中事件时，沿用收招命中的规则。
        if (nextHit == 0) onNativeHit();
        if (cancelled) return;
        settle(attacker, source, partDone);
    }

    private function playPoint(damages:Array):void {
        var index:int = 0;
        playNext();

        function playNext():void {
            if (cancelled) return;
            var damage:int = damages[index++];
            var more:Boolean = index < damages.length;
            onHit(damage, more);
            if (!cancelled && more) timers.push(setTimeout(playNext, COMBO_INTERVAL_MS));
        }
    }

    private function onHit(damage:int, moreInPoint:Boolean):void {
        if (cancelled) return;
        remaining--;
        attacker.model.player.pulseImpact();
        if (notify != null) notify(Events.frameMoveHit());
        if (cancelled) return;
        if (first) playHitStart();
        if (!remaining && move.miss <= 0) fgLayer.playSkillEffect(move.effectUrl, attacker.side);

        if (label === FighterActionType.ATK_BUF && move.miss <= 0) {
            first = false;
            if (!remaining) settle(defender, target, partDone);
            else defender.model.player.setPose(target.pose);
            return;
        }

        showDamage(damage);
        if (first) playImpact();
        first = false;
        defender.model.player.restart(moreInPoint ? FighterActionType.UNDER_ATK : hurtLabel(),
                                      moreInPoint ? null : finishHurt);
    }

    private function finishHurt():void {
        if (cancelled) return;
        if (!remaining) settle(defender, target, partDone);
        else defender.model.player.setPose(target.pose);
    }

    private function settle(fighter:FightPet, petData:PetData, done:Function):void {
        if (settleFighter != null) {
            settleFighter(fighter, petData, function ():void {
                if (!cancelled) done();
            });
        } else {
            fighter.model.player.setPose(petData.pose);
            done();
        }
    }

    private function partDone():void {
        if (cancelled) return;
        if (--pending === 0) Utils.async(function ():void {
            if (!cancelled && complete != null) complete();
        });
    }

    public function cancel():void {
        if (cancelled) return;
        cancelled = true;
        for each (var timer:uint in timers) clearTimeout(timer);
        timers.length = 0;
        if (attacker) attacker.model.player.cancel();
        if (defender) defender.model.player.cancel();
    }

    private function playHitStart():void {
        if (move.hitTipIds) fgLayer.playHitTips(move.hitTipIds, defender.side);
        if (move.miss <= 0 && FighterActionType.superAtk().indexOf(label) < 0) {
            soundLayer.playSkillSound(move.soundUrl);
        }
    }

    private function showDamage(damage:int):void {
        if (move.miss > 0) {
            fgLayer.playMiss(defender.side);
        } else if (damage > 0) {
            fgLayer.playHpReduceSplash(defender.side, damage, move.critical, move.rate);
        } else {
            fgLayer.playAbsorb(defender.side);
        }
    }

    private function playImpact():void {
        if (move.miss > 0) return;
        if (move.critical > 0) {
            fgLayer.playCriticalHit();
            if (label === FighterActionType.ATK_PHY) bgLayer.drift(move.side);
        }
        if (move.totalDamage() / source.maxHp > 0.33) bgLayer.vibrate();
    }

    private function hurtLabel():String {
        if (move.miss > 0) return FighterActionType.MISS;
        if (move.critical > 0) return FighterActionType.UNDER_ULTRA;
        return FighterActionType.UNDER_ATK;
    }
}
}
