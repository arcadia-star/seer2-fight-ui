package animation.hub {

import data.pet.SkillData;

import flash.display.MovieClip;
import flash.display.Sprite;
import flash.geom.Rectangle;
import flash.text.TextField;
import flash.text.TextFieldAutoSize;

import ui.hub.UI_FightSkillTip;

import utils.an.DisplayObjectUtil;

internal class SkillTip extends Sprite {

    private static const WIDE_TEXT_WIDTH:Number = 280;

    private static const PAD_X:Number = 18;

    private var _tip:MovieClip;

    private var _back:MovieClip;

    private var _descriptionTxt:TextField;

    private var _baseTextWidth:Number;

    private var _baseBackWidth:Number;

    public function SkillTip() {
        super();
        this.initialize();
    }

    private function initialize():void {
        DisplayObjectUtil.disableSprite(this);
        this._tip = new UI_FightSkillTip;
        this._back = this._tip["backMc"];
        this._descriptionTxt = this._tip["txtDes"];
        this._baseTextWidth = this._descriptionTxt.width;
        this._baseBackWidth = this._back.width;
        this._descriptionTxt.selectable = false;
        this._descriptionTxt.mouseEnabled = false;
        this._descriptionTxt.autoSize = TextFieldAutoSize.LEFT;
        this._descriptionTxt.wordWrap = true;
        addChild(this._tip);
    }

    public function initData(param1:SkillData):void {
        var raw:String = param1.tips || '';
        var plain:String = raw.replace(/<[^>]*>/g, '');
        var isLong:Boolean = raw.indexOf('<br') !== -1 || raw.indexOf('\n') !== -1 || plain.length > 40;
        var targetTextW:Number = isLong ? Math.max(this._baseTextWidth, WIDE_TEXT_WIDTH) : this._baseTextWidth;
        this._descriptionTxt.width = targetTextW;
        this._descriptionTxt.htmlText = raw;

        var safeTextW:Number = Math.max(
            this._descriptionTxt.numLines > 1 ? targetTextW : 0,
            Math.ceil(this._descriptionTxt.textWidth * 1.25) + 16
        );
        this._back.width = Math.max(this._baseBackWidth, safeTextW + PAD_X * 2);
        this._back.height = Math.max(110.55, Math.max(this._descriptionTxt.height, this._descriptionTxt.textHeight + 10) + 28);

        var backBounds:Rectangle = this._back.getBounds(this._tip);
        this._descriptionTxt.x = backBounds.left + PAD_X;
        this._descriptionTxt.y = backBounds.top + 10;
    }
}
}
