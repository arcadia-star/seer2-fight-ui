package utils {
import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.events.ErrorEvent;

public class CacheUtils {
    public static const ACTIVE:int = ResourceLoader.ACTIVE;
    public static const BACKGROUND:int = ResourceLoader.BACKGROUND;
    public static var isHttps:Boolean;
    public static var redirectRes:Boolean;
    public static const embedded:Object = {};
    private static const INTERNAL:String = "internal://";
    private static const EXT_IMAGE:String = "ext-img://";

    private static function request(url:String, kind:String, priority:int, ready:Function,
                                    failed:Function):Function {
        if (!url) {
            failed(new ErrorEvent(ErrorEvent.ERROR, false, false, kind + " 资源地址为空"));
            return null;
        }
        return ResourceLoader.load(url, kind, priority, ready, failed);
    }

    // 只解析导出类或取得位图数据，实例由实际显示者创建。
    public static function source(url:String, symbol:String, priority:int, ready:Function,
                                   failed:Function):Function {
        if (url && url.indexOf(INTERNAL) == 0) {
            var asset:Class = embedded[url.slice(INTERNAL.length)];
            if (asset) ready(asset);
            else failed(new ErrorEvent(ErrorEvent.ERROR, false, false, "缺少内嵌资源 " + url));
            return null;
        }
        if (url && url.indexOf(EXT_IMAGE) == 0) {
            return request(url.slice(EXT_IMAGE.length), "image", priority, ready, failed);
        }
        return request(url, symbol, priority, ready, failed);
    }

    private static function requiredError(event:ErrorEvent):void {
        throw new Error(event.text);
    }

    public static function loadItem(url:String, cb:Function, failed:Function = null):Function {
        return source(url, "item", ResourceLoader.NORMAL, function(value:*):void {
            if (value is BitmapData) cb(new Bitmap(value.clone()));
            else {
                var icon:Class = value;
                cb(new icon());
            }
        }, failed == null ? requiredError : failed);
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
