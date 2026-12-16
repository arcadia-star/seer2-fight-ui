package utils {
import animation.ext.ImgPet;
import animation.ext.S1Pet;

import flash.display.Bitmap;
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.events.Event;

import ui.IconFallback;
import ui.PetFallback;
import ui.SkillEffect0;
import ui.UI_Map0;
import ui.sound.MapSound0;
import ui.sound.PetSound0;

public class CacheUtils extends Sprite {
    public static const PET_EXT_S1:String = "ext-s1://";
    public static const EXT_IMAGE:String = "ext-img://";

    public static function loadItem(url:String, cb:Function):void {
        if (mayLoadAsExtImg(url, cb, IconFallback)) {
            return;
        }
        CacheUtils0.loadClass(url, cb, "item", IconFallback);
    }

    public static function loadEffect(url:String, cb:Function):void {
        CacheUtils0.loadClass(url, cb, "effect", SkillEffect0);
    }

    public static function loadPet(url:String, cb:Function, maxTimeout:uint = 3000):void {
        if (mayLoadAsExtImg(url, cb, PetFallback, ImgPet)) {
            return;
        }
        if (mayLoadAsExtPet(url, cb, PetFallback, S1Pet)) {
            return;
        }
        CacheUtils0.loadClass(url, cb, "pet", PetFallback, maxTimeout);
    }

    public static function loadMapContent(url:String, cb:Function):void {
        if (mayLoadAsExtImg(url, cb, UI_Map0)) {
            return;
        }
        CacheUtils0.loadContent(url, cb, UI_Map0);
    }

    public static function loadSkillSound(url:String, cb:Function, onError:Function):void {
        CacheUtils0.loadSound(url, cb, onError);
    }

    public static function loadPetSound(url:String, cb:Function):void {
        CacheUtils0.loadSound(url, cb, function (error:Event):void {
            cb(new PetSound0);
        });
    }

    public static function loadMapSound(url:String, cb:Function):void {
        CacheUtils0.loadSound(url, cb, function (error:Event):void {
            cb(new MapSound0);
        });
    }

    private static function mayLoadAsExtImg(url:String, cb:Function, fallback:Class, wrapper:Class = null):Boolean {
        var EXT:String = EXT_IMAGE;
        if (url.slice(0, EXT.length) === EXT) {
            CacheUtils0.loadContent(url.slice(EXT.length), function (content:*):void {
                if (content is fallback) {
                    cb(content);
                    return;
                }
                var bitmap:Bitmap = new Bitmap(content.bitmapData.clone());
                cb(wrapper ? new wrapper(bitmap) : bitmap);
            }, fallback);
            return true;
        }
        return false;
    }

    private static function mayLoadAsExtPet(url:String, cb:Function, fallback:Class, wrapper:Class):Boolean {
        var EXT:String = PET_EXT_S1;
        if (url.slice(0, EXT.length) === EXT) {
            CacheUtils0.loadClass(url.slice(EXT.length), function (mc:MovieClip):void {
                if (mc is fallback) {
                    cb(mc);
                    return;
                }
                cb(new wrapper(mc));
            }, "pet", fallback);
            return true;
        }
        return false;
    }
}
}

import data.Config;

import flash.display.Loader;
import flash.display.LoaderInfo;
import flash.events.Event;
import flash.media.Sound;
import flash.utils.clearTimeout;
import flash.utils.setTimeout;

import ui.Resource;

import utils.LRUCache;
import utils.Utils;

class CacheUtils0 {

    private static const waiting:Array = [];
    private static const inFlight:Object = {};
    private static const inFlightSounds:Object = {};
    private static var loading:int = 0;

    private static function loadResourceNext():void {
        while (waiting.length > 0 && loading <= 6) {
            var next:* = waiting.shift();
            if (next && inFlight[next.url]) {
                startResourceLoad(next.url, next.maxTimeout);
                return;
            }
        }
    }

    /**
     * 指定时间内未触发加载时快速失败；相同 URL 的并发请求合并为单次加载。
     */
    public static function loadResource(url:String, cb:Function, onError:Function = null, max:int = 6, maxTimeout:uint = 3000):void {
        var listeners:Array = inFlight[url] as Array;
        if (listeners) {
            listeners.push({cb: cb, onError: onError});
            return;
        }
        inFlight[url] = [{cb: cb, onError: onError}];
        if (loading > max) {
            waiting.push({url: url, maxTimeout: maxTimeout});
            return;
        }
        startResourceLoad(url, maxTimeout);
    }

