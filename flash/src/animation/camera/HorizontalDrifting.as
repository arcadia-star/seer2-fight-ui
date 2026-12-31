package animation.camera {
import com.greensock.TweenLite;
import com.greensock.easing.Expo;

import data.Constant;

import enums.FightSide;

import flash.display.DisplayObject;

public final class HorizontalDrifting {
    private static const MOVE_DISTANCE:int = 120;
    private var _target:DisplayObject;

    public function drift(side:int, target:DisplayObject):void {
        dispose();
        _target = target;
        var left:Number = target.getBounds(target.parent).left;
        var x:int = side == FightSide.LEFT
            ? Math.max(Constant.MAIN_WIDTH - target.width, left - MOVE_DISTANCE)
            : Math.min(0, left + MOVE_DISTANCE);
        TweenLite.to(target, 1.5, {x: x, ease: Expo.easeOut, onComplete: complete});
    }

    private function complete():void {
        _target = null;
    }

    public function dispose():void {
        if (_target) TweenLite.killTweensOf(_target);
        _target = null;
    }
}
}
