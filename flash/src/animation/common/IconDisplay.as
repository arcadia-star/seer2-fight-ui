package animation.common {

import animation.event.Events;
import flash.events.ErrorEvent;
import flash.display.DisplayObject;
import flash.display.MovieClip;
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
            return
        }
        if (_cancel != null) _cancel();
        _cancel = null;
        DisplayObjectUtil.removeFromParent(_icon);
        _icon = null;
        _url = url;
        if (url) loadIcon(url);
    }

    private function loadIcon(url:String):void {
        _cancel = CacheUtils.loadItem(url, function(obj:DisplayObject):void {
            showIcon(mayWrapIcon(url, obj));
        }, function(error:ErrorEvent):void {
            showIcon(new IconFallback());
            dispatchEvent(Events.resourceWarning("图标加载失败，使用默认图标", error));
        });
    }

    private function showIcon(obj:DisplayObject):void {
        _cancel = null;
        _icon = obj;
        addChild(_icon);
        if (_useScale) {
            if (!isNaN(_scaleX)) _icon.scaleX = _scaleX;
            if (!isNaN(_scaleY)) _icon.scaleY = _scaleY;
        } else if (!isNaN(_maxWidth)) {
            if (_url && (
                _url.indexOf("item/feature/icon/") !== -1 ||
                _url.indexOf("item/emblem/icon/") !== -1 ||
                _url.indexOf("item/pet/icon/") !== -1
            )) {
                var fitW:Number = Math.min(_maxWidth, 26);
                var fitH:Number = Math.min(_maxHeight, 26);
                DisplayObjectUtil.setSize(_icon, fitW, fitH);
                var b:Rectangle = _icon.getBounds(this);
                if (b.width > 0 && b.height > 0) {
                    _icon.x += (_maxWidth - b.width) / 2 - b.left;
                    _icon.y += (_maxHeight - b.height) / 2 - b.top;
                }
            } else {
                DisplayObjectUtil.setSize(_icon, _maxWidth, _maxHeight);
            }
        }
    }

    public function setSize(param1:Number):void {
        setBoundary(param1, param1);
    }

    public function setBoundary(param1:Number, param2:Number):void {
        this._useScale = false;
        this._maxWidth = param1;
        this._maxHeight = param2;
        if (_icon) {
            DisplayObjectUtil.setSize(_icon, _maxWidth, _maxHeight);
        }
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
        if (scaleX) {
            this._scaleY = scaleY;
        }
        if (_icon) {
            _icon.scaleX = scaleX;
            _icon.scaleY = scaleY;
        }
    }

    private static function mayWrapIcon(url:String, obj:DisplayObject):DisplayObject {
        if (url.indexOf("res/pet/icon/") !== -1) {
            return new CroppedMovieClip(obj as MovieClip, 54, 54);
        }

        if (url.indexOf("res/skill/sideEffect/") !== -1) {
            return new CroppedMovieClip(obj as MovieClip, 30, 30);
        }

        return obj;
    }
}
}
