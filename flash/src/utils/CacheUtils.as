package utils {
import animation.ext.ImgPet;
import animation.ext.S1Pet;
import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.MovieClip;
import flash.events.ErrorEvent;
import ui.Resource;

public class CacheUtils {
    public static const ACTIVE:int = ResourceLoader.ACTIVE;
    public static const BACKGROUND:int = ResourceLoader.BACKGROUND;
    public static const PET_EXT_S1:String = "ext-s1://";
    public static const EXT_IMAGE:String = "ext-img://";

    private static function request(url:String, kind:String, priority:int, ready:Function,
                                    failed:Function):Function {
        if (!url) {
            failed(new ErrorEvent(ErrorEvent.ERROR, false, false, kind + " 资源地址为空"));
            return null;
        }
        return ResourceLoader.load(url, kind, priority, ready, failed);
    }

    // 只解析导出类或取得位图数据，实例由实际显示者创建。
    private static function source(url:String, symbol:String, priority:int, ready:Function,
                                   failed:Function):Function {
        if (url && url.indexOf(Resource.MARK) == 0) {
            var embedded:Class = Resource.clazz[url.slice(Resource.MARK.length)];
            if (embedded) ready(embedded);
            else failed(new ErrorEvent(ErrorEvent.ERROR, false, false, "缺少内嵌资源 " + url));
            return null;
        }
        if (url && url.indexOf(EXT_IMAGE) == 0) {
            return request(url.slice(EXT_IMAGE.length), "image", priority, ready, failed);
        }
        if (url && url.indexOf(PET_EXT_S1) == 0) url = url.slice(PET_EXT_S1.length);
        return request(url, symbol, priority, ready, failed);
    }

    public static function preloadPet(url:String, ready:Function, failed:Function, priority:int):Function {
        return source(url, "pet", priority, function(value:*):void { if (ready != null) ready(); }, failed);
    }

    // 保留原有调用签名；超时由一次传输统一决定。
    public static function loadPet(url:String, cb:Function, maxTimeout:uint = 0,
                                   failed:Function = null):Function {
        return source(url, "pet", ACTIVE, function(value:*):void {
            if (value is BitmapData) {
                cb(new ImgPet(new Bitmap(value.clone())));
            } else {
                var model:Class = value;
                var pet:MovieClip = new model();
                cb(url.indexOf(PET_EXT_S1) == 0 ? new S1Pet(pet) : pet);
            }
        }, failed == null ? requiredError : failed);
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

    public static function loadSkillSound(url:String, cb:Function, onError:Function):Function {
        return request(url, "sound", ResourceLoader.NORMAL, cb, onError);
    }

    public static function loadPetSound(url:String, cb:Function, failed:Function = null):Function {
        return loadSkillSound(url, cb, failed == null ? requiredError : failed);
    }

    public static function loadMapSound(url:String, cb:Function, failed:Function = null):Function {
        return loadSkillSound(url, cb, failed == null ? requiredError : failed);
    }
}
}
