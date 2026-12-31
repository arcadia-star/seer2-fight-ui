package animation.pet {
import animation.ext.ImgPet;
import animation.ext.S1Pet;

import data.pet.MoveData;

import enums.FighterActionType;

import flash.display.MovieClip;
import flash.events.Event;
import flash.utils.getTimer;

import ui.PetFallback;

import utils.Utils;

// 一个模型只驱动一个动作。外层选择标签，内层片段提供实际播放进度。
public class PetActionPlayer {
    public static const FRAME_MS:int = 40;

    private var pet:MovieClip;
    private var action:MovieClip;
    private var complete:Function;
    private var update:Function;
    private var nativeHit:Function;
    private var resumeHurt:Boolean;
    private var holdLast:Boolean;
    private var loopIdle:Boolean;
    private var stepping:Boolean;

    private var _timeDriven:Boolean;
    private var activeTime:Boolean;
    private var startTime:int;
    private var startFrame:int;
    private var lastFrame:int;

    public function PetActionPlayer(pet:MovieClip, timeDriven:Boolean = false) {
        this.pet = pet;
        _timeDriven = timeDriven;
        if (pet is ImgPet) ImgPet(pet).timeDriven = timeDriven;
    }

    public function get timeDriven():Boolean {
        return _timeDriven;
    }

    public function set timeDriven(value:Boolean):void {
        if (_timeDriven === value) return;
        _timeDriven = value;
        if (pet is ImgPet) {
            ImgPet(pet).timeDriven = value;
            return;
        }
        if (!loopIdle) return;
        // 待机循环即时切换驱动方式；进行中的一次性动作保留开始时的模式。
        if (value) {
            if (action) return;
            var clip:MovieClip = currentAction();
            if (clip) {
                activeTime = true;
                beginTimeLoop(clip);
            } else if (pet.currentFrameLabel === FighterActionType.IDLE) {
                activeTime = true;
                pet.addEventListener(Event.EXIT_FRAME, onReady);
            }
        } else if (activeTime) {
            activeTime = false;
            pet.removeEventListener(Event.EXIT_FRAME, onReady);
            if (action) {
                action.removeEventListener(Event.ENTER_FRAME, onFrame);
                action.play();
                action = null;
            }
        }
    }

    public function setPose(label:String):void {
        if (!label) return;
        label = resolveLabel(label);
        if (pet is ImgPet) {
            detachHit();
            ImgPet(pet).setPose(label);
            return;
        }
        var hold:Boolean = FighterActionType.stopAtLastFrame().indexOf(label) >= 0;
        var idle:Boolean = label === FighterActionType.IDLE && !(pet is S1Pet);
        if (hold && pet.currentFrameLabel === label) return;
        if (idle && loopIdle && pet.currentFrameLabel === label) return;
        cancel();
        holdLast = hold;
        loopIdle = idle;
        activeTime = _timeDriven && (hold || idle);
        pet.gotoAndStop(label);
        if (hold || activeTime) pet.addEventListener(Event.EXIT_FRAME, onReady);
    }

    public function play(label:String, done:Function, onProgress:Function = null,
                         watchHit:Boolean = false):void {
        begin(resolveLabel(label), done, onProgress, false, watchHit);
    }

    public function restart(label:String, done:Function):void {
        begin(resolveLabel(label), done, null, true, false);
    }

    public function hasAction(label:String):Boolean {
        return Utils.hasLabel(pet, label);
    }

    internal function playAttack(label:String, move:MoveData, hit:Function, progress:Function, done:Function):void {
        var watch:Boolean = move.hits[0].frame == 0 && !(pet is PetFallback);
        if (pet is ImgPet) ImgPet(pet).prepareAttack(move.hits, !move.effectUrl, move.miss > 0);
        begin(resolveLabel(label), done, watch ? null : progress, false, watch, watch ? hit : null);
    }

    internal function hitFrame(points:Array, index:int, total:int):int {
        if (pet is ImgPet) return ImgPet(pet).mappedHitFrame(points, index);
        if (pet is PetFallback) {
            return points.length == 1 ? PetFallback(pet).hitFrame(total)
                : Math.ceil((index + 1) * total / (points.length + 1));
        }
        return points[index].frame;
    }

    internal function pulseImpact():void {
        if (pet is ImgPet) ImgPet(pet).pulseImpact();
    }

    private function onHit(event:Event):void {
        var hit:Function = nativeHit;
        detachHit();
        stopStepping();
        hit();
    }

    private function detachHit():void {
        pet.removeEventListener("hit", onHit);
        nativeHit = null;
    }

    public function stopStepping():void {
        stepping = false;
    }

    private function begin(label:String, done:Function, onProgress:Function,
                           hurt:Boolean, watchHit:Boolean, hit:Function = null):void {
        // 图片动作在 playAction 内消费预设后再取消上个动作。
        if (pet is ImgPet) detachHit();
        else cancel();
        if (hit != null) {
            nativeHit = hit;
            pet.addEventListener("hit", onHit);
        }
        if (pet is ImgPet) {
            ImgPet(pet).playAction(label, done, onProgress);
            return;
        }
        complete = done;
        update = onProgress;
        resumeHurt = hurt;
        activeTime = _timeDriven && !(pet is S1Pet && label === FighterActionType.IDLE);
        stepping = activeTime && watchHit;
        if (hurt && pet.currentFrameLabel === label) {
            var clip:MovieClip = currentAction();
            if (clip) clip.gotoAndStop(1);
        } else {
            pet.gotoAndStop(label);
        }
        pet.addEventListener(Event.EXIT_FRAME, onReady);
    }

    // 等子元件构造及第一帧脚本执行完，再启动带 stop() 的受击片段或时间驱动。
    private function onReady(event:Event):void {
        var clip:MovieClip = currentAction();
        if (!clip) return;
        pet.removeEventListener(Event.EXIT_FRAME, onReady);

        if (activeTime) {
            if (loopIdle) {
                beginTimeLoop(clip);
                return;
            }
            if (pet is S1Pet) {
                S1Pet(pet).cancelAction();
                clip.gotoAndStop(1);
            } else {
                clip.stop();
            }
            action = clip;
            startFrame = clip.currentFrame;
            lastFrame = startFrame;
            startTime = getTimer();
            clip.addEventListener(Event.ENTER_FRAME, onFrame);
            if (stepping && pet is S1Pet) {
                S1Pet(pet).pollHit(clip);
                if (action !== clip) return;
            }
            if (update != null) update(clip.currentFrame, clip.totalFrames);
            if (action !== clip) return;
            if (holdLast && clip.currentFrame >= clip.totalFrames) {
                clip.stop();
                cancel();
            }
            return;
        }

        action = clip;
        if (resumeHurt) clip.play();
        clip.addEventListener(Event.ENTER_FRAME, onFrame);
        onFrame(null);
    }

    private function beginTimeLoop(clip:MovieClip):void {
        clip.stop();
        if (clip.totalFrames <= 1) return;
        action = clip;
        startFrame = clip.currentFrame;
        lastFrame = startFrame;
        startTime = getTimer();
        clip.addEventListener(Event.ENTER_FRAME, onFrame);
    }

    private function onFrame(event:Event):void {
        var clip:MovieClip = action;
        if (!clip) return;
        if (activeTime) {
            onTimeFrame(clip);
            return;
        }

        if (update != null) update(clip.currentFrame, clip.totalFrames);
        if (action !== clip || clip.currentFrame < clip.totalFrames) return;

        clip.stop();
        var done:Function = complete;
        cancel();
        if (done != null) done();
    }

    private function onTimeFrame(clip:MovieClip):void {
        var now:int = getTimer();
        var elapsed:int = now - startTime;
        if (elapsed < 0) {
            startTime = now;
            elapsed = 0;
        }
        var total:int = clip.totalFrames;
        var steps:int = int(elapsed / FRAME_MS);

        if (loopIdle) {
            var loopTarget:int = ((startFrame - 1 + steps) % total) + 1;
            if (loopTarget !== lastFrame) {
                lastFrame = loopTarget;
                clip.gotoAndStop(loopTarget);
                if (action !== clip) return;
            }
            clip.stop();
            return;
        }

        var target:int = startFrame + steps;
        if (target > total) target = total;
        if (target > lastFrame) {
            if (!advanceTo(clip, target)) return;
            if (update != null) update(clip.currentFrame, clip.totalFrames);
            if (action !== clip) return;
        } else {
            clip.stop();
        }

        var finished:Boolean = holdLast
            ? lastFrame >= total
            : elapsed >= (total - startFrame + 1) * FRAME_MS;
        if (!finished) return;

        clip.stop();
        var done:Function = complete;
        cancel();
        if (done != null) done();
    }

    // 监听原生 hit 时逐帧追赶避免跳过命中脚本；命中后或显式打击帧直接跳转。
    private function advanceTo(clip:MovieClip, target:int):Boolean {
        if (stepping) {
            while (lastFrame < target) {
                ++lastFrame;
                clip.gotoAndStop(lastFrame);
                if (action !== clip) return false;
                clip.stop();
                if (pet is S1Pet && S1Pet(pet).pollHit(clip)) {
                    if (action !== clip) return false;
                }
                if (!stepping) break;
            }
        }
        if (lastFrame < target) {
            lastFrame = target;
            clip.gotoAndStop(target);
            if (action !== clip) return false;
            clip.stop();
        }
        return true;
    }

    public static function stopClip(clip:MovieClip):void {
        if (clip is S1Pet) S1Pet(clip).cancelAction();
        else if (clip is ImgPet) ImgPet(clip).cancelAction();
    }

    public function cancel():void {
        detachHit();
        stopClip(pet);
        pet.removeEventListener(Event.EXIT_FRAME, onReady);
        if (action) {
            action.removeEventListener(Event.ENTER_FRAME, onFrame);
            if (activeTime) action.stop();
        }
        action = null;
        complete = null;
        update = null;
        resumeHurt = false;
        holdLast = false;
        loopIdle = false;
        stepping = false;
        activeTime = false;
    }

    private function currentAction():MovieClip {
        // 包装模型只在播放动作时使用内部时间轴，显示树仍按真实层级遍历。
        var timeline:MovieClip = pet;
        if (pet is PetFallback) timeline = PetFallback(pet).timeline;
        else if (pet is S1Pet) timeline = S1Pet(pet).timeline;
        return timeline.numChildren ? timeline.getChildAt(0) as MovieClip : null;
    }

    private function resolveLabel(label:String):String {
        if (hasAction(label)) return label;
        if (FighterActionType.atk().indexOf(label) >= 0) return FighterActionType.ATK_PHY;
        if (FighterActionType.hurt().indexOf(label) >= 0) return FighterActionType.UNDER_ATK;
        return FighterActionType.IDLE;
    }
}
}
