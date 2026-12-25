package animation.loading {
import animation.common.IconDisplay;
import animation.common.PetIconDisplay;

import data.pet.PetData;
import data.pet.TeamData;

import flash.display.Bitmap;
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;
import flash.text.TextField;
import flash.text.TextFormat;
import flash.utils.clearInterval;
import flash.utils.getTimer;
import flash.utils.setInterval;

import ui.splash.UI_FightLoading;
import ui.splash.UI_FightLoading_An;

import utils.NumberUtil;
import utils.an.DisplayObjectUtil;
import utils.an.DisplayUtil;

public class ArenaLoadingBar extends Sprite {

    private static const MIN_OPENING_MS:int = 1500;

    private var _openedAt:int;

    private var _resourcesReady:Boolean;

    private var _displayed:Boolean;

    private var _leftTeam:TeamData;

    private var _rightTeam:TeamData;

    private var _loadingBar:MovieClip;

    private var _digitalVec:Vector.<MovieClip>;

    private var _animation:UI_FightLoading_An;

    private const _portraits:Vector.<IconDisplay> = new Vector.<IconDisplay>();

    private var _TipTxt:TextField;

    private var _format:TextFormat;

    private var _tipList:Vector.<String>;
    private var _tipInterval:int;

    private var _curIndex:int = -1;

    public function ArenaLoadingBar() {
        super();
        this.initialize();
    }

    public function initData(left:TeamData, right:TeamData, tips:Vector.<String>):void {
        _leftTeam = left;
        _rightTeam = right;
        this._tipList = tips;
        this._curIndex = -1;
        this.updateTip();
        _animation.leftFighterFrame.subBorder.visible = left.slave != null;
        _animation.rightFighterFrame.subBorder.visible = right.slave != null;
        if (_displayed) applyFighterInfo();
    }

    // 队伍信息、头像推迟到 display 事件后填充。
    private function applyFighterInfo():void {
        if (_leftTeam == null) return;
        setFighterInfo(_animation.leftFighterFrame, _leftTeam);
        setFighterInfo(_animation.rightFighterFrame, _rightTeam);
    }

    private function initialize():void {
        DisplayObjectUtil.disableSprite(this);
        this.createChildren();
        this.addAnimationEventListener();
    }

    private function createChildren():void {
        this._loadingBar = new UI_FightLoading;
        this._animation = new UI_FightLoading_An;
        this._animation.x = 116;
        this._animation.y = 56;
        this._loadingBar.addChildAt(this._animation, 1);
        this._digitalVec = Vector.<MovieClip>([this._loadingBar["digital0"], this._loadingBar["digital1"], this._loadingBar["digital2"]]);
        this.addChild(this._loadingBar);
        this.updateDigitalVec(this._digitalVec, 0);
        this._TipTxt = new TextField();
        this._format = new TextFormat("_sans");
        this._format.size = 14;
        this._format.align = "center";
        this._TipTxt.defaultTextFormat = this._format;
        this._TipTxt.selectable = true;
        this._TipTxt.wordWrap = true;
        this._TipTxt.multiline = true;
        this._TipTxt.x = 355;
        this._TipTxt.y = 54;
        this._TipTxt.width = 490;
        this._tipList = new Vector.<String>();
        this.updateTip();
        this._tipInterval = setInterval(updateTip, 3000);
        addChild(this._TipTxt);
        _animation.leftFighterFrame.detailTxt.visible = false;
        _animation.rightFighterFrame.detailTxt.visible = false;
    }

    private function RGB(param1:uint, param2:uint, param3:uint):uint {
        return param1 << 16 | param2 << 8 | param3;
    }

    private function updateTip():void {
        var _loc2_:uint = 0;
        if (this._curIndex == -1) {
            _loc2_ = uint(this._tipList.length * Math.random());
            this._curIndex = _loc2_;
            this.updateTxt();
        } else if (this._curIndex + 1 < this._tipList.length) {
            _loc2_ = uint(this._curIndex + 1);
            this._curIndex = _loc2_;
            this.updateTxt();
        } else {
            _loc2_ = 0;
            this._curIndex = _loc2_;
            this.updateTxt();
        }
    }

    private function updateTxt():void {
        this._format.color = this.RGB(255, uint(255 * Math.random()), uint(255 * Math.random()));
        this._format.color = 16777062;
        this._TipTxt.defaultTextFormat = this._format;
        if (_curIndex >= _tipList.length) {
            this._TipTxt.htmlText = "<a href='https://github.com/arcadia-star/seer2-fight-ui' target='_blank'>https://github.com/arcadia-star/seer2-fight-ui</a>";
        } else {
            var tips:* = this._tipList[this._curIndex];
            this._TipTxt.htmlText = "<font color=\'#FFFF66\'>小贴士:</font>" + tips;
        }
    }

    private function setFighterInfo(frame:MovieClip, team:TeamData):void {
        frame.detailTxt.visible = true;
        setLabel(frame.detailTxt.nameTxt, team.master.name);
        setLabel(frame.detailTxt.levelTxt, team.master.level.toString());
        addIcons(team.master, new PetIconDisplay(), frame.iconHolder, frame.typeHolder);
        frame.subBorder.visible = team.slave != null;
        if (team.slave) {
            addIcons(team.slave, new IconDisplay(), frame.subIconHolder, frame.subTypeHolder);
        }
    }

    // 设备字体无法随父元件旋转，沿用 FLA 的字体和排版生成一次标签。
    private function setLabel(field:TextField, value:String):void {
        field.text = value;
        var label:Bitmap = DisplayUtil.copyDisplayAsBmp(field);
        label.name = field.name;
        label.x = field.x;
        label.y = field.y;
        DisplayUtil.replaceChild(field, label);
    }

    private function addIcons(pet:PetData, portrait:IconDisplay, iconHolder:MovieClip, typeHolder:MovieClip):void {
        _portraits.push(portrait);
        iconHolder.addChild(portrait);
        portrait.initData(pet.petIcon);

        var typeIcon:IconDisplay = new IconDisplay();
        typeHolder.addChild(typeIcon);
        typeIcon.initData(pet.typeIcon);
    }

    private function addAnimationEventListener():void {
        _animation.addEventListener("display", onDisplay);
        _animation.addEventListener("end", onEnd);
    }

    private function onDisplay(event:Event):void {
        if (_displayed) return;
        _displayed = true;
        _openedAt = getTimer();
        applyFighterInfo();
        // 头像随整个开场界面显示和移除。
        addEventListener(Event.ENTER_FRAME, tryVanish);
        tryVanish();
    }

    public function finish():void {
        _resourcesReady = true;
        updateProgress(99);
    }

    private function tryVanish(event:Event = null):void {
        if (!_resourcesReady || getTimer() - _openedAt < MIN_OPENING_MS) return;
        for each (var portrait:IconDisplay in _portraits) {
            if (portrait.loading) return;
        }

        removeEventListener(Event.ENTER_FRAME, tryVanish);
        updateProgress(100);
        _animation.leftFighterFrame.detailTxt.visible = false;
        _animation.rightFighterFrame.detailTxt.visible = false;
        _animation.gotoAndPlay("vanish");
    }

    private function onEnd(event:Event):void {
        dispatchEvent(new Event(Event.CLOSE));
    }

    private function updateDigitalVec(param1:Vector.<MovieClip>, param2:int):void {
        var _loc7_:MovieClip = null;
        var _loc3_:int = int(param1.length);
        var _loc4_:Vector.<int>;
        var _loc5_:int = int((_loc4_ = NumberUtil.parseNumberToDigitVec(param2)).length - 1);
        var _loc6_:int = _loc3_ - 1;
        while (_loc6_ >= 0) {
            (_loc7_ = param1[_loc6_]).gotoAndStop(1);
            _loc7_.visible = false;
            if (_loc5_ >= 0) {
                _loc7_.gotoAndStop(_loc4_[_loc5_] + 1);
                _loc7_.visible = true;
                _loc5_--;
            }
            _loc6_--;
        }
    }

    public function updateProgress(param1:int):void {
        this.updateDigitalVec(this._digitalVec, param1);
    }

    public function dispose():void {
        removeEventListener(Event.ENTER_FRAME, tryVanish);
        _animation.removeEventListener("display", onDisplay);
        _animation.removeEventListener("end", onEnd);
        _animation.stop();
        DisplayObjectUtil.removeFromParent(this);
        clearInterval(_tipInterval);
    }
}
}
