package animation.hub {

import animation.common.IconDisplay;

import data.pet.ItemData;

import flash.display.MovieClip;
import flash.display.SimpleButton;
import flash.display.Sprite;

import ui.UINumberGenerator;

import utils.an.DisplayObjectUtil;

public class ItemDisplay extends MovieClip {
    public var button:SimpleButton;
    public var icon:MovieClip;
    public var count:MovieClip;

    private var _info:ItemData;

    private var _iconDisplay:IconDisplay;

    private var _numSprite:Sprite;
    private var _shownCount:int;

    public function ItemDisplay() {
        this.mouseChildren = false;
        this.buttonMode = true;
        this._iconDisplay = new IconDisplay();
        icon.addChild(this._iconDisplay);
        _iconDisplay.setSize(60);
        DisplayObjectUtil.disableSprite(this._iconDisplay);
        DisplayObjectUtil.disableSprite(this);
    }

    public function initData(item:ItemData):void {
        _info = item;
        mouseEnabled = item != null;
        _iconDisplay.initData(item ? item.icon : null);

        var amount:int = item ? item.count : 0;
        if (amount == _shownCount) return;
        _shownCount = amount;
        DisplayObjectUtil.removeFromParent(_numSprite);
        _numSprite = null;
        if (amount > 1) {
            _numSprite = UINumberGenerator.generateItemNumber(amount);
            _numSprite.x = -_numSprite.width;
            count.addChild(_numSprite);
        }
    }

    public function item():ItemData {
        return this._info;
    }
}
}
