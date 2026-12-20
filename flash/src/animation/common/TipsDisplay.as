package animation.common {
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.MouseEvent;
import flash.geom.Point;
import flash.geom.Rectangle;
import flash.text.TextField;
import flash.text.TextFieldAutoSize;

import ui.common.UI_multipleTooltip;

import utils.an.DisplayObjectUtil;

public class TipsDisplay extends Sprite {
    private static const BASE_WIDTH:Number = 160;
    private static const WIDE_WIDTH:Number = 250;
    private static const EDGE_PAD:Number = 8;

    private var _tipSkin:MovieClip;
    private var _tipTxt:TextField;
    private var _back:MovieClip;

    private var _source:Sprite;
    private var _tips:String;
    private var _left:Boolean;

    public function TipsDisplay(param1:Sprite) {
        addChild(param1);
        _tipSkin = new UI_multipleTooltip;
        _tipTxt = _tipSkin["tipTxt"];
        _tipTxt.width = BASE_WIDTH;
        _tipTxt.wordWrap = true;
        _tipTxt.autoSize = TextFieldAutoSize.LEFT;
        _back = _tipSkin["backMC"];
        DisplayObjectUtil.disableSprite(_tipSkin);

        _source = param1;
        _source.addEventListener(MouseEvent.ROLL_OVER, this.onTargetOver);
        _source.addEventListener(MouseEvent.ROLL_OUT, this.onTargetOut);
    }

    public function initData(tips:String):void {
        this._tips = tips;
    }

    private function onTargetOver(param1:MouseEvent):void {
        if (!_tips) {
            return;
        }
        var raw:String = _tips || '';
        var plain:String = raw.replace(/<[^>]*>/g, '');
        var isLong:Boolean = raw.indexOf('<br') !== -1 || raw.indexOf('\n') !== -1 || plain.length > 36;
        var targetTextW:Number = isLong ? WIDE_WIDTH : BASE_WIDTH;
        _tipTxt.width = targetTextW;
        this._tipTxt.htmlText = raw;
        var padX:Number = 12;
        var safeTextW:Number = Math.max(
            _tipTxt.numLines > 1 ? targetTextW : 0,
            Math.ceil(_tipTxt.textWidth * 1.2) + 12
        );
        _back.width = Math.max(safeTextW + padX * 2, 60);
        _back.height = Math.max(Math.max(_tipTxt.height, _tipTxt.textHeight + 6) + 18, 28);
        var backBounds:Rectangle = _back.getBounds(_tipSkin);
        _tipTxt.x = backBounds.left + padX;
        _tipTxt.y = backBounds.top + 8;
        stage.addChild(_tipSkin);
        this.deployTooltip();
    }

    private function onTargetOut(param1:MouseEvent):void {
        DisplayObjectUtil.removeFromParent(_tipSkin);
    }

    private function deployTooltip():void {
        var pos:Point = _source.localToGlobal(new Point(0, 0));
        var stageW:Number = stage ? stage.stageWidth : 1200;
        var stageH:Number = stage ? stage.stageHeight : 660;
        var tipW:Number = _back.width;
        var tipH:Number = _back.height;

        var targetX:Number;
        if (_left) {
            targetX = pos.x - tipW;
        } else {
            targetX = pos.x + _source.width;
            if (targetX + tipW > stageW - EDGE_PAD) {
                targetX = pos.x - tipW;
            }
        }
        if (targetX + tipW > stageW - EDGE_PAD) {
            targetX = stageW - tipW - EDGE_PAD;
        }
        if (targetX < EDGE_PAD) {
            targetX = EDGE_PAD;
        }

        var targetY:Number = pos.y + _source.height;
        if (targetY + tipH > stageH - EDGE_PAD) {
            var aboveY:Number = pos.y - tipH;
            if (aboveY >= EDGE_PAD) {
                targetY = aboveY;
            } else {
                targetY = stageH - tipH - EDGE_PAD;
            }
        }
        if (targetY < EDGE_PAD) {
            targetY = EDGE_PAD;
        }

        this._tipSkin.x = targetX;
        this._tipSkin.y = targetY;
    }

    public function setLeft(left:Boolean):void {
        this._left = left;
    }

}
}
