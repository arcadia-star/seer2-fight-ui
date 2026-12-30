package animation.ext {
import enums.FighterActionType;
import flash.display.DisplayObject;
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.geom.Rectangle;
import utils.an.DisplayUtil;

// 复用已内嵌的 UI_ImgPet0 动作特效，只同步视觉帧，不参与命中和结束判定。
public class ImgPetEffects extends Sprite {
    [Embed(source="/_assets/assets.swf", symbol="UI_ImgPet0")]
    private static var EffectTimeline:Class;

    private var timeline:MovieClip;
    private var action:MovieClip;
    private var hiddenShadow:DisplayObject;
    private var sourceHit:int;
    private var attack:Boolean;
    private var arrival:Number;
    private var enabled:Boolean;
    private var suppressAfterHit:Boolean;

    public function begin(label:String, impactProgress:Number, suppressImpact:Boolean = false):void {
        clear();
        arrival = impactProgress;
        attack = FighterActionType.atk().indexOf(label) >= 0;
        suppressAfterHit = suppressImpact && attack;

        var clipLabel:String = label;
        switch (label) {
            case FighterActionType.ATK_PHY:
                sourceHit = 39;
                break;
            case FighterActionType.ATK_BUF:
                sourceHit = 22;
                break;
            case FighterActionType.ATK_SPE:
                sourceHit = 58;
                break;
            case FighterActionType.ATK_POW:
            case FighterActionType.INTERCOURSE:
                clipLabel = FighterActionType.ATK_POW;
                sourceHit = 123;
                break;
            case FighterActionType.UNDER_ATK:
            case FighterActionType.UNDER_ULTRA:
            case FighterActionType.MISS:
                sourceHit = 0;
                break;
            default:
                return;
        }

        if (!timeline) timeline = new EffectTimeline();
        if (timeline.parent !== this) addChild(timeline);
        timeline.visible = false;
        timeline.gotoAndStop(clipLabel);
        enabled = true;
    }

    public function seek(progress:Number):void {
        if (!enabled || !timeline) return;
        if (!action) {
            if (!timeline.numChildren) return;
            action = timeline.getChildAt(0) as MovieClip;
            if (!action) return;
            action.stop();
        }
        var total:int = action.totalFrames;
        if (total <= 0) return;

        var frame:int;
        if (attack && sourceHit > 0 && sourceHit <= total) {
            if (suppressAfterHit && progress >= arrival) {
                timeline.visible = false;
                return;
            }
            if (progress <= arrival) {
                frame = 1 + Math.round((sourceHit - 1) * progress / Math.max(0.001, arrival));
            } else {
                frame = sourceHit + Math.round((total - sourceHit) * (progress - arrival) / Math.max(0.001, 1 - arrival));
            }
        } else {
            frame = 1 + Math.round((total - 1) * progress);
        }

        timeline.visible = true;
        action.gotoAndStop(Math.max(1, Math.min(total, frame)));
        hideSourceShadow();
    }

    public function clear():void {
        enabled = false;
        suppressAfterHit = false;
        action = null;
        hiddenShadow = null;
        if (timeline) {
            DisplayUtil.stopAllMovieClip(timeline);
            timeline.visible = false;
            if (timeline.parent === this) removeChild(timeline);
        }
    }

    // 隐藏素材自带的地面扁阴影，保留 ImgPet 跟随动作缩放的阴影。
    private function hideSourceShadow():void {
        if (!action || !action.numChildren) return;
        var first:DisplayObject = action.getChildAt(0);
        if (first === hiddenShadow) {
            first.visible = false;
            return;
        }
        var bounds:Rectangle = first.getBounds(this);
        if (bounds.width > 95 && bounds.width < 270 &&
            bounds.height > 0 && bounds.height < 50 &&
            bounds.width / bounds.height > 4 && bounds.y > 285) {
            hiddenShadow = first;
            first.visible = false;
        }
    }
}
}
