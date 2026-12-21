package animation.ext {
import enums.FighterActionType;

import flash.display.DisplayObject;
import flash.display.MovieClip;
import flash.events.Event;

public class S1Pet extends MovieClip {
    private var _origin:MovieClip;
    private var _action:MovieClip;
    private var _idle:Boolean;

    public function S1Pet(origin:MovieClip) {
        this._origin = origin;
        _origin.x = 180;
        _origin.y = 250;
        addChild(_origin);

        gotoAndStop(FighterActionType.IDLE);
    }

    override public function get currentLabels():Array {
        return [
            {'name': FighterActionType.ATK_PHY},
            {'name': FighterActionType.ATK_SPE},
            {'name': FighterActionType.ATK_BUF},
            {'name': FighterActionType.UNDER_ATK},
            {'name': FighterActionType.IDLE}
        ]
    }

    override public function getChildAt(index:int):DisplayObject {
        return _origin.getChildAt(index);
    }

    override public function gotoAndStop(frame:Object, scene:String = null):void {
        cancelAction();
        _idle = frame === FighterActionType.IDLE;
        var label:String;
        if (frame === FighterActionType.ATK_PHY) {
            label = "attack";
        } else if (frame === FighterActionType.ATK_SPE) {
            label = "sa";
        } else if (frame === FighterActionType.ATK_BUF) {
            label = "cp";
        } else if (frame === FighterActionType.UNDER_ATK) {
            label = "hited";
        } else {
            label = "attack";
        }
        _origin.gotoAndStop(label);

        _origin.addEventListener(Event.ENTER_FRAME, onReady);
    }

    private function onReady(event:Event):void {
        var child:MovieClip = _origin.getChildAt(0) as MovieClip;
        if (!child) return;
        _origin.removeEventListener(Event.ENTER_FRAME, onReady);
        if (_idle) {
            child.gotoAndStop(1);
        } else {
            _action = child;
            child.gotoAndPlay(1);
            child.addEventListener(Event.ENTER_FRAME, onFrame);
        }
    }

    private function onFrame(event:Event):void {
        var child:MovieClip = _action;
        if (child.hit) {
            child.hit = false;
            dispatchEvent(new Event("hit"));
        }
        if (child === _action && child.currentFrame == child.totalFrames) {
            cancelAction();
            child.gotoAndStop(1);
        }
    }

    public function cancelAction():void {
        _origin.removeEventListener(Event.ENTER_FRAME, onReady);
        if (_action) _action.removeEventListener(Event.ENTER_FRAME, onFrame);
        _action = null;
    }
}
}
