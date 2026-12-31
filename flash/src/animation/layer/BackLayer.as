package animation.layer {
import animation.camera.HorizontalDrifting;
import animation.camera.VerticalVibration;
import animation.event.Events;

import flash.display.DisplayObject;
import flash.display.Sprite;
import flash.events.ErrorEvent;

import ui.UI_Map0;

import utils.CacheUtils;
import utils.an.DisplayObjectUtil;

public class BackLayer extends Sprite {
    private const _drifting:HorizontalDrifting = new HorizontalDrifting();
    private const _groundVibration:VerticalVibration = new VerticalVibration();
    private const _frontVibration:VerticalVibration = new VerticalVibration();
    private var _url:String;
    private var _cancel:Function;
    private var _sprite:DisplayObject;
    private var _front:Sprite;
    private var _ground:Sprite;

    public function initData(url:String):void {
        if (url === _url) {
            return;
        }
        if (_cancel != null) _cancel();
        _cancel = null;
        _drifting.dispose();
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
        if (_ground) _drifting.drift(side, _ground);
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
