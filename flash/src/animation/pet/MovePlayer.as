package animation.pet {
import animation.event.Events;
import animation.ext.ImgPet;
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
import flash.events.Event;
import flash.utils.clearTimeout;
import flash.utils.setTimeout;
import ui.PetFallback;
import utils.Utils;

// 一次技能释放。攻击动作和受击序列各完成一次，才交还播放权。
public class MovePlayer {
    private static const COMBO_INTERVAL_MS:int = 100;

    private var bgLayer:BackLayer;
    private var fgLayer:FrontLayer;
    private var soundLayer:SoundLayer;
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

    public function MovePlayer(bg:BackLayer, fg:FrontLayer, sound:SoundLayer) {
        bgLayer = bg;
        fgLayer = fg;
        soundLayer = sound;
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
        var model:PetModel = attacker.model;
        var useEvent:Boolean = move.hits[0].frame === 0 && !(model.clip is PetFallback);
        if (useEvent) model.clip.addEventListener("hit", onNativeHit);
        if (model.clip is ImgPet) {
            ImgPet(model.clip).prepareAttack(move.hits, !move.effectUrl, move.miss > 0);
        }
        model.player.play(label, finishAttack, useEvent ? null : onAttackFrame, useEvent);
    }

    private function onNativeHit(event:Event):void {
        if (cancelled) return;
        attacker.model.clip.removeEventListener("hit", onNativeHit);
        attacker.model.player.stopStepping();
        playPoint(move.hits[nextHit++].damages);
    }

    private function onAttackFrame(current:int, total:int):void {
        var points:Array = move.hits;
        var fallback:PetFallback = attacker.model.clip as PetFallback;
        var image:ImgPet = attacker.model.clip as ImgPet;
        while (!cancelled && nextHit < points.length) {
            var frame:int = points[nextHit].frame;
            if (image) {
                frame = image.mappedHitFrame(points, nextHit);
            } else if (fallback) {
                frame = points.length == 1 ? fallback.hitFrame(total)
                    : Math.ceil((nextHit + 1) * total / (points.length + 1));
            }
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
        if (nextHit == 0) onNativeHit(null);
        if (cancelled) return;
        attacker.model.player.setPose(source.pose);
        partDone();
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
        if (attacker.model.clip is ImgPet) ImgPet(attacker.model.clip).pulseImpact();
        if (notify != null) notify(Events.frameMoveHit());
        if (cancelled) return;
        if (first) playHitStart();
        if (!remaining && move.miss <= 0) fgLayer.playSkillEffect(move.effectUrl, attacker.side);

        if (label === FighterActionType.ATK_BUF && move.miss <= 0) {
            first = false;
            defender.model.player.setPose(target.pose);
            if (!remaining) partDone();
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
        defender.model.player.setPose(target.pose);
        if (!remaining) partDone();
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
        if (attacker) {
            attacker.model.clip.removeEventListener("hit", onNativeHit);
            attacker.model.player.cancel();
        }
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
