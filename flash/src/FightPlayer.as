package {
import animation.event.OperateEvent;

import data.Config;
import data.pet.FrameData;

import flash.display.Sprite;
import flash.events.ErrorEvent;

import utils.Utils;

[SWF(width="1200", height="660", frameRate="24")]
public class FightPlayer extends Sprite {
    private var config:Config;
    private var framePlayer:FramePlayer;

    public function FightPlayer() {
        this.config = Config.from(this);
        this.framePlayer = new FramePlayer();
        framePlayer.updateAnimationMode(config.animationMode);
        addChild(framePlayer);
        framePlayer.addEventListener(ErrorEvent.ERROR, function (error:ErrorEvent):void {
            callJs('error', error.text);
        });

        Utils.addCallbackJs("playFrame", playFrame);
        Utils.addCallbackJs("updateUiStyle", updateUiStyle);
        Utils.addCallbackJs("updateAnimationMode", framePlayer.updateAnimationMode);
        Utils.addCallbackJs("updateGlobalSound", updateGlobalSound);
        Utils.addCallbackJs("updateMapSound", updateMapSound);
        Utils.addCallbackJs("setInputEnabled", framePlayer.setInputEnabled);
        Utils.addCallbackJs("showPetPanel", framePlayer.showPetPanel);
        Utils.addCallbackJs("clearLogs", framePlayer.clearLogs);
        Utils.async(function ():void {
            callJs('init')
        });
        framePlayer.addEventListener(OperateEvent.OPERATE_END, function (event:OperateEvent):void {
            callJs('operate', event.data.toObject());
        });
    }

    public function playFrame(frame:Object, version:Object):void {
        var frameData:FrameData = FrameData.from(frame);
        callJs("playStart", null, version);
        framePlayer.playFrame(frameData, function ():void {
            callJs("playEnd", null, version);
        })
    }

    public function updateUiStyle(uiStyle:int):void {
        framePlayer.updateUiStyle(uiStyle);
    }

    public function updateGlobalSound(volume:Number):void {
        framePlayer.updateGlobalSound(volume / 100);
    }

    public function updateMapSound(volume:Number):void {
        framePlayer.updateMapSound(volume / 100);
    }

    public function callJs(type0:String, data:Object = null, version:Object = null):void {
        Utils.callJs(config.jsCallback, type0, data, version);
    }
}
}
