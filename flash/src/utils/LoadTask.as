package utils {
import flash.display.Bitmap;
import flash.display.Loader;
import flash.events.ErrorEvent;
import flash.events.Event;
import flash.events.IEventDispatcher;
import flash.events.IOErrorEvent;
import flash.events.ProgressEvent;
import flash.events.SecurityErrorEvent;
import flash.media.Sound;
import flash.net.URLRequest;
import flash.system.LoaderContext;
import flash.system.Security;
import flash.system.SecurityDomain;
import flash.utils.clearTimeout;
import flash.utils.getTimer;
import flash.utils.setTimeout;

// 一次传输有自己的超时和订阅者。排队、合并请求都不会重置传输时间。
internal final class LoadTask {
    private static const IDLE_MS:int = 10000;
    private static const TOTAL_MS:int = 30000;

    public var kind:String;
    public var url:String;
    public var key:String;
    private const listeners:Array = [];
    private var loader:Loader;
    private var sound:Sound;
    private var source:IEventDispatcher;
    private var finished:Function;
    private var timer:uint;
    private var startedAt:int;
    private var lastProgressAt:int;
    private var lastBytes:Number = 0;

    public function LoadTask(kind:String, url:String, key:String) {
        this.kind = kind;
        this.url = url;
        this.key = key;
    }

    public function get priority():int {
        var best:int = ResourceLoader.BACKGROUND;
        for each (var listener:Object in listeners) best = Math.min(best, listener.priority);
        return best;
    }

    public function subscribe(priority:int, ready:Function, failed:Function):Object {
        var listener:Object = {priority:priority, ready:ready, failed:failed};
        listeners.push(listener);
        return listener;
    }

    public function unsubscribe(listener:Object):Boolean {
        var index:int = listeners.indexOf(listener);
        if (index < 0) return false;
        listeners.splice(index, 1);
        listener.ready = listener.failed = null;
        return listeners.length == 0;
    }

    public function deliver(value:*, reason:String):void {
        var problem:Error;
        while (listeners.length) {
            var listener:Object = listeners.shift();
            try {
                if (reason == null) listener.ready(value);
                else listener.failed(new ErrorEvent(ErrorEvent.ERROR, false, false, url + " " + reason));
            } catch (e:Error) {
                if (!problem) problem = e;
            } finally {
                listener.ready = listener.failed = null;
            }
        }
        if (problem) throw problem;
    }

    public function start(onFinish:Function):void {
        finished = onFinish;
        if (kind == "sound") {
            sound = new Sound();
            source = sound;
        } else {
            loader = new Loader();
            source = loader.contentLoaderInfo;
        }
        source.addEventListener(Event.COMPLETE, complete);
        source.addEventListener(IOErrorEvent.IO_ERROR, error);
        source.addEventListener(SecurityErrorEvent.SECURITY_ERROR, error);
        source.addEventListener(ProgressEvent.PROGRESS, progress);
        startedAt = lastProgressAt = getTimer();
        timer = setTimeout(checkTimeout, IDLE_MS);
        try {
            if (sound) sound.load(new URLRequest(url));
            else loader.load(new URLRequest(url), loadContext());
        } catch (e:Error) {
            finish(null, e.toString());
        }
    }

    private function loadContext():LoaderContext {
        var context:LoaderContext = new LoaderContext(true);
        // 仅网页 Flash 需要把跨域 SWF 导入当前安全域，AIR 应用沙箱不支持该设置。
        if (Security.sandboxType == Security.REMOTE) {
            context.securityDomain = SecurityDomain.currentDomain;
        }
        return context;
    }

    private function progress(event:ProgressEvent):void {
        if (event.bytesLoaded > lastBytes) {
            lastBytes = event.bytesLoaded;
            lastProgressAt = getTimer();
        }
    }

    private function checkTimeout():void {
        var now:int = getTimer();
        // 桌面代理缓存未命中时先收完整个模型，Flash 此时看不到下载进度。
        // 首字节前沿用总期限；收到数据后才使用停滞期限。
        var idle:int = (kind == "pet" && lastBytes == 0 ? TOTAL_MS : IDLE_MS) - int(now - lastProgressAt);
        var total:int = TOTAL_MS - int(now - startedAt);
        if (total <= 0) finish(null, "超过最长加载时间", true);
        else if (idle <= 0) finish(null, "资源下载停滞", true);
        else timer = setTimeout(checkTimeout, Math.min(IDLE_MS, idle, total));
    }

    private function complete(event:Event):void {
        var value:*;
        try {
            if (sound) value = sound;
            else if (kind == "map") value = loader.content;
            else if (kind == "image") {
                if (loader.content is Bitmap) value = Bitmap(loader.content).bitmapData;
            } else value = loader.contentLoaderInfo.applicationDomain;
        } catch (e:SecurityError) {
            finish(null, e.toString());
            return;
        }
        finish(value, kind == "image" && !value ? "需要位图" : null);
    }

    private function error(event:ErrorEvent):void {
        finish(null, event.text);
    }

    public function cancel():void {
        finish(null, "取消加载", true);
    }

    private function finish(value:*, reason:String = null, stop:Boolean = false):void {
        clearTimeout(timer);
        source.removeEventListener(Event.COMPLETE, complete);
        source.removeEventListener(IOErrorEvent.IO_ERROR, error);
        source.removeEventListener(SecurityErrorEvent.SECURITY_ERROR, error);
        source.removeEventListener(ProgressEvent.PROGRESS, progress);
        try {
            if (stop) {
                if (sound) sound.close();
                else loader.unloadAndStop(false);
            }
        } finally {
            source = null;
            loader = null;
            sound = null;
            finished(this, value, reason);
        }
    }
}
}
