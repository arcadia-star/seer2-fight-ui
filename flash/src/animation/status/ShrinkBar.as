package animation.status {

import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;

internal class ShrinkBar extends Sprite {

    protected var _bar:MovieClip;

    protected var _targetFrameNum:int;

    protected var _playDirection:int;

    public function ShrinkBar(param1:MovieClip, isOnStage:Boolean = false) {
        super();
        this.mouseEnabled = false;
        this.mouseChildren = false;
        this._bar = param1;
        this._bar.stop();
        if (!isOnStage)//如果BarBack里包含了血条,那么就不需要addChild,重置后的barBack都包含血条
        {
            addChild(this._bar);
        }
        this.initAtPercent(0);
    }

    private function frameForPercent(param1:Number):int {
        var total:int = Math.max(1, this._bar.totalFrames);
        var clamped:Number = isNaN(param1) ? 0 : Math.max(0, Math.min(1, param1));
        var frame:int = int(total - clamped * (total - 1));
        return Math.max(1, Math.min(total, frame));
    }

    public function initAtPercent(param1:Number):void {
        this.stopPlayBar();
        this._targetFrameNum = this.frameForPercent(param1);
        this._bar.gotoAndStop(this._targetFrameNum);
    }

    public function playToPercent(param1:Number):void {
        this.playTo(this.frameForPercent(param1));
    }

    protected function playTo(param1:int):void {
        var total:int = Math.max(1, this._bar.totalFrames);
        this._targetFrameNum = Math.max(1, Math.min(total, param1));
        if (this._targetFrameNum != this._bar.currentFrame) {
            if (this._targetFrameNum > this._bar.currentFrame) {
                this._playDirection = 1;
            } else {
                this._playDirection = -1;
            }
            this.playBar();
        } else {
            this.stopPlayBar();
        }
    }

    protected function playBar():void {
        addEventListener(Event.ENTER_FRAME, this.onPlay);
    }

    public function whenSettled(done:Function):void {
        if (!hasEventListener(Event.ENTER_FRAME)) {
            done();
        } else {
            addEventListener(Event.COMPLETE, complete);

            function complete(event:Event):void {
                removeEventListener(Event.COMPLETE, complete);
                done();
            }
        }
    }

    protected function stopPlayBar():void {
        removeEventListener(Event.ENTER_FRAME, this.onPlay);
        dispatchEvent(new Event(Event.COMPLETE));
    }

    private function onPlay(param1:Event):void {
        var _loc2_:int = 0;
        var _loc3_:int = 0;
        if (this._bar != null) {
            _loc2_ = this._bar.currentFrame;
            _loc3_ = _loc2_ + this._playDirection;
            if ((this._playDirection > 0 && _loc3_ >= this._targetFrameNum) ||
                (this._playDirection < 0 && _loc3_ <= this._targetFrameNum)) {
                this._bar.gotoAndStop(this._targetFrameNum);
                this.stopPlayBar();
            } else {
                this._bar.gotoAndStop(_loc3_);
            }
        }
    }

    override public function set width(param1:Number):void {
        this._bar.width = param1;
    }

    override public function get width():Number {
        return this._bar.width;
    }

    override public function set height(param1:Number):void {
        this._bar.height = param1;
    }

    override public function get height():Number {
        return this._bar.height;
    }
}
}
