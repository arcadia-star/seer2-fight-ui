package utils {
import flash.display.BitmapData;
import flash.media.Sound;
import flash.system.ApplicationDomain;

// 缓存中保存原生域、位图和声音。向播放器交付导出类，不共享显示实例。
internal final class ResourcePool {
    private static const INTERNAL:String = "internal://";
    private static const POOL:String = "com.taomee.seer2.core.cache.FrameResourcePool";
    private static const domain:ApplicationDomain = ApplicationDomain.currentDomain;
    private static const shared:Class = domain.hasDefinition(POOL) ? domain.getDefinition(POOL) as Class : null;
    private static const local:Object = {};

    private static function pool(kind:String):LRUCache {
        if (!local[kind]) local[kind] = new LRUCache(kind == "item" ? 1000 : 100);
        return local[kind];
    }

    public static function get(kind:String, url:String):* {
        if (url.indexOf(INTERNAL) == 0) {
            var symbol:String = "battle.skin." + url.slice(INTERNAL.length);
            var type:Class = Class(domain.getDefinition(symbol));
            return kind == "map" || kind == "sound" ? new type() : type;
        }
        if (kind == "map") return null;
        var raw:* = shared ? shared.get(kind, url) : pool(kind).get(url);
        return raw == null ? null : resolve(kind, raw);
    }

    public static function put(kind:String, url:String, raw:*):* {
        if (kind == "map") return raw;
        var value:* = resolve(kind, raw);
        if (shared) {
            // 两端同时下载时，使用先入池的那一份。
            var stored:* = shared.put(kind, url, raw);
            if (stored !== raw) return resolve(kind, stored);
        } else {
            pool(kind).put(url, raw);
        }
        return value;
    }

    private static function resolve(kind:String, raw:*):* {
        if (kind == "image") return BitmapData(raw);
        if (kind == "sound") return Sound(raw);
        var swf:ApplicationDomain = ApplicationDomain(raw);
        if (!swf.hasDefinition(kind)) throw new Error("缺少导出类 " + kind);
        return Class(swf.getDefinition(kind));
    }
}
}
