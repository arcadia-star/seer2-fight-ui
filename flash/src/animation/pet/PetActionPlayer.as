package animation.pet {
import animation.ext.S1Pet;
import animation.ext.ImgPet;
import enums.FighterActionType;
import ui.PetFallback;
import flash.display.MovieClip;
import flash.events.Event;
import utils.Utils;

// 一个模型只驱动一个动作。外层选择标签，内层片段提供实际播放进度。
public class PetActionPlayer {
    private var pet:MovieClip;
    private var action:MovieClip;
    private var complete:Function;
    private var update:Function;
    private var resumeHurt:Boolean;

    public function PetActionPlayer(pet:MovieClip) {
        this.pet = pet;
    }

    public function setPose(label:String):void {
        if (!label) return;
        label = resolveLabel(label);
        if (pet is ImgPet) {
            ImgPet(pet).setImagePose(label);
            return;
        }
        var hold:Boolean = FighterActionType.stopAtLastFrame().indexOf(label) >= 0;
        if (hold && pet.currentFrameLabel === label) return;
        cancel();
        pet.gotoAndStop(label);
        if (hold) pet.addEventListener(Event.EXIT_FRAME, onReady);
    }

    public function play(label:String, done:Function, onProgress:Function = null):void {
        begin(resolveLabel(label), done, onProgress, false);
    }

    public function restart(label:String, done:Function):void {
        begin(resolveLabel(label), done, null, true);
    }

    private function begin(label:String, done:Function, onProgress:Function, hurt:Boolean):void {
        if (pet is ImgPet) {
            ImgPet(pet).playImageAction(label, done, onProgress, true);
            return;
        }
        cancel();
        complete = done;
        update = onProgress;
        resumeHurt = hurt;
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
        if (resumeHurt) action.play();
        action.addEventListener(Event.ENTER_FRAME, onFrame);
        onFrame(null);
    }

    private function onFrame(event:Event):void {
        if (update != null) update(action);
        if (action.currentFrame < action.totalFrames) return;

        action.stop();
        var done:Function = complete;
        cancel();
        if (done != null) done();
    }

    public function cancel():void {
        if (pet is ImgPet) {
            ImgPet(pet).cancelImageAction();
            return;
        }
        pet.removeEventListener(Event.EXIT_FRAME, onReady);
        if (action) action.removeEventListener(Event.ENTER_FRAME, onFrame);
        action = null;
        complete = null;
        update = null;
        resumeHurt = false;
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
