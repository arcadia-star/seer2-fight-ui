package ui {
import battle.skin.*;
import flash.display.MovieClip;

public class PetFallback extends MovieClip {
    public static const Pet0:Class = battle.skin.UI_Pet0;

    protected var _origin:MovieClip;

    public function PetFallback(origin:MovieClip = null) {
        _origin = origin ? origin : new Pet0();
        addChild(_origin);
    }

    // 默认素材的外层动作帧对应内层打击帧，由 MovePlayer 在攻击期间读取。
    public function hitFrame(totalFrames:int):int {
        switch (_origin.currentFrame) {
            case 6: return 39;
            case 14: return 22;
            case 22: return 58;
            case 63: return 123;
        }
        return totalFrames;
    }

    override public function get currentFrameLabel():String {
        return _origin.currentFrameLabel;
    }

    override public function get currentLabels():Array {
        return _origin.currentLabels;
    }

    public function get timeline():MovieClip {
        return _origin;
    }

    override public function gotoAndStop(frame:Object, scene:String = null):void {
        _origin.gotoAndStop(frame, scene);
    }
}
}
