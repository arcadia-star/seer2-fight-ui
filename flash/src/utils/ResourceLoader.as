package utils {
import data.Config;
import flash.events.ErrorEvent;

// 只管理请求的排队、合并和并发位置，不接触 Flash 下载器或 DLL。
internal final class ResourceLoader {
    public static const ACTIVE:int = 0;
    public static const SCENE:int = 1;
    public static const NORMAL:int = 2;
    public static const BACKGROUND:int = 3;
    private static const LIMIT:int = 6;
    private static const BACKGROUND_LIMIT:int = 4;

    private static const tasks:Object = {};
    private static const waiting:Vector.<LoadTask> = new Vector.<LoadTask>();
    private static const running:Vector.<LoadTask> = new Vector.<LoadTask>();
    private static var pumping:Boolean;

    public static function load(url:String, kind:String, priority:int, ready:Function, failed:Function):Function {
        url = proxyHttp2Https(url);
        var key:String = kind + ":" + url;
        var value:*;
        try {
            value = ResourcePool.get(kind, url);
        } catch (e:Error) {
            failed(new ErrorEvent(ErrorEvent.ERROR, false, false, url + " " + e.message));
            return null;
        }
        if (value != null) {
            ready(value);
            return null;
        }

        var task:LoadTask = tasks[key];
        if (!task) {
            task = new LoadTask(kind, url, key);
            // 地图的根对象只能属于一个容器，不合并请求。
            if (kind != "map") tasks[key] = task;
            waiting.push(task);
        }
        var listener:Object = task.subscribe(priority, ready, failed);
        pump();
        if (!listener.ready) return null;
        return function():void {
            if (task.unsubscribe(listener)) cancel(task);
        };
    }

    private static function cancel(task:LoadTask):void {
        var index:int = waiting.indexOf(task);
        if (index >= 0) {
            waiting.splice(index, 1);
            delete tasks[task.key];
        } else if (running.indexOf(task) >= 0) {
            // 结果分发时，前一个回调也可以取消后一个订阅，此时传输已经结束。
            task.cancel();
        }
    }

    private static function nextIndex():int {
        var best:int = 0;
        for (var i:int = 1; i < waiting.length; ++i) {
            if (waiting[i].priority < waiting[best].priority) best = i;
        }
        if (waiting[best].priority == BACKGROUND) {
            var count:int = 0;
            for each (var task:LoadTask in running) {
                if (task.priority == BACKGROUND && ++count == BACKGROUND_LIMIT) return -1;
            }
        }
        return best;
    }

    private static function pump():void {
        if (pumping) return;
        pumping = true;
        var problem:Error;
        try {
            while (running.length < LIMIT && waiting.length) {
                var index:int = nextIndex();
                if (index < 0) break;
                var task:LoadTask = waiting.splice(index, 1)[0];
                running.push(task);
                try {
                    start(task);
                } catch (e:Error) {
                    // 同步命中或同步失败的回调也不能中断其余可运行任务。
                    if (!problem) problem = e;
                }
            }
        } finally {
            pumping = false;
        }
        if (problem) throw problem;
    }

    private static function start(task:LoadTask):void {
        // 等待期间另一个播放器或原版战斗可能已完成下载。
        var hit:*;
        try {
            hit = ResourcePool.get(task.kind, task.url);
        } catch (e:Error) {
            finish(task, null, e.message);
            return;
        }
        if (hit != null) finish(task, hit, null);
        else task.start(downloaded);
    }

    private static function downloaded(task:LoadTask, raw:*, reason:String):void {
        var value:*;
        if (reason == null) {
            try {
                value = ResourcePool.put(task.kind, task.url, raw);
            } catch (e:Error) {
                reason = e.message;
            }
        }
        finish(task, value, reason);
    }

    private static function finish(task:LoadTask, value:*, reason:String):void {
        delete tasks[task.key];
        running.splice(running.indexOf(task), 1);
        try {
            task.deliver(value, reason);
        } finally {
            pump();
        }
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
}
