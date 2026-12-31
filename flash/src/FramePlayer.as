package {
import animation.event.Events;
import animation.layer.BackLayer;
import animation.layer.FaceLayer;
import animation.layer.FrontLayer;
import animation.layer.PetLayer;
import animation.layer.SoundLayer;
import animation.layer.UILayer;

import data.donotmodify.BuildVersion;

import data.pet.EndData;
import data.pet.FrameData;

import flash.display.Sprite;
import flash.events.TextEvent;
import flash.events.Event;
import flash.system.System;
import flash.text.TextField;
import flash.utils.setInterval;
import flash.utils.setTimeout;

import ui.Resource;
import utils.an.DisplayObjectUtil;

public class FramePlayer extends Sprite {

    private var bgLayer:BackLayer;
    private var petLayer:PetLayer;
    private var uiLayer:UILayer;
    private var fgLayer:FrontLayer;
    private var faceLayer:FaceLayer;
    private var soundLayer:SoundLayer;

    private var _version:int;
    private var _inputEnabled:Boolean = true;
    private var _warnings:Object = {};

    public function FramePlayer() {
        Resource.init();
        this.bgLayer = new BackLayer();
        this.petLayer = new PetLayer();
        this.uiLayer = new UILayer();
        this.fgLayer = new FrontLayer();
        this.faceLayer = new FaceLayer();
        this.soundLayer = new SoundLayer();
        addEventListener(Events.RESOURCE_WARNING, onResourceWarning);
        soundLayer.addEventListener(Events.RESOURCE_WARNING, dispatchEvent);

        addChild(bgLayer);
        addChild(petLayer);
        addChild(uiLayer);
        addChild(fgLayer);
        addChild(faceLayer);
        petLayer.bgLayer = bgLayer;
        petLayer.fgLayer = fgLayer;
        petLayer.soundLayer = soundLayer;

        addEventListener(Event.REMOVED_FROM_STAGE, removed);
    }

    private function onResourceWarning(event:TextEvent):void {
        // 同一个资源可能同时出现在头像、胶囊、状态栏。相同提示每场只记一次。
        if (_warnings[event.text]) return;
        _warnings[event.text] = true;
        uiLayer.appendLogs(new <String>["<font color='#FFB347'>[警告] " + event.text + "</font>"]);
    }

    private function removed(event:Event):void {
        ++_version;
        faceLayer.cancelStart();
        petLayer.dispose();
        bgLayer.initData(null);
        fgLayer.cancelEffect();
        soundLayer.clearSounds();
    }

    public function playFrameJson(frame:Object, next:Function):void {
        playFrame(FrameData.from(frame), next);
    }

    public function playFrame(frame:FrameData, next:Function):void {
        _version++;
        var version:int = _version;
        uiLayer.controlPanel.enableFightControlPanel(false);
        var next0:Function = next;
        next = function ():void {
            if (!checkVersion(version)) {
                return;
            }
            uiLayer.controlPanel.enableFightControlPanel(_inputEnabled);
            next0();
        }

        function loadFrame(cb:Function):void {
            var uiUpdated:Boolean = false;
            var remaining:int = 2;

            function complete():void {
                if (!checkVersion(version)) return;
                remaining--;
                if (remaining === 0) cb();
            }

            function updateUi():void {
                if (uiUpdated) return;
                uiUpdated = true;
                if (!frame.start) {
                    bgLayer.initData(frame.data.mapSwf);
                    var smooth:int = frame.smooth > 0 ? frame.smooth : (frame.move ? FrameData.SMOOTH_TRUE : FrameData.SMOOTH_FALSE);
                    uiLayer.initData(frame.data, smooth);
                }
                soundLayer.playMapSound(frame.data.mapSound);
                if (frame.hpChanges) {
                    for each (var change:Object in frame.hpChanges) {
                        if (change.kind === "Heal") fgLayer.playHPIncrease(change.side, change.change);
                        else if (change.kind === "LoseHp" || change.kind === "Damage") fgLayer.playHPDecrease(change.side, change.change);
                    }
                }
                uiLayer.whenSettled(complete);
            }

            // 耗怒与攻击同时开始；打击点的最终怒气交给怒气条顺序过渡。
            if (frame.angerPayment) {
                uiLayer.playAnger(frame.angerPayment.side, frame.angerPayment.before, frame.angerPayment.after);
            }
            petLayer.initData(frame, function (event:Event):void {
                if (!checkVersion(version)) {
                    return;
                }
                updateUi();
                if (event.type === Events.FRAME_PLAY_END) {
                    complete();
                }
            });
        }

        if (frame.logs) {
            uiLayer.appendLogs(frame.logs);
        }
        if (frame.sleep > 0 || !frame.data) {
            setTimeout(function ():void {
                if (!checkVersion(version)) {
                    return;
                }
                next();
            }, frame.sleep);
        } else if (frame.start) {
            _warnings = {};
            faceLayer.playStart(frame, function ():void {
                if (!checkVersion(version)) {
                    return;
                }
                loadFrame(next);
            });
            if (!checkVersion(version)) return;
            bgLayer.initData(frame.data.mapSwf);
            uiLayer.initData(frame.data, 0);
        } else if (frame.end) {
            loadFrame(function ():void {
                if (!checkVersion(version)) {
                    return;
                }
                fgLayer.playKO(function ():void {
                    if (!checkVersion(version)) {
                        return;
                    }
                    if (frame.end.alert === EndData.HIDDEN) {
                        next();
                    } else {
                        faceLayer.playEnd(frame.end.winner, next);
                    }
                });
            });
        } else {
            loadFrame(next);
            uiLayer.showSkillBubble(frame.move);
        }
    }

    public function playCountDown(next:Function, seconds:int = 10):void {
        fgLayer.playCountDown(next, seconds);
    }

    public function showCountDown(seconds:int):void {
        fgLayer.showCountDown(seconds);
    }

    public function clearCountDown():void {
        fgLayer.clearCountDown();
    }

    public function playFightWaiting():void {
        fgLayer.playFightWaiting();
    }

    public function clearFgLayer():void {
        clearCountDown();
        DisplayObjectUtil.removeAllChildren(fgLayer);
    }

    public function clearLogs():void {
        uiLayer.clearLogs();
    }

    private function checkVersion(version:int):Boolean {
        return this._version === version;
    }

    private static function showDebug(framePlayer:FramePlayer):void {
        var textField:TextField = new TextField();
        textField.y = 300;
        textField.textColor = 0xff0000;
        textField.width = 500;
        framePlayer.addChild(textField);
        setInterval(function ():void {
            var _this:FramePlayer = framePlayer;
            textField.text = ""
                + "bgLayer children:" + _this.bgLayer.numChildren + "\n"
                + "petLayer children:" + _this.petLayer.numChildren + "\n"
                + "uiLayer children:" + _this.uiLayer.numChildren + "\n"
                + "fgLayer children:" + _this.fgLayer.numChildren + "\n"
                + "faceLayer children:" + _this.faceLayer.numChildren + "\n"
                + "system memory:" + int(System.totalMemory / 1024 / 1024) + "MB" + "\n"
            ;
        }, 1000);
    }

    public function updateAnimationMode(mode:int):void {
        petLayer.setAnimationMode(mode);
    }

    public function updateUiStyle(uiStyle:int):void {
        uiLayer.updateUiStyle(uiStyle);
    }

    public function updateGlobalSound(sound:Number):void {
        soundLayer.updateGlobalSound(sound);
    }

    public function updateMapSound(sound:Number):void {
        soundLayer.updateMapSound(sound);
    }

    public function showPetPanel():void {
        uiLayer.showPetPanel();
    }

    public function setInputEnabled(enabled:Boolean):void {
        _inputEnabled = enabled;
        uiLayer.controlPanel.mouseChildren = enabled;
        uiLayer.controlPanel.mouseEnabled = enabled;
        uiLayer.controlPanel.enableFightControlPanel(enabled);
    }

    public function updateAutoFightStatus(show:Boolean):void {
        uiLayer.updateAutoFightStatus(show);
    }

    public function buildVersion():String {
        return BuildVersion.BuildVersion;
    }
}
}
