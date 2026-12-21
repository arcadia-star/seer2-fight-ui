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

    private static const WIDE_TEXT_WIDTH:Number = 260;

    private static const PAD_X:Number = 12;

    private static const PAD_TOP:Number = 10;

    private static const PAD_BOTTOM:Number = 32;

    private var _tip:MovieClip;

    private var _back:MovieClip;

    private var _descriptionTxt:TextField;

    private var _baseTextWidth:Number;

    private var _baseBackWidth:Number;

    private var _baseBackX:Number;

    private var _baseBackLeft:Number;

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
        this._baseBackX = this._back.x;
        this._baseBackLeft = this._back.getBounds(this._tip).left;
        this._descriptionTxt.selectable = false;
        this._descriptionTxt.mouseEnabled = false;
        this._descriptionTxt.autoSize = TextFieldAutoSize.LEFT;
        this._descriptionTxt.wordWrap = true;
        addChild(this._tip);
    }

    public function initData(param1:SkillData):void {
        var raw:String = param1.tips || '';
        var lines:Array = raw.split(/<br\s*\/?>|\r?\n/i);
        var lineCount:int = Math.max(1, lines.length);
        var plainLen:int = 0;
        var maxLineChars:int = 0;
        for (var i:int = 0; i < lines.length; i++) {
            var linePlain:String = String(lines[i]).replace(/<[^>]*>/g, '');
            plainLen += linePlain.length;
            if (linePlain.length > maxLineChars) {
                maxLineChars = linePlain.length;
            }
        }
        var needWide:Boolean = lineCount >= 6 || plainLen > 70 || maxLineChars > 18;
        var targetTextW:Number = needWide ? Math.max(this._baseTextWidth, WIDE_TEXT_WIDTH) : this._baseTextWidth;
        this._descriptionTxt.width = targetTextW;
        this._descriptionTxt.htmlText = raw;

        var sx:Number = this._descriptionTxt.scaleX || 1;
        var sy:Number = this._descriptionTxt.scaleY || 1;
        var measuredW:Number = Math.ceil(this._descriptionTxt.textWidth * sx * 1.08) + 12;
        var wrapped:Boolean = this._descriptionTxt.numLines > lineCount;
        var contentW:Number = wrapped ? Math.max(targetTextW, measuredW) : measuredW;
        var contentH:Number = Math.max(this._descriptionTxt.height, this._descriptionTxt.textHeight * sy + 10);

        this._back.x = this._baseBackX;
        this._back.width = Math.max(this._baseBackWidth, contentW + PAD_X * 2);
        this._back.height = Math.max(110.55, contentH + PAD_TOP + PAD_BOTTOM);

        // 锚定左边缘（含底部指向三角）不随横向拉伸漂移
        var curLeft:Number = this._back.getBounds(this._tip).left;
        this._back.x += (this._baseBackLeft - curLeft);

        var backBounds:Rectangle = this._back.getBounds(this._tip);
        this._descriptionTxt.x = backBounds.left + PAD_X;
        this._descriptionTxt.y = backBounds.top + PAD_TOP;
    }
}
}
