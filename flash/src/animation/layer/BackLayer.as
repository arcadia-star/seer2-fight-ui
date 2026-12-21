package animation.layer {

import animation.event.Events;
import enums.FightSide;
import flash.events.ErrorEvent;
import ui.UI_Map0;

import flash.display.DisplayObject;
import flash.display.Sprite;

import utils.CacheUtils;
import utils.an.ArenaUtil;
import utils.an.DisplayObjectUtil;
import utils.an.vibration.DriftDirection;
import utils.an.vibration.VerticalVibration;

public class BackLayer extends Sprite {
    private const _groundVibration:VerticalVibration = new VerticalVibration();
    private const _frontVibration:VerticalVibration = new VerticalVibration();
    private var _url:String;
    private var _cancel:Function;
    private var _sprite:DisplayObject;
    private var _front:Sprite;
    private var _ground:Sprite;

    public function initData(url:String):void {
        if (url === _url) {
            return
        }
        if (_cancel != null) _cancel();
        _cancel = null;
        _groundVibration.dispose();
        _frontVibration.dispose();
        _front = null;
        _ground = null;
        if (!url) {
            DisplayObjectUtil.removeFromParent(_sprite);
            _url = url;
            _sprite = null;
            return;
        }
        _url = url;
        _cancel = CacheUtils.loadMapContent(url, showMap, function(error:ErrorEvent):void {
            showMap(new UI_Map0());
            dispatchEvent(Events.resourceWarning("地图加载失败，使用默认地图", error));
        });
    }

    private function showMap(obj:DisplayObject):void {
        _cancel = null;
        DisplayObjectUtil.removeFromParent(_sprite);
        _sprite = obj;
        if ("front_mc" in obj) _front = obj["front_mc"];
        if ("ground_mc" in obj) _ground = obj["ground_mc"];
        addChild(obj);
    }

    public function drift(side:int):void {
        if (!_ground) {
            return;
        }
        if (side == FightSide.LEFT) {
            ArenaUtil.startDrift(DriftDirection.LEFT, _ground);
        } else {
            ArenaUtil.startDrift(DriftDirection.RIGHT, _ground);
        }

    }

    public function vibrate():void {
        if (!_ground || !_front) {
            return;
        }
        _groundVibration.vibrate(_ground);
        _frontVibration.vibrate(_front);
    }

}
}
