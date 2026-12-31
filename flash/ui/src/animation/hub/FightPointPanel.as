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
    private static const EXPAND_W:Number = 480;
    private static const MIN_EXPAND_H:Number = 320;
    private static const OUTER_PAD:Number = 10;
    private static const INNER_PAD:Number = 12;
    private static const HEADER_H:Number = 20;
    private static const HEADER_GAP:Number = 8;
    private static const SCROLL_W:Number = 4;
    private static const SCROLL_GAP:Number = 8;
    private static const WHEEL_STEP:int = 3;

    private var _mc:MovieClip;
    private var _prevBtn:SimpleButton;
    private var _nextBtn:SimpleButton;
    private var _contentTxt:TextField;
    private var _hitZone:Sprite;

    private var _statusList:Vector.<String>;
    private var _stickToBottom:Boolean = true;

    private var _expandPanel:Sprite;
    private var _expandW:Number = EXPAND_W;
    private var _expandH:Number = MIN_EXPAND_H;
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
        var txtBounds:Rectangle = this._contentTxt.getBounds(this._mc);
        var prevBounds:Rectangle = this._prevBtn.getBounds(this._mc);
        var nextBounds:Rectangle = this._nextBtn.getBounds(this._mc);
        var btnLeft:Number = Math.min(prevBounds.left, nextBounds.left);
        var hitX:Number = (txtBounds.width > 0 ? txtBounds.left : 10) + 4;
        var hitY:Number = (txtBounds.height > 0 ? txtBounds.top : 11) + 6;
        var hitRight:Number = btnLeft > hitX + 40 ? btnLeft - 10 : hitX + 170;
        var hitW:Number = Math.max(40, Math.min(txtBounds.width > 0 ? txtBounds.right : hitRight, hitRight) - hitX);
        var hitH:Number = Math.max(30, (txtBounds.height > 0 ? txtBounds.height : 88) - 12);
        this._hitZone.graphics.beginFill(0x000000, 0);
        this._hitZone.graphics.drawRect(hitX, hitY, hitW, hitH);
        this._hitZone.graphics.endFill();
        this._hitZone.mouseEnabled = true;
        this._mc.addChildAt(this._hitZone, 0);

        this._prevBtn.addEventListener(MouseEvent.CLICK, this.onPrev);
        this._nextBtn.addEventListener(MouseEvent.CLICK, this.onNext);
        this._hitZone.addEventListener(MouseEvent.ROLL_OVER, this.onTriggerRollOver);
        this._hitZone.addEventListener(MouseEvent.ROLL_OUT, this.onExpandRollOut);
        this._mc.addEventListener(MouseEvent.MOUSE_WHEEL, this.onCompactWheel);
        this._mc.addEventListener(Event.REMOVED_FROM_STAGE, this.onRemovedFromStage);

        this.buildExpandPanel();
    }

    private function buildExpandPanel():void {
        this._expandPanel = new Sprite();
        this._expandPanel.mouseEnabled = true;
        this._expandPanel.mouseChildren = true;

        this._headerTitle = new TextField();
        this._headerTitle.defaultTextFormat = new TextFormat("_sans", 12, 0x66FFFF, true);
        this._headerTitle.selectable = false;
        this._headerTitle.mouseEnabled = false;
        this._headerTitle.text = "战斗日志（0）";
        this._expandPanel.addChild(this._headerTitle);

        this._headerHint = new TextField();
        var hintFmt:TextFormat = new TextFormat("_sans", 11, 0x7AB8C8, false);
        hintFmt.align = TextFormatAlign.RIGHT;
        this._headerHint.defaultTextFormat = hintFmt;
        this._headerHint.selectable = false;
        this._headerHint.mouseEnabled = false;
        this._headerHint.text = "滚轮滚动 · 移出收起";
        this._expandPanel.addChild(this._headerHint);

        this._expandTxt = new TextField();
        var bodyFmt:TextFormat = new TextFormat("_sans", 12, 0x66FFFF, false);
        bodyFmt.leading = 3;
        this._expandTxt.defaultTextFormat = bodyFmt;
        this._expandTxt.multiline = true;
        this._expandTxt.wordWrap = true;
        this._expandTxt.selectable = true;
        this._expandTxt.mouseEnabled = true;
        this._expandTxt.mouseWheelEnabled = false;
        this._expandPanel.addChild(this._expandTxt);

        this._scrollBar = new Sprite();
        this._scrollBar.buttonMode = true;
        this._scrollBar.addEventListener(MouseEvent.MOUSE_DOWN, this.onScrollTrackDown);
        this._expandPanel.addChild(this._scrollBar);

        this._expandPanel.addEventListener(MouseEvent.ROLL_OVER, this.onExpandRollOver);
        this._expandPanel.addEventListener(MouseEvent.ROLL_OUT, this.onExpandRollOut);
        this._expandPanel.addEventListener(MouseEvent.MOUSE_WHEEL, this.onExpandWheel);

        this.layoutExpandPanel(EXPAND_W, MIN_EXPAND_H);
    }

    private function layoutExpandPanel(panelW:Number, panelH:Number):void {
        this._expandW = panelW;
        this._expandH = panelH;

        var g:Object = this._expandPanel.graphics;
        g.clear();
        // 对齐 FightUI（UI_FightSkillTip / back.history）原生暗青底 + #52E5F9 科技描边风格
        g.lineStyle(2, 0x0A1118, 0.96);
        g.beginFill(0x10161B, 0.95);
        g.drawRoundRect(0, 0, panelW, panelH, 10, 10);
        g.endFill();

        g.lineStyle(1.5, 0x52E5F9, 0.9);
        g.drawRoundRect(1.5, 1.5, panelW - 3, panelH - 3, 8, 8);

        var dividerY:Number = INNER_PAD + HEADER_H + 2;
        g.lineStyle(1, 0x52E5F9, 0.28);
        g.moveTo(INNER_PAD, dividerY);
        g.lineTo(panelW - INNER_PAD, dividerY);

        this._headerTitle.x = INNER_PAD;
        this._headerTitle.y = INNER_PAD;
        this._headerTitle.width = 220;
        this._headerTitle.height = HEADER_H;

        this._headerHint.x = panelW - INNER_PAD - 180;
        this._headerHint.y = INNER_PAD + 1;
        this._headerHint.width = 180;
        this._headerHint.height = HEADER_H;

        var bodyTop:Number = dividerY + HEADER_GAP;
        var bodyH:Number = Math.max(60, panelH - bodyTop - INNER_PAD);
        this._expandTxt.x = INNER_PAD;
        this._expandTxt.y = bodyTop;
        this._expandTxt.width = panelW - INNER_PAD * 2 - SCROLL_W - SCROLL_GAP;
        this._expandTxt.height = bodyH;

        this._scrollBar.x = panelW - INNER_PAD - SCROLL_W;
        this._scrollBar.y = bodyTop;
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
        var panelW:Number = Math.min(EXPAND_W, Math.max(260, st.stageWidth - OUTER_PAD * 2));
        var panelH:Number = Math.max(MIN_EXPAND_H, st.stageHeight - OUTER_PAD * 2);
        if (panelW !== this._expandW || panelH !== this._expandH) {
            this.layoutExpandPanel(panelW, panelH);
        }
        this._expandPanel.x = OUTER_PAD;
        this._expandPanel.y = OUTER_PAD;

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
        var trackH:Number = this._expandTxt.height;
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
        this._headerTitle.text = "战斗日志（" + this._statusList.length + "）";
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
        var trackH:Number = this._expandTxt.height;
        g.beginFill(0x0B1014, 0.78);
        g.drawRoundRect(0, 0, SCROLL_W, trackH, 2, 2);
        g.endFill();

        var maxV:int = this._expandTxt.maxScrollV;
        var totalLines:int = Math.max(1, this._expandTxt.numLines);
        var visibleLines:int = Math.max(1, totalLines - maxV + 1);
        var thumbH:Number = maxV <= 1
            ? trackH
            : Math.max(20, Math.min(trackH, trackH * (visibleLines / totalLines)));
        var ratio:Number = maxV <= 1 ? 1 : (this._expandTxt.scrollV - 1) / (maxV - 1);
        var thumbY:Number = ratio * (trackH - thumbH);

        g.beginFill(maxV <= 1 ? 0x2B5966 : 0x52E5F9, 0.88);
        g.drawRoundRect(0, thumbY, SCROLL_W, thumbH, 2, 2);
        g.endFill();
    }

    public function clearLogs():void {
        this._statusList.length = 0;
        this._stickToBottom = true;
        this._contentTxt.htmlText = "";
        if (this._expanded) {
            this.renderExpandContent(true);
        } else {
            this._headerTitle.text = "战斗日志（0）";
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
