package animation.ext {
import enums.FighterActionType;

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

    public function get timeline():MovieClip {
        return _origin;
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
            // 先 gotoAndStop(1) 执行完首帧脚本，再 play() 避免首帧自带 stop() 导致卡死。
            child.gotoAndStop(1);
            if (_action === child) {
                child.play();
                child.addEventListener(Event.ENTER_FRAME, onFrame);
            }
        }
    }

    private function onFrame(event:Event):void {
        var child:MovieClip = _action;
        if (!child) return;
        pollHit(child);
        if (child === _action && child.currentFrame == child.totalFrames) {
            cancelAction();
            child.stop();
        }
    }

    public function pollHit(child:MovieClip):Boolean {
        if (!child || !("hit" in child) || !child["hit"]) return false;
        child["hit"] = false;
        dispatchEvent(new Event("hit"));
        return true;
    }

    public function cancelAction():void {
        _origin.removeEventListener(Event.ENTER_FRAME, onReady);
        if (_action) _action.removeEventListener(Event.ENTER_FRAME, onFrame);
        _action = null;
    }
}
}
