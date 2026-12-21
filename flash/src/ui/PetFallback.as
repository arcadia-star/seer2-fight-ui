package ui {
import flash.display.DisplayObject;
import flash.display.MovieClip;

public class PetFallback extends MovieClip {
    [Embed(source="/_assets/assets.swf", symbol="UI_Pet0")]
    public static var Pet0:Class;

    protected var _origin:MovieClip;

    public function PetFallback(origin:MovieClip = null) {
        _origin = origin ? origin : new Pet0();
        addChild(_origin);
    }

    // 默认素材的外层动作帧对应内层打击帧，由 MovePlayer 在攻击期间读取。
    public function hitFrame(action:MovieClip):int {
        switch (_origin.currentFrame) {
            case 6: return 39;
            case 14: return 22;
            case 22: return 58;
            case 63: return 123;
        }
        return action.totalFrames;
    }

    override public function get currentFrameLabel():String {
        return _origin.currentFrameLabel;
    }

    override public function get currentLabels():Array {
        return _origin.currentLabels;
    }

    override public function getChildAt(index:int):DisplayObject {
        return _origin.getChildAt(index);
    }

    override public function gotoAndStop(frame:Object, scene:String = null):void {
        _origin.gotoAndStop(frame, scene);
    }
}
}
