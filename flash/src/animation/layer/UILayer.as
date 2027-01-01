package animation.layer {
import animation.event.OperateEvent;
import animation.hub.FightControlPanel;
import animation.hub.SkillPanel;
import animation.status.Double2v1FightStatusPanel;
import animation.status.DoubleFightStatusPanel;
import animation.status.FightStatusPanel;
import animation.status.SPTFightStatusPanel;
import animation.status.YuCunFightStatusPanel;

import data.pet.ArenaData;
import data.pet.FrameData;
import data.pet.MoveData;
import data.pet.SkillData;

import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.MouseEvent;

import utils.an.DisplayUtil;

public class UILayer extends Sprite {
    private var _uiStyle:int = 0;
    private var _controlPanel:FightControlPanel;
    private var _statusPanel:FightStatusPanel;
    private var _arenaData:ArenaData;
    // 帧数据可以原地更新，保留上次显示的值而非引用。
    private var _round:int;
    private var _masterPid:uint;

    public function UILayer() {
        this._controlPanel = new FightControlPanel();
        this._controlPanel.y = 550;
        this._statusPanel = new FightStatusPanel();
        addChild(_controlPanel);
        addChild(_statusPanel);
        bindDisabledSkillClicks();
    }

    private function bindDisabledSkillClicks():void {
        var sp:SkillPanel = this._controlPanel.skills;
        var buttons:Array = [sp.skill0, sp.skill1, sp.skill2, sp.skill3, sp.superSkill];
        for each (var sb:MovieClip in buttons) {
            sb.addEventListener(MouseEvent.CLICK, function (event:MouseEvent):void {
                var targetObj:Object = event.currentTarget;
                var sk:SkillData = targetObj && ("skill" in targetObj) ? targetObj.skill() as SkillData : null;
                if (sk && !sk.enable) {
                    sp.hideTip();
                    sp.dispatchEvent(OperateEvent.skill(sk.id));
                }
            });
        }
        var refreshCursor:Function = function (event:MouseEvent):void {
            enableSkillCursors();
        };
        sp.prev.addEventListener(MouseEvent.CLICK, refreshCursor);
        sp.next.addEventListener(MouseEvent.CLICK, refreshCursor);
    }

    private function enableSkillCursors():void {
        var sp:SkillPanel = this._controlPanel.skills;
        for each (var sb:MovieClip in [sp.skill0, sp.skill1, sp.skill2, sp.skill3, sp.superSkill]) {
            if (sb) sb.buttonMode = sb.useHandCursor = true;
        }
    }

    public function initData(arenaData:ArenaData, smooth:int, start:Boolean = false):void {
        var reset:Boolean = start || !_arenaData || _round != arenaData.round || _masterPid != arenaData.left.master.pid;
        _round = arenaData.round;
        _masterPid = arenaData.left.master.pid;
        this._arenaData = arenaData;
        this._controlPanel.initData(arenaData.left, reset);
        enableSkillCursors();
        this._statusPanel.initData(arenaData, smooth == FrameData.SMOOTH_TRUE);
    }

    public function playAnger(side:int, before:int, after:int):void {
        this._statusPanel.playAnger(side, before, after);
    }

    public function whenSettled(done:Function):void {
        this._statusPanel.whenSettled(done);
    }

    public function showSkillBubble(move:MoveData):void {
        if (!move || !move.skill) {
            return;
        }
        this._statusPanel.showSkillBubble(move.side, move.skill);
    }

    public function showPetPanel():void {
        this._controlPanel.showPetPanel();
    }

    public function appendLogs(logs:Vector.<String>):void {
        this._controlPanel.appendLogs(logs);
    }

    public function clearLogs():void {
        this._controlPanel.clearLogs();
    }

    public function updateAutoFightStatus(show:Boolean):void {
        this._controlPanel.updateAutoFightStatus(show);
    }

    public function updateUiStyle(uiStyle:int):void {
        if (_uiStyle === uiStyle) {
            return;
        }
        _uiStyle = uiStyle;
        var next:FightStatusPanel;
        if (_uiStyle === 1) {
            next = new SPTFightStatusPanel();
        } else if (_uiStyle === 2) {
            next = new DoubleFightStatusPanel();
        } else if (_uiStyle === 3) {
            next = new Double2v1FightStatusPanel();
        } else if (_uiStyle === 4) {
            next = new YuCunFightStatusPanel();
        } else {
            next = new FightStatusPanel();
        }
        DisplayUtil.replaceChild(_statusPanel, next);
        _statusPanel = next;
        if (_arenaData) {
            this._statusPanel.initData(_arenaData, false);
        }
    }

    public function get controlPanel():FightControlPanel {
        return _controlPanel;
    }
}
}
