package animation.layer {
import animation.event.Events;
import animation.loading.ArenaLoadingBar;
import animation.loading.FighterRevenuePanel;
import animation.pet.PetLoader;

import data.pet.FrameData;
import data.pet.PetData;

import flash.display.Shape;
import flash.display.Sprite;
import flash.events.Event;
import flash.events.ErrorEvent;

import ui.end.UI_ScreenCover;

import utils.CacheUtils;
import utils.Utils;
import utils.an.DisplayObjectUtil;

public class FaceLayer extends Sprite {

    private var _loadingBar:ArenaLoadingBar;

    private const _preloads:Array = [];

    public function playStart(frame:FrameData, cb:Function):void {
        cancelStart();
        var bar:ArenaLoadingBar = new ArenaLoadingBar();
        _loadingBar = bar;
        addChild(bar);
        Utils.once(bar, Event.CLOSE, function():void {
            if (bar !== _loadingBar) return;
            removeLoadingBar();
            cb();
        });

        frame.start.missingPets = {};
        var active:Array = [];
        var seen:Object = {};
        for each (var pet:PetData in frame.data.activePets) {
            if (pet && !seen[pet.petSwf]) {
                seen[pet.petSwf] = true;
                active.push(pet.petSwf);
            }
        }
        var remaining:int = active.length;
        function ready():void {
            if (bar !== _loadingBar) return;
            if (--remaining == 0) bar.finish();
            else bar.updateProgress(int(100 * (active.length - remaining) / active.length));
        }
        function preload(url:String):void {
            var cancel:Function = PetLoader.preload(url, ready, function(error:ErrorEvent):void {
                if (bar !== _loadingBar) return;
                frame.start.missingPets[url] = true;
                dispatchEvent(Events.resourceWarning("首发精灵加载失败，使用默认精灵", error));
                ready();
            }, CacheUtils.ACTIVE);
            if (cancel != null) _preloads.push(cancel);
        }
        for each (var url:String in active) preload(url);
        if (!active.length) bar.finish();
        bar.initData(frame.data.left, frame.data.right, frame.start.tips);

        // 候补只预热。换上场时 loadPet 会提高同一下载的优先级。
        for each (url in frame.start.urls) {
            if (!url || seen[url]) continue;
            seen[url] = true;
            var cancel:Function = PetLoader.preload(url, null, backgroundError, CacheUtils.BACKGROUND);
            if (cancel != null) _preloads.push(cancel);
        }
    }

    private function backgroundError(e:ErrorEvent):void {
        dispatchEvent(Events.resourceWarning("候补精灵预加载失败", e));
    }

    public function cancelStart():void {
        removeLoadingBar();
        for each (var cancel:Function in _preloads) cancel();
        _preloads.length = 0;
    }

    public function playEnd(side:int, cb:Function):void {
        var sprite:Sprite = new Sprite();

        var coverUI:UI_ScreenCover = new UI_ScreenCover();
        coverUI.cacheAsBitmap = true;
        sprite.addChild(coverUI);

        var shadow:Shape = new Shape();
        shadow.graphics.beginFill(0, 0.8);
        shadow.graphics.drawRect(0, 0, 1200, 660);
        shadow.graphics.endFill();
        sprite.addChild(shadow);

        var fighterRevenuePanel:FighterRevenuePanel = new FighterRevenuePanel;
        fighterRevenuePanel.initData(side);
        sprite.addChild(fighterRevenuePanel);

        addChild(sprite);
        Utils.once(fighterRevenuePanel, Event.CLOSE, function ():void {
            DisplayObjectUtil.removeFromParent(sprite);
            cb();
        });
    }

    private function removeLoadingBar():void {
        if (_loadingBar) {
            var bar:ArenaLoadingBar = _loadingBar;
            _loadingBar = null;
            bar.dispose();
        }
    }
}
}
