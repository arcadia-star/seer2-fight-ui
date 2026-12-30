package animation.ext {
import enums.FighterActionType;
import flash.display.DisplayObject;
import flash.display.MovieClip;
import flash.display.Sprite;
import flash.geom.Rectangle;

// UI_ImgPet0 is already embedded in the project: flash-assets/src/_assets/img-pet0.swf
// (effect-only action clips with an original shadow). No new external assets are bundled.
// Keep this visual timeline separate from the bitmap and the battle hit/completion callbacks.
public class ImgPetEffects extends Sprite {
    [Embed(source="/_assets/assets.swf", symbol="UI_ImgPet0")]
    private static var EffectTimeline:Class;

    private var timeline:MovieClip;
    private var action:MovieClip;
    private var sourceHit:int;
    private var attack:Boolean;
    private var arrival:Number;
    private var enabled:Boolean;
    private var suppressImpact:Boolean;

    public function begin(label:String, impact:Number):void {
        clear();
        arrival = impact;
        attack = FighterActionType.atk().indexOf(label) >= 0;
        switch (label) {
            case FighterActionType.ATK_PHY: sourceHit = 39; break;
            case FighterActionType.ATK_BUF: sourceHit = 22; break;
            case FighterActionType.ATK_SPE: sourceHit = 58; break;
            case FighterActionType.ATK_POW:
            case FighterActionType.INTERCOURSE:
                label = FighterActionType.ATK_POW; sourceHit = 123; break;
            case FighterActionType.UNDER_ATK:
            case FighterActionType.UNDER_ULTRA:
            case FighterActionType.MISS: sourceHit = 0; break;
            default: return;
        }
        timeline = new EffectTimeline();
        addChild(timeline);
        timeline.gotoAndStop(label);
        enabled = true;
    }

    public function configure(impact:Number, useDefault:Boolean, miss:Boolean):void {
        arrival = impact;
        suppressImpact = miss && attack;
        // A battle-provided effectUrl is authoritative; preserve body action only.
        if (attack && !useDefault) clear();
    }

    public function seek(progress:Number):void {
        if (!enabled || !timeline) return;
        if (!action) {
            if (!timeline.numChildren) return;
            action = timeline.getChildAt(0) as MovieClip;
            if (!action) return;
        }
        var total:int = action.totalFrames;
        var frame:int;
        if (attack && sourceHit > 0 && sourceHit <= total) {
            // The old asset's frame numbers come from PetFallback.hitFrame.
            // Remap this visual key to the existing first damage point; do not drive damage from it.
            if (suppressImpact && progress >= arrival) {
                timeline.visible = false;
                return;
            }
            if (progress <= arrival) {
                frame = 1 + Math.round((sourceHit - 1) * progress / Math.max(.001, arrival));
            } else {
                frame = sourceHit + Math.round((total - sourceHit) * (progress-arrival) / Math.max(.001, 1-arrival));
            }
        } else {
            frame = 1 + Math.round((total-1) * progress);
        }
        timeline.visible = true;
        action.gotoAndStop(Math.max(1, Math.min(total, frame)));
        // The source has a pre-existing ground shadow at depth 1. Retain the bitmap's
        // own shadow and hide only that flat narrow source item when it is present.
        if (action.numChildren) {
            var first:DisplayObject = action.getChildAt(0);
            var bounds:Rectangle = first.getBounds(this);
            if (bounds.width > 95 && bounds.width < 270 && bounds.height > 0 &&
                bounds.height < 50 && bounds.width / bounds.height > 4 && bounds.y > 285) {
                first.visible = false;
            }
        }
    }

    public function clear():void {
        enabled = false;
        suppressImpact = false;
        if (timeline) {
            stopTree(timeline);
            if (timeline.parent === this) removeChild(timeline);
        }
        timeline = null;
        action = null;
    }

    private static function stopTree(clip:MovieClip):void {
        clip.stop();
        for (var i:int=0; i<clip.numChildren; i++) {
            var child:MovieClip = clip.getChildAt(i) as MovieClip;
            if (child) stopTree(child);
        }
    }
}
}
