package animation.status {
import animation.common.IconDisplay;
import animation.common.TipsDisplay;

import flash.display.MovieClip;
import flash.display.Sprite;
import flash.text.TextField;

public class NormalBuffIcon extends MovieClip {
    public var icon:MovieClip;
    public var count:TextField;
    private var _icon:IconDisplay = new IconDisplay();
    private var _tips:TipsDisplay;

    public function get view():Sprite {
        return _tips;
    }

    public function NormalBuffIcon() {
        icon.addChild(_icon);
        _icon.setSize(32);
        count.mouseEnabled = false;
        _tips = new TipsDisplay(this);
    }

    public function initData(url:String, tips:String, amount:int, showFrom:int = 2):void {
        _icon.initData(url);
        _tips.initData(tips || "无");
        count.text = amount > 9999 ? "1w+" : String(amount);
        count.visible = amount >= showFrom;
    }
}
}
