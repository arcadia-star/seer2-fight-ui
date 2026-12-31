package animation.common {

import animation.event.Events;
import flash.events.ErrorEvent;
import flash.display.DisplayObject;
import flash.display.Sprite;
import flash.events.Event;
import flash.geom.Rectangle;

import ui.IconFallback;
import utils.CacheUtils;
import utils.an.DisplayObjectUtil;

public class IconDisplay extends Sprite {
    protected var _url:String;
    protected var _icon:DisplayObject;

    protected var _maxWidth:Number;
    protected var _maxHeight:Number;
    protected var _scaleX:Number;
    protected var _scaleY:Number;
    private var _useScale:Boolean = false;
    private var _cancel:Function;

    public function IconDisplay() {
        mouseChildren = false;
        addEventListener(Event.REMOVED_FROM_STAGE, removed);
        addEventListener(Event.ADDED_TO_STAGE, added);
    }

    private function removed(event:Event):void {
        if (_cancel != null) {
            _cancel();
            _cancel = null;
        }
    }

    private function added(event:Event):void {
        if (_url && !_icon && _cancel == null) loadIcon(_url);
    }

    public function get loading():Boolean {
        return _cancel != null;
    }

    public function initData(url:String):void {
        if (url === _url) {
            return;
        }
        if (_cancel != null) _cancel();
        _cancel = null;
        DisplayObjectUtil.removeFromParent(_icon);
        _icon = null;
        _url = url;
        if (url) loadIcon(url);
    }

    private function loadIcon(url:String):void {
        _cancel = CacheUtils.loadItem(url, function (icon:DisplayObject):void {
            if (url.indexOf("res/pet/icon/") >= 0) {
                icon.scrollRect = new Rectangle(0, 0, 54, 54);
            } else if (url.indexOf("res/skill/sideEffect/") >= 0) {
                icon.scrollRect = new Rectangle(0, 0, 30, 30);
            }
            showIcon(icon);
        }, loadFailed);
    }

    private function loadFailed(error:ErrorEvent):void {
        showIcon(new IconFallback());
        dispatchEvent(Events.resourceWarning("图标加载失败，使用默认图标", error));
    }

    private function showIcon(obj:DisplayObject):void {
        _cancel = null;
        _icon = obj;
        addChild(_icon);
        if (_useScale) {
            if (!isNaN(_scaleX)) _icon.scaleX = _scaleX;
            if (!isNaN(_scaleY)) _icon.scaleY = _scaleY;
        } else {
            fitIcon();
        }
    }

    private function fitIcon():void {
        if (!_icon || isNaN(_maxWidth)) {
            return;
        }
        var bounds:Rectangle = _icon.scrollRect || _icon.getBounds(_icon);
        var scale:Number = Math.min(_maxWidth / bounds.width, _maxHeight / bounds.height);
        _icon.scaleX = _icon.scaleY = scale;
        _icon.x = (_maxWidth - bounds.width * scale) / 2 - bounds.left * scale;
        _icon.y = (_maxHeight - bounds.height * scale) / 2 - bounds.top * scale;
    }

    public function setSize(param1:Number):void {
        setBoundary(param1, param1);
    }

    public function setBoundary(param1:Number, param2:Number):void {
        this._useScale = false;
        this._maxWidth = param1;
        this._maxHeight = param2;
        fitIcon();
    }

    public function setScale(scaleX:Number, scaleY:Number):void {
        /*setBoundary通过绝对数值设置缩放,有时我们希望通过相对数值来更灵活地缩放;
        两个参数是宽与高的缩放倍数;
        特别地,某参数为0时则维持原判(保持原来的缩放倍率);
        非常不希望你设置缩放0倍,不想让他显示的话建议直接设置visible*/
        this._useScale = true;
        if (scaleX) {
            this._scaleX = scaleX;
        }
        if (scaleY) {
            this._scaleY = scaleY;
        }
        if (_icon) {
            _icon.scaleX = scaleX;
            _icon.scaleY = scaleY;
        }
    }
}
}