    private static function startResourceLoad(url:String, maxTimeout:uint):void {
        loading++;
        var flag:Boolean = false;

        function finish(loaderInfo:LoaderInfo, errorEvent:Event):void {
            if (flag) {
                return;
            }
            flag = true;
            loading--;
            clearTimeout(timeout);
            var listeners:Array = inFlight[url] as Array;
            delete inFlight[url];
            Utils.async(loadResourceNext);
            if (!listeners) {
                return;
            }
            for each (var item:Object in listeners) {
                if (loaderInfo) {
                    if (item.cb != null) item.cb(loaderInfo);
                } else if (item.onError != null) {
                    item.onError(errorEvent);
                }
            }
        }

        var loader:Loader = Utils.load(proxyHttp2Https(url), function (loaderInfo:LoaderInfo):void {
            finish(loaderInfo, null);
        }, function (event:Event):void {
            finish(null, event);
        });
        var timeout:uint = setTimeout(function ():void {
            if (flag) {
                return;
            }
            if (!loader.contentLoaderInfo.bytesLoaded) {
                finish(null, new Event("timeout"));
            }
        }, maxTimeout);
    }

    private static const CONTENT_CACHE:LRUCache = new LRUCache(1000);

    public static function loadContent(url:String, cb:Function, fallback:Class):void {
        if (!url) {
            cb(new fallback);
            return;
        }
        var exist:* = CONTENT_CACHE.get(url);
        if (exist) {
            cb(exist);
            return;
        }
        loadResource(url, function (loaderInfo:LoaderInfo):void {
            CONTENT_CACHE.put(url, loaderInfo.content);
            cb(loaderInfo.content);
        }, function ():void {
            cb(new fallback);
        });
    }

    private static const CLASS_CACHE:LRUCache = new LRUCache(1000);

    public static function loadClass(url:String, cb:Function, name:String, fallback:Class, maxTimeout:uint = 3000):void {
        if (!url) {
            cb(new fallback);
            return;
        }
        if (url.slice(0, Resource.MARK.length) === Resource.MARK) {
            var clazz:Class = Resource.clazz[url.slice(Resource.MARK.length)];
            if (clazz) {
                cb(new clazz);
                return;
            }
        }
        var exist:Class = CLASS_CACHE.get(url);
        if (exist) {
            cb(new exist);
            return;
        }
        loadResource(url, function (loaderInfo:LoaderInfo):void {
            try {
                var clazz:Class = loaderInfo.applicationDomain.getDefinition(name) as Class;
                CLASS_CACHE.put(url, clazz);
                cb(new clazz);
                //加载失败走兜底逻辑
            } catch (e:Object) {
                cb(new fallback);
            }
        }, function ():void {
            cb(new fallback);
        }, 6, maxTimeout);
    }

    private static const SOUND_CACHE:LRUCache = new LRUCache(1000);

    public static function loadSound(url:String, cb:Function, onError:Function):void {
        if (!url) {
            onError(new Event("empty-url"));
            return;
        }
        var exist:Sound = SOUND_CACHE.get(url);
        if (exist) {
            cb(exist);
            return;
        }
        var pending:Array = inFlightSounds[url] as Array;
        if (pending) {
            pending.push({cb: cb, onError: onError});
            return;
        }
        inFlightSounds[url] = [{cb: cb, onError: onError}];
        Utils.loadSound(proxyHttp2Https(url), function (sound:Sound):void {
            SOUND_CACHE.put(url, sound);
            var list:Array = inFlightSounds[url] as Array;
            delete inFlightSounds[url];
            for each (var item:Object in list) {
                if (item.cb != null) item.cb(sound);
            }
        }, function (error:Event):void {
            var list:Array = inFlightSounds[url] as Array;
            delete inFlightSounds[url];
            for each (var item:Object in list) {
                if (item.onError != null) item.onError(error);
            }
        });
    }


    private static const S2_DOMAIN:String = "http://seer2.61.com/";
    private static const S2_PROXY:String = "https://cdn.jsdelivr.net/gh/arcadia-star/seer2-origin-client@1.0.0/seer2.61.com/";
    private static const RES:String = "res/";

    private static function proxyHttp2Https(url:String):String {
        if (Config.redirectRes && url.slice(0, RES.length) === RES) {
            url = S2_DOMAIN + url;
        }
        if (Config.isHttps && url.slice(0, S2_DOMAIN.length) === S2_DOMAIN) {
            return S2_PROXY + url.slice(S2_DOMAIN.length)
        }
        return url;
    }
}
