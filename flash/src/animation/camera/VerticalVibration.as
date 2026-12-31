package animation.camera {
import flash.display.DisplayObject;
import flash.events.Event;

public final class VerticalVibration {
    private static const OFFSETS:Vector.<int> = new <int>[-5, 5, -4, 4, -3, 3, -2, 2, -1, 1];
    private var _target:DisplayObject;
    private var _startX:Number;
    private var _startY:Number;
    private var _index:int;

    public function vibrate(target:DisplayObject):void {
        if (_target === target) return;
        dispose();
        _target = target;
        _startX = target.x;
        _startY = target.y;
        target.addEventListener(Event.ENTER_FRAME, onFrame);
        target.addEventListener(Event.REMOVED_FROM_STAGE, dispose);
    }

    private function onFrame(event:Event):void {
        if (_index == OFFSETS.length) {
            dispose();
            return;
        }
        var offset:int = OFFSETS[_index++];
        _target.x = _startX + offset;
        _target.y = _startY + offset;
    }

    public function dispose(event:Event = null):void {
        if (!_target) return;
        _target.removeEventListener(Event.ENTER_FRAME, onFrame);
        _target.removeEventListener(Event.REMOVED_FROM_STAGE, dispose);
        _target.x = _startX;
        _target.y = _startY;
        _target = null;
        _index = 0;
    }
}
}
