package animation.fight {
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;
import flash.utils.clearTimeout;
import flash.utils.getTimer;
import flash.utils.setTimeout;

import ui.splash.UI_FightCountDown;

import utils.an.DisplayObjectUtil;

public class FightCountDownAnimation extends Sprite {
    private var _view:UI_FightCountDown = new UI_FightCountDown();
    private var _timeout:uint;

    public function FightCountDownAnimation() {
        DisplayObjectUtil.disableSprite(this);
        addChild(_view);
        addEventListener(Event.REMOVED_FROM_STAGE, function (event:Event):void {
            stop();
        });
    }

    public function play(seconds:int, done:Function):void {
        show(seconds);
        var deadline:Number = getTimer() + seconds * 1000.0;
        if (seconds == 0) {
            done();
        } else {
            _timeout = setTimeout(tick, 1000);
        }

        function tick():void {
            var remaining:Number = deadline - getTimer();
            if (remaining <= 0) {
                done();
                return;
            }
            var value:int = Math.ceil(remaining / 1000);
            render(value);
            _timeout = setTimeout(tick, remaining - (value - 1) * 1000);
        }
    }

    public function show(seconds:int):void {
        if (seconds < 0 || seconds > 99) throw new ArgumentError("Countdown accepts 0 to 99 seconds");
        stop();
        render(seconds);
    }

    public function stop():void {
        clearTimeout(_timeout);
    }

    private function render(seconds:int):void {
        var counter:MovieClip = _view.counter;
        var twoDigits:Boolean = seconds >= 10;
        counter.gotoAndStop(twoDigits ? "double" : "single");
        counter.units.gotoAndStop(seconds % 10 + 1);
        if (twoDigits) counter.tens.gotoAndStop(int(seconds / 10) + 1);
    }
}
}
