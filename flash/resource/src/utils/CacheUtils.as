package utils {
import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.DisplayObject;
import flash.events.ErrorEvent;
import flash.events.Event;
import flash.events.IOErrorEvent;
import flash.events.SecurityErrorEvent;
import flash.net.URLLoader;
import flash.net.URLLoaderDataFormat;
import flash.net.URLRequest;

public class CacheUtils {
    public static const ACTIVE:int = ResourceLoader.ACTIVE;
    public static const BACKGROUND:int = ResourceLoader.BACKGROUND;
    public static var isHttps:Boolean;
    public static var redirectRes:Boolean;
    private static const S1:String = "ext-s1://";
    private static const EXT_IMAGE:String = "ext-img://";

    private static function request(url:String, kind:String, priority:int, ready:Function,
                                    failed:Function):Function {
        if (!url) {
            failed(new ErrorEvent(ErrorEvent.ERROR, false, false, kind + " 资源地址为空"));
            return null;
        }
        return ResourceLoader.load(url, kind, priority, ready, failed);
    }

    private static function source(url:String, symbol:String, priority:int, ready:Function,
                                   failed:Function):Function {
        if (url && url.indexOf(EXT_IMAGE) == 0) {
            return request(url.slice(EXT_IMAGE.length), "image", priority, ready, failed);
        }
        return request(url, symbol, priority, ready, failed);
    }

    private static function requiredError(event:ErrorEvent):void {
        throw new Error(event.text);
    }

    private static function instantiate(value:*):DisplayObject {
        if (value is BitmapData) return new Bitmap(value.clone());
        var type:Class = value;
        return new type();
    }

    public static function loadItem(url:String, cb:Function, failed:Function = null):Function {
        return source(url, "item", ResourceLoader.NORMAL, function (value:*):void {
            cb(instantiate(value));
        }, failed == null ? requiredError : failed);
    }

    private static function petSource(url:String, priority:int, ready:Function, failed:Function):Function {
        var s1:Boolean = url && url.indexOf(S1) == 0;
        return source(s1 ? url.slice(S1.length) : url, "pet", priority, function (value:*):void {
            ready(value, s1);
        }, failed);
    }

    public static function preloadPet(url:String, ready:Function, failed:Function, priority:int):Function {
        return petSource(url, priority, function (value:*, s1:Boolean):void {
            if (ready != null) ready();
        }, failed);
    }

    public static function loadPet(url:String, ready:Function, failed:Function):Function {
        return petSource(url, ACTIVE, function (value:*, s1:Boolean):void {
            ready(instantiate(value), s1);
        }, failed);
    }

    public static function loadText(url:String, cb:Function, onError:Function = null):void {
        var loader:URLLoader = new URLLoader();
        loader.dataFormat = URLLoaderDataFormat.TEXT;
        loader.addEventListener(Event.COMPLETE, function (event:Event):void {
            cb(loader.data)
        });
        loader.addEventListener(IOErrorEvent.IO_ERROR, function (event:Event):void {
            onError && onError(event)
        });
        loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, function (event:Event):void {
            onError && onError(event)
        });
        loader.load(new URLRequest(url));
    }

    public static function loadEffect(url:String, cb:Function, failed:Function = null):Function {
        return source(url, "effect", ResourceLoader.SCENE,
            function(effect:Class):void { cb(new effect()); }, failed == null ? requiredError : failed);
    }

    public static function loadMapContent(url:String, cb:Function, failed:Function = null):Function {
        if (failed == null) failed = requiredError;
        if (url && url.indexOf(EXT_IMAGE) == 0) {
            return request(url.slice(EXT_IMAGE.length), "image", ResourceLoader.SCENE,
                    function(bitmap:BitmapData):void { cb(new Bitmap(bitmap.clone())); }, failed);
        }
        return request(url, "map", ResourceLoader.SCENE, cb, failed);
    }

    public static function loadSound(url:String, cb:Function, failed:Function):Function {
        return request(url, "sound", ResourceLoader.NORMAL, cb, failed);
    }
}
}
