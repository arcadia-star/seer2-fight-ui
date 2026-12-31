package animation.status {
import animation.common.IconDisplay;
import animation.common.TipsDisplay;

import flash.display.MovieClip;

import utils.an.DisplayObjectUtil;

public class NormalWeatherDisplay extends MovieClip {
    public var back:MovieClip;
    public var icon:MovieClip;
    private var _icon:IconDisplay = new IconDisplay();
    private var _tips:TipsDisplay;

    public function NormalWeatherDisplay() {
        DisplayObjectUtil.disableSprite(back);
        _tips = new TipsDisplay(_icon);
        icon.addChild(_tips);
    }

    public function initData(url:String, tips:String):void {
        _icon.initData(url);
        _tips.initData(url ? tips : null);
        back.visible = _tips.visible = Boolean(url);
    }
}
}
