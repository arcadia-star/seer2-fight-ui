package animation.pet {
import animation.ext.S1Pet;
import enums.FighterActionType;
import ui.PetFallback;
import flash.display.MovieClip;
import flash.events.Event;
import flash.utils.getTimer;
import utils.Utils;

// 一个模型只驱动一个动作。外层选择标签，内层片段提供实际播放进度。
public class PetActionPlayer {
    private var pet:MovieClip;
    private var action:MovieClip;
    private var complete:Function;
    private var update:Function;
    private var resumeHurt:Boolean;
    private var timeDriven:Boolean;
    private var startTime:int;
    private var startFrame:int;

    public function PetActionPlayer(pet:MovieClip) {
        this.pet = pet;
    }

    public function setPose(label:String):void {
        if (!label) return;
        label = resolveLabel(label);
        var hold:Boolean = FighterActionType.stopAtLastFrame().indexOf(label) >= 0;
        if (hold && pet.currentFrameLabel === label) return;
        cancel();
        pet.gotoAndStop(label);
        if (hold) pet.addEventListener(Event.EXIT_FRAME, onReady);
    }

    public function play(label:String, done:Function, onProgress:Function = null,
                         useTime:Boolean = false):void {
        begin(resolveLabel(label), done, onProgress, false, useTime);
    }

    public function restart(label:String, done:Function, useTime:Boolean = false):void {
        begin(resolveLabel(label), done, null, true, useTime);
    }

    private function begin(label:String, done:Function, onProgress:Function, hurt:Boolean, useTime:Boolean):void {
        cancel();
        complete = done;
        update = onProgress;
        resumeHurt = hurt;
        // 赛1包装器依赖自己的 ENTER_FRAME、hit 和最后一帧复位，保留原生播放。
        timeDriven = useTime && !(pet is S1Pet) && label !== FighterActionType.IDLE;
        if (hurt && pet.currentFrameLabel === label) {
            var clip:MovieClip = currentAction();
            if (clip) clip.gotoAndStop(1);
        } else {
            pet.gotoAndStop(label);
        }
        pet.addEventListener(Event.EXIT_FRAME, onReady);
    }

    // 等子元件构造及第一帧脚本执行完，再启动带 stop() 的受击片段。
    private function onReady(event:Event):void {
        action = currentAction();
        if (!action) return;
        pet.removeEventListener(Event.EXIT_FRAME, onReady);
        if (timeDriven) {
            // 以原版25fps时间基准推进当前动作。先停住原生时间轴，避免两种驱动叠加。
            action.stop();
            startFrame = action.currentFrame;
            startTime = getTimer();
        } else if (resumeHurt) {
            action.play();
        }
        action.addEventListener(Event.ENTER_FRAME, onFrame);
        onFrame(null);
    }

    private function onFrame(event:Event):void {
        var clip:MovieClip = action;
        if (!clip) return;
        if (timeDriven) {
            var target:int = PetActionClock.frameAt(startFrame, clip.totalFrames,
                                                   getTimer() - startTime);
            if (target > clip.currentFrame) clip.gotoAndStop(target);
            // 帧脚本可能主动 play()；保持单一驱动。
            if (action !== clip) return;
            clip.stop();
        }
        if (update != null) update(clip);
        // progress / 帧脚本有可能取消或替换当前动作。
        if (action !== clip || clip.currentFrame < clip.totalFrames) return;

        clip.stop();
        var done:Function = complete;
        cancel();
        if (done != null) done();
    }

    public function cancel():void {
        pet.removeEventListener(Event.EXIT_FRAME, onReady);
        if (action) {
            action.removeEventListener(Event.ENTER_FRAME, onFrame);
            if (timeDriven) action.stop();
        }
        action = null;
        complete = null;
        update = null;
        resumeHurt = false;
        timeDriven = false;
    }

    private function currentAction():MovieClip {
        // 包装模型只在播放动作时使用内部时间轴，显示树仍按真实层级遍历。
        var timeline:MovieClip = pet;
        if (pet is PetFallback) timeline = PetFallback(pet).timeline;
        else if (pet is S1Pet) timeline = S1Pet(pet).timeline;
        return timeline.numChildren ? timeline.getChildAt(0) as MovieClip : null;
    }

    private function resolveLabel(label:String):String {
        if (Utils.hasLabel(pet, label)) return label;
        if (FighterActionType.atk().indexOf(label) >= 0) return FighterActionType.ATK_PHY;
        if (FighterActionType.hurt().indexOf(label) >= 0) return FighterActionType.UNDER_ATK;
        return FighterActionType.IDLE;
    }
}
}
