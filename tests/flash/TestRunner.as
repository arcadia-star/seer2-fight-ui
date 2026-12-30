package {
import flash.display.Sprite;
import flash.external.ExternalInterface;
import flash.utils.clearTimeout;
import flash.utils.getTimer;
import flash.utils.setTimeout;

// 轻量异步测试驱动：串行执行每个用例，单用例超时自动报错，结果通过 ExternalInterface 回传。
public class TestRunner {
    private static const CASE_TIMEOUT_MS:int = 12000;

    public var root:Sprite;
    private const queue:Array = [];
    private const results:Array = [];
    private var index:int = 0;
    private var startedAt:int;
    private var passed:int = 0;
    private var failed:int = 0;

    public function TestRunner(root:Sprite) {
        this.root = root;
    }

    public function addSync(name:String, fn:Function):void {
        queue.push({name: name, fn: function (done:Function):void {
            fn();
            done();
        }});
    }

    public function add(name:String, fn:Function):void {
        queue.push({name: name, fn: fn});
    }

    public function assert(condition:Boolean, message:String):void {
        if (!condition) throw new Error(message);
    }

    public function assertEqual(actual:*, expected:*, message:String):void {
        if (actual !== expected) {
            throw new Error(message + " (expected=" + expected + ", actual=" + actual + ")");
        }
    }

    public function assertThrows(fn:Function, message:String):void {
        var threw:Boolean = false;
        try {
            fn();
        } catch (e:Error) {
            threw = true;
        }
        if (!threw) throw new Error(message + " (expected exception)");
    }

    public function run():void {
        startedAt = getTimer();
        next();
    }

    private function next():void {
        if (index >= queue.length) {
            var payload:Object = {
                status: failed === 0 ? "PASS" : "FAIL",
                passed: passed,
                failed: failed,
                durationMs: getTimer() - startedAt,
                cases: results
            };
            trace("SUITE_" + payload.status + " passed=" + passed + " failed=" + failed + " ms=" + payload.durationMs);
            if (ExternalInterface.available) ExternalInterface.call("testSuiteDone", payload);
            return;
        }

        var item:Object = queue[index++];
        var caseStart:int = getTimer();
        var settled:Boolean = false;
        var watchdog:uint = setTimeout(function ():void {
            finish(false, "timeout after " + CASE_TIMEOUT_MS + "ms");
        }, CASE_TIMEOUT_MS);

        function finish(ok:Boolean, error:String = null):void {
            if (settled) return;
            settled = true;
            clearTimeout(watchdog);
            if (ok) ++passed; else ++failed;
            var entry:Object = {
                name: item.name,
                ok: ok,
                ms: getTimer() - caseStart
            };
            if (error) entry.error = error;
            results.push(entry);
            trace((ok ? "PASS " : "FAIL ") + item.name + " (" + entry.ms + "ms)" + (error ? ": " + error : ""));
            if (ExternalInterface.available) ExternalInterface.call("testCaseResult", entry);
            // 隔一 tick 执行下一个用例，避免上一用例的同步尾事件串扰。
            setTimeout(next, 10);
        }

        try {
            item.fn(function (err:String = null):void {
                if (err) finish(false, err);
                else finish(true);
            });
        } catch (e:Error) {
            finish(false, e.message);
        }
    }
}
}
