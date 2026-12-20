package animation.hub {

import flash.display.MovieClip;
import flash.display.SimpleButton;
import flash.display.Sprite;
import flash.display.Stage;
import flash.events.Event;
import flash.events.MouseEvent;
import flash.events.TimerEvent;
import flash.geom.Rectangle;
import flash.text.TextField;
import flash.text.TextFormat;
import flash.text.TextFormatAlign;
import flash.utils.Timer;

public class FightPointPanel extends Sprite {

    private static const MAX_LOGS:int = 500;
    private static const EXPAND_W:Number = 580;
    private static const EXPAND_H:Number = 380;
    private static const HEADER_H:Number = 28;
    private static const PAD_X:Number = 12;
    private static const PAD_BOTTOM:Number = 10;
    private static const SCROLL_W:Number = 6;
    private static const WHEEL_STEP:int = 3;

    private var _mc:MovieClip;
    private var _prevBtn:SimpleButton;
    private var _nextBtn:SimpleButton;
    private var _contentTxt:TextField;
    private var _hitZone:Sprite;

    private var _statusList:Vector.<String>;
    private var _stickToBottom:Boolean = true;

    private var _expandPanel:Sprite;
    private var _headerTitle:TextField;
    private var _headerHint:TextField;
    private var _expandTxt:TextField;
    private var _scrollBar:Sprite;
    private var _expanded:Boolean = false;
    private var _stageRef:Stage;
    private var _closeTimer:Timer;

    public function FightPointPanel(mc:MovieClip) {
        super();
        this._mc = mc;
        this._prevBtn = this._mc["prevBtn"];
        this._nextBtn = this._mc["nextBtn"];
        this._contentTxt = this._mc["contentTxt"];
        this._statusList = new Vector.<String>();
        this._closeTimer = new Timer(80, 1);
        this._closeTimer.addEventListener(TimerEvent.TIMER_COMPLETE, this.onCloseTimer);

        this._contentTxt.mouseEnabled = false;
        this._contentTxt.mouseWheelEnabled = false;
        this._contentTxt.multiline = true;
        this._contentTxt.wordWrap = true;
        this._contentTxt.htmlText = "";

        this._hitZone = new Sprite();
        var bounds:Rectangle = this._mc.getBounds(this._mc);
        var hitX:Number = bounds.width > 0 ? bounds.left : 0;
        var hitY:Number = bounds.height > 0 ? bounds.top : 0;
        var hitW:Number = bounds.width > 0 ? bounds.width : 220;
        var hitH:Number = bounds.height > 0 ? bounds.height : 96;
        this._hitZone.graphics.beginFill(0x000000, 0);
        this._hitZone.graphics.drawRect(hitX, hitY, hitW, hitH);
        this._hitZone.graphics.endFill();
        this._mc.addChildAt(this._hitZone, 0);
        this._mc.mouseEnabled = true;

        this._prevBtn.addEventListener(MouseEvent.CLICK, this.onPrev);
        this._nextBtn.addEventListener(MouseEvent.CLICK, this.onNext);
        this._mc.addEventListener(MouseEvent.ROLL_OVER, this.onTriggerRollOver);
        this._mc.addEventListener(MouseEvent.MOUSE_WHEEL, this.onCompactWheel);
        this._mc.addEventListener(Event.REMOVED_FROM_STAGE, this.onRemovedFromStage);

        this.buildExpandPanel();
    }

    private function buildExpandPanel():void {
        this._expandPanel = new Sprite();
        this._expandPanel.mouseEnabled = true;
        this._expandPanel.mouseChildren = true;

        // Background + rounded tech border matching FightUI tooltips
        this._expandPanel.graphics.lineStyle(1.5, 0x38BDF8, 0.85);
        this._expandPanel.graphics.beginFill(0x0B1220, 0.94);
        this._expandPanel.graphics.drawRoundRect(0, 0, EXPAND_W, EXPAND_H, 8, 8);
        this._expandPanel.graphics.endFill();

        // Header strip
        this._expandPanel.graphics.lineStyle(0, 0, 0);
        this._expandPanel.graphics.beginFill(0x132038, 0.95);
        this._expandPanel.graphics.drawRoundRect(1, 1, EXPAND_W - 2, HEADER_H, 14, 14);
        this._expandPanel.graphics.drawRect(1, 1 + HEADER_H - 7, EXPAND_W - 2, 7);
        this._expandPanel.graphics.endFill();
        this._expandPanel.graphics.lineStyle(1, 0x1E3A5F, 0.9);
        this._expandPanel.graphics.moveTo(1, HEADER_H + 1);
        this._expandPanel.graphics.lineTo(EXPAND_W - 1, HEADER_H + 1);

        this._headerTitle = new TextField();
        this._headerTitle.defaultTextFormat = new TextFormat("_sans", 12, 0x38BDF8, true);
        this._headerTitle.selectable = false;
        this._headerTitle.mouseEnabled = false;
        this._headerTitle.x = PAD_X;
        this._headerTitle.y = 5;
        this._headerTitle.width = 280;
        this._headerTitle.height = 20;
        this._headerTitle.text = "战斗日志（0 条）";
        this._expandPanel.addChild(this._headerTitle);

        this._headerHint = new TextField();
        var hintFmt:TextFormat = new TextFormat("_sans", 11, 0x94A3B8, false);
        hintFmt.align = TextFormatAlign.RIGHT;
        this._headerHint.defaultTextFormat = hintFmt;
        this._headerHint.selectable = false;
        this._headerHint.mouseEnabled = false;
        this._headerHint.x = EXPAND_W - 230;
        this._headerHint.y = 6;
        this._headerHint.width = 218;
        this._headerHint.height = 20;
        this._headerHint.text = "滚轮滚动 · 移出自动收起";
        this._expandPanel.addChild(this._headerHint);

        this._expandTxt = new TextField();
        var bodyFmt:TextFormat = new TextFormat("_sans", 12, 0xE2E8F0, false);
        bodyFmt.leading = 4;
        this._expandTxt.defaultTextFormat = bodyFmt;
        this._expandTxt.multiline = true;
        this._expandTxt.wordWrap = true;
        this._expandTxt.selectable = true;
        this._expandTxt.mouseEnabled = true;
        this._expandTxt.mouseWheelEnabled = false;
        this._expandTxt.x = PAD_X;
        this._expandTxt.y = HEADER_H + 6;
        this._expandTxt.width = EXPAND_W - PAD_X * 2 - SCROLL_W - 6;
        this._expandTxt.height = EXPAND_H - HEADER_H - PAD_BOTTOM - 6;
        this._expandPanel.addChild(this._expandTxt);

        this._scrollBar = new Sprite();
        this._scrollBar.x = EXPAND_W - PAD_X - SCROLL_W + 4;
        this._scrollBar.y = HEADER_H + 8;
        this._scrollBar.buttonMode = true;
        this._scrollBar.addEventListener(MouseEvent.MOUSE_DOWN, this.onScrollTrackDown);
        this._expandPanel.addChild(this._scrollBar);

        this._expandPanel.addEventListener(MouseEvent.ROLL_OVER, this.onExpandRollOver);
        this._expandPanel.addEventListener(MouseEvent.ROLL_OUT, this.onExpandRollOut);
        this._expandPanel.addEventListener(MouseEvent.MOUSE_WHEEL, this.onExpandWheel);
    }

    private function onTriggerRollOver(e:MouseEvent):void {
        this._closeTimer.stop();
        this.showExpanded();
    }

    private function onExpandRollOver(e:MouseEvent):void {
        this._closeTimer.stop();
    }

    private function onExpandRollOut(e:MouseEvent):void {
        this._closeTimer.reset();
        this._closeTimer.start();
    }

    private function onCloseTimer(e:TimerEvent):void {
        if (!this._expanded) return;
        var st:Stage = this._stageRef || this._mc.stage;
        if (!st) {
            this.hideExpanded();
            return;
        }
        var rect:Rectangle = this._expandPanel.getBounds(st);
        if (st.mouseX < rect.left || st.mouseX > rect.right || st.mouseY < rect.top || st.mouseY > rect.bottom) {
            this.hideExpanded();
        }
    }

    private function onStageMouseLeave(e:Event):void {
        this.hideExpanded();
    }

    private function onRemovedFromStage(e:Event):void {
        this.hideExpanded();
    }

    private function showExpanded():void {
        var st:Stage = this._mc.stage;
        if (!st) return;
        this._stageRef = st;
        var triggerRect:Rectangle = this._mc.getBounds(st);
        var panelX:Number = Math.max(8, Math.min(st.stageWidth - EXPAND_W - 8, triggerRect.left));
        var panelY:Number = Math.max(8, Math.min(st.stageHeight - EXPAND_H - 8, triggerRect.bottom - EXPAND_H));
        this._expandPanel.x = panelX;
        this._expandPanel.y = panelY;

        this.renderExpandContent(true);
        if (!this._expandPanel.parent) {
            st.addChild(this._expandPanel);
        } else {
            st.setChildIndex(this._expandPanel, st.numChildren - 1);
        }
        st.addEventListener(Event.MOUSE_LEAVE, this.onStageMouseLeave);
        this._expanded = true;
    }

    private function hideExpanded():void {
        this._closeTimer.stop();
        if (this._stageRef) {
            this._stageRef.removeEventListener(Event.MOUSE_LEAVE, this.onStageMouseLeave);
        }
        if (this._expandPanel.parent) {
            this._expandPanel.parent.removeChild(this._expandPanel);
        }
        this._expanded = false;
    }

    private function onCompactWheel(e:MouseEvent):void {
        var delta:int = e.delta > 0 ? -2 : (e.delta < 0 ? 2 : 0);
        if (delta === 0) return;
        this.scrollCompactBy(delta);
        e.stopPropagation();
    }

    private function onExpandWheel(e:MouseEvent):void {
        var delta:int = e.delta > 0 ? -WHEEL_STEP : (e.delta < 0 ? WHEEL_STEP : 0);
        if (delta === 0) return;
        var target:int = this._expandTxt.scrollV + delta;
        if (target < 1) target = 1;
        if (target > this._expandTxt.maxScrollV) target = this._expandTxt.maxScrollV;
        this._expandTxt.scrollV = target;
        this._stickToBottom = (this._expandTxt.scrollV >= this._expandTxt.maxScrollV);
        this.updateScrollBar();
        e.stopPropagation();
    }

    private function onScrollTrackDown(e:MouseEvent):void {
        var trackH:Number = EXPAND_H - HEADER_H - PAD_BOTTOM - 10;
        if (this._expandTxt.maxScrollV <= 1 || trackH <= 0) return;
        var ratio:Number = Math.max(0, Math.min(1, e.localY / trackH));
        var target:int = 1 + Math.round(ratio * (this._expandTxt.maxScrollV - 1));
        this._expandTxt.scrollV = target;
        this._stickToBottom = (this._expandTxt.scrollV >= this._expandTxt.maxScrollV);
        this.updateScrollBar();
    }

    private function scrollCompactBy(delta:int):void {
        var next:int = this._contentTxt.scrollV + delta;
        if (next < 1) next = 1;
        if (next > this._contentTxt.maxScrollV) next = this._contentTxt.maxScrollV;
        this._contentTxt.scrollV = next;
    }

    private function onPrev(e:MouseEvent):void {
        this.scrollCompactBy(-3);
    }

    private function onNext(e:MouseEvent):void {
        this.scrollCompactBy(3);
    }

    private function buildJoinedHtml():String {
        var len:int = this._statusList.length;
        if (len === 0) return "";
        var parts:Array = new Array(len);
        for (var i:int = 0; i < len; i++) {
            parts[i] = this._statusList[i];
        }
        return parts.join("<br>");
    }

    private function renderCompactContent():void {
        this._contentTxt.htmlText = this.buildJoinedHtml();
        this._contentTxt.scrollV = this._contentTxt.maxScrollV;
    }

    private function renderExpandContent(forceBottom:Boolean):void {
        var prevScroll:int = this._expandTxt.scrollV;
        this._headerTitle.text = "战斗日志（共 " + this._statusList.length + " 条）";
        this._expandTxt.htmlText = this.buildJoinedHtml();
        if (forceBottom || this._stickToBottom) {
            this._expandTxt.scrollV = this._expandTxt.maxScrollV;
            this._stickToBottom = true;
        } else {
            this._expandTxt.scrollV = Math.max(1, Math.min(prevScroll, this._expandTxt.maxScrollV));
        }
        this.updateScrollBar();
    }

    private function updateScrollBar():void {
        var g:Object = this._scrollBar.graphics;
        g.clear();
        var trackH:Number = EXPAND_H - HEADER_H - PAD_BOTTOM - 10;
        g.beginFill(0x1E293B, 0.85);
        g.drawRoundRect(0, 0, SCROLL_W, trackH, 3, 3);
        g.endFill();

        var maxV:int = this._expandTxt.maxScrollV;
        var totalLines:int = Math.max(1, this._expandTxt.numLines);
        var visibleLines:int = Math.max(1, totalLines - maxV + 1);
        var thumbH:Number = maxV <= 1
            ? trackH
            : Math.max(24, Math.min(trackH, trackH * (visibleLines / totalLines)));
        var ratio:Number = maxV <= 1 ? 1 : (this._expandTxt.scrollV - 1) / (maxV - 1);
        var thumbY:Number = ratio * (trackH - thumbH);

        g.beginFill(maxV <= 1 ? 0x475569 : 0x38BDF8, 0.9);
        g.drawRoundRect(0, thumbY, SCROLL_W, thumbH, 3, 3);
        g.endFill();
    }

    public function clearLogs():void {
        this._statusList.length = 0;
        this._stickToBottom = true;
        this._contentTxt.htmlText = "";
        if (this._expanded) {
            this.renderExpandContent(true);
        } else {
            this._headerTitle.text = "战斗日志（共 0 条）";
            this._expandTxt.htmlText = "";
        }
    }

    public function entryValue(param1:Vector.<String>):void {
        if (!param1 || param1.length === 0) {
            return;
        }
        for (var i:int = 0; i < param1.length; i++) {
            if (param1[i] !== null && param1[i] !== "") {
                this._statusList.push(param1[i]);
            }
        }
        if (this._statusList.length > MAX_LOGS) {
            this._statusList.splice(0, this._statusList.length - MAX_LOGS);
        }
        this.renderCompactContent();
        if (this._expanded) {
            this.renderExpandContent(false);
        }
    }

}
}
