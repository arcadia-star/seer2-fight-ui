package animation.ext {
import enums.FighterActionType;
import flash.display.Bitmap;
import flash.display.MovieClip;
import flash.display.Shape;
import flash.display.Sprite;
import flash.events.Event;
import flash.geom.ColorTransform;
import flash.geom.Rectangle;
import flash.utils.getTimer;

// An external bitmap has no native timeline. Keep all animation on the actual bitmap body,
// with one action clock and one completion owner, rather than a hidden fallback SWF.
public class ImgPet extends MovieClip {
    // 图片动作独立使用40ms逻辑帧；不改变原生S1/S2时间轴。
    private static const FRAME_INTERVAL_MS:int = 40;
    private static const ROOT_X:Number = 180;
    private static const ROOT_Y:Number = 350;
    private static const LABELS:Array = [FighterActionType.IDLE, FighterActionType.ATK_PHY,
        FighterActionType.ATK_SPE, FighterActionType.ATK_BUF, FighterActionType.ATK_POW,
        FighterActionType.INTERCOURSE, FighterActionType.UNDER_ATK, FighterActionType.UNDER_ULTRA,
        FighterActionType.MISS, FighterActionType.WIN, FighterActionType.DEAD,
        FighterActionType.ABOUT_TO_DIE, FighterActionType.PRESENT, FighterActionType.BLANK];

    // Keyframe format: t, x, y, scaleX, scaleY, rotation, alpha, additive white flash.
    // All transforms are local to the feet anchor; right-side parent mirroring remains intact.
    private static const NEUTRAL:Array = [0, 0, 0, 1, 1, 0, 1, 0];
    private static const PHYSICAL:Array = [NEUTRAL, [.23,-25,0,.94,1.06,-7,1,0],
        [.46,108,-26,1.10,.94,10,1,16], [.62,73,-8,1.02,.98,4,1,0],
        [1,0,0,1,1,0,1,0]];
    private static const SPECIAL:Array = [NEUTRAL,[.24,-34,-24,.94,1.10,-10,1,0],
        [.45,28,-32,1.13,1.06,8,1,35],[.63,-17,-14,.98,1.02,-5,1,0],[1,0,0,1,1,0,1,0]];
    private static const BUFF:Array = [NEUTRAL,[.25,0,-24,.97,1.07,-3,1,5],
        [.52,0,-42,1.06,1.06,3,1,22],[.78,0,-16,1.02,1.01,0,1,0],[1,0,0,1,1,0,1,0]];
    private static const POWER:Array = [NEUTRAL,[.2,-35,-15,.92,1.09,-9,1,0],
        [.39,-10,-48,1.09,1.12,-4,1,15],[.55,126,-48,1.14,1.02,13,1,45],
        [.72,82,-22,1.05,1.02,5,1,8],[1,0,0,1,1,0,1,0]];
    private static const HURT:Array = [NEUTRAL,[.23,-35,-7,1.1,.9,-8,.9,95],
        [.53,-16,0,.98,1.04,4,1,0],[1,0,0,1,1,0,1,0]];
    private static const CRITICAL:Array = [NEUTRAL,[.20,-68,-16,1.14,.86,-16,.85,120],
        [.42,-42,-9,.93,1.06,9,1,15],[.66,-20,-4,1.05,.95,-4,1,0],[1,0,0,1,1,0,1,0]];
    private static const MISS:Array = [NEUTRAL,[.31,-80,-19,.96,1.06,-12,.60,0],
        [.59,-53,-12,1,1,-7,.76,0],[1,0,0,1,1,0,1,0]];
    private static const WIN:Array = [NEUTRAL,[.24,0,-37,1.04,1.04,-5,1,0],
        [.42,0,0,1.08,.92,0,1,0],[.65,0,-28,1.03,1.06,5,1,0],[1,0,0,1,1,0,1,0]];
    private static const DEAD:Array = [NEUTRAL,[.25,-12,0,1.04,.90,-10,.96,10],
        [.60,-38,9,1.10,.70,-29,.58,0],[1,-45,12,1.04,.58,-34,.18,0]];
    private static const TIRING:Array = [NEUTRAL,[.45,0,5,1.06,.89,-4,.86,0],
        [1,0,4,1.04,.88,-3,.88,0]];
    private static const PRESENT:Array = [[0,-100,-25,.9,.92,-8,0,0],
        [.48,17,-23,1.04,1.05,4,1,0],[.76,0,0,1.08,.94,0,1,0],[1,0,0,1,1,0,1,0]];

    private const body:Sprite = new Sprite();
    private const shadow:Shape = new Shape();
    private const effects:ImgPetEffects = new ImgPetEffects();
    private var labelNow:String = FighterActionType.IDLE;
    private var actionFrames:int = 1;
    private var actionFrame:int = 1;
    private var startedAt:int;
    private var timed:Boolean;
    private var playing:Boolean;
    private var idling:Boolean;
    private var generation:uint;
    private var doneCallback:Function;
    private var progressCallback:Function;
    private var hitSent:Boolean;
    private var lastImpact:int = -100;
    private var idleStarted:int;
    private var keys:Array;
    private var artworkHeight:Number;
    private var artworkWidth:Number;

    public function ImgPet(img:Bitmap) {
        // Transparent margins must not set the fighting scale or ground position.
        var opaque:Rectangle = img.bitmapData.getColorBoundsRect(0xff000000, 0, false);
        if (opaque.isEmpty()) opaque = new Rectangle(0, 0, img.bitmapData.width, img.bitmapData.height);
        var fit:Number = Math.min(240 / opaque.width, 240 / opaque.height);
        img.smoothing = true;
        img.scaleX = img.scaleY = fit;
        img.x = -(opaque.x + opaque.width * .5) * fit;
        img.y = -(opaque.y + opaque.height) * fit;
        artworkWidth = opaque.width * fit;
        artworkHeight = opaque.height * fit;
        body.name = "imageBody";
        body.addChild(img);
        shadow.graphics.beginFill(0x000000, .38);
        shadow.graphics.drawEllipse(-artworkWidth * .34, -10, artworkWidth * .68, 20);
        shadow.graphics.endFill();
        addChild(shadow);
        addChild(body);
        addChild(effects);
        addEventListener(Event.REMOVED_FROM_STAGE, removed);
        addEventListener(Event.ADDED_TO_STAGE, added);
        applyPose(NEUTRAL);
        // Preloaded models can remain detached; no idle tick until actually shown.
        if (stage) beginIdle();
    }

    override public function get currentLabels():Array {
        var result:Array = [];
        for each (var name:String in LABELS) result.push({name:name});
        return result;
    }

    override public function get currentFrameLabel():String { return labelNow; }

    override public function gotoAndStop(frame:Object, scene:String = null):void {
        setImagePose(String(frame));
    }

    public function setImagePose(label:String):void {
        if (!label) return;
        if (LABELS.indexOf(label) < 0) label = FighterActionType.IDLE;
        if (label === labelNow && (idling || (playing && doneCallback == null) ||
            FighterActionType.stopAtLastFrame().indexOf(label) >= 0 && !playing)) return;
        if (label === FighterActionType.IDLE) {
            cancelImageAction();
            beginIdle();
        } else if (label === FighterActionType.BLANK) {
            cancelImageAction();
            labelNow = label;
            body.visible = shadow.visible = false;
        } else {
            playImageAction(label, null, null, false);
        }
    }

    public function playImageAction(label:String, done:Function, progress:Function, useTime:Boolean):void {
        cancelImageAction();
        labelNow = LABELS.indexOf(label) >= 0 ? label : FighterActionType.IDLE;
        doneCallback = done;
        progressCallback = progress;
        timed = useTime;
        hitSent = false;
        lastImpact = -100;
        configureAction();
        effects.begin(labelNow, (frameFor(impactFraction()) - 1) / Math.max(1, actionFrames - 1));
        actionFrame = 1;
        startedAt = getTimer();
        playing = true;
        addEventListener(Event.ENTER_FRAME, tickAction);
        updateAction();
    }

    // Explicit model frames have no 1:1 timeline in a static image. Preserve their relative spacing
    // within a meaningful impact window rather than inheriting PetFallback's unrelated magic frames.
    public function mappedHitFrame(points:Array, index:int):int {
        var impact:Number = impactFraction();
        var windowStart:Number = Math.max(.20, impact - .12);
        var windowEnd:Number = Math.min(.85, impact + .18);
        if (points.length <= 1) return frameFor(impact);
        var first:Number = Number(points[0].frame);
        var last:Number = Number(points[points.length - 1].frame);
        var ratio:Number = (Number(points[index].frame) - first) / Math.max(1, last - first);
        return frameFor(windowStart + (windowEnd - windowStart) * Math.max(0, Math.min(1, ratio)));
    }

    public function configureAttackEffects(points:Array, useDefault:Boolean, miss:Boolean):void {
        if (!playing || !isAttack()) return;
        var hit:int = points && points.length ? mappedHitFrame(points, 0) : frameFor(impactFraction());
        effects.configure((hit-1) / Math.max(1, actionFrames-1), useDefault, miss);
    }

    public function pulseImpact():void {
        if (playing) lastImpact = actionFrame;
    }

    public function cancelImageAction():void {
        generation++;
        removeEventListener(Event.ENTER_FRAME, tickAction);
        removeEventListener(Event.ENTER_FRAME, tickIdle);
        playing = false;
        idling = false;
        doneCallback = null;
        progressCallback = null;
        lastImpact = -100;
        effects.clear();
        applyPose(NEUTRAL);
        labelNow = FighterActionType.IDLE;
    }

    private function configureAction():void {
        keys = [NEUTRAL,[1,0,0,1,1,0,1,0]];
        actionFrames = 2;
        switch (labelNow) {
            case FighterActionType.ATK_PHY: keys=PHYSICAL; actionFrames=18; break;
            case FighterActionType.ATK_SPE: keys=SPECIAL; actionFrames=22; break;
            case FighterActionType.ATK_BUF: keys=BUFF; actionFrames=16; break;
            case FighterActionType.ATK_POW:
            case FighterActionType.INTERCOURSE: keys=POWER; actionFrames=40; break;
            case FighterActionType.UNDER_ATK: keys=HURT; actionFrames=9; break;
            case FighterActionType.UNDER_ULTRA: keys=CRITICAL; actionFrames=14; break;
            case FighterActionType.MISS: keys=MISS; actionFrames=11; break;
            case FighterActionType.WIN: keys=WIN; actionFrames=28; break;
            case FighterActionType.DEAD: keys=DEAD; actionFrames=25; break;
            case FighterActionType.ABOUT_TO_DIE: keys=TIRING; actionFrames=20; break;
            case FighterActionType.PRESENT: keys=PRESENT; actionFrames=18; break;
            case FighterActionType.BLANK: keys=[[0,0,0,1,1,0,0,0],[1,0,0,1,1,0,0,0]]; actionFrames=2; break;
            case FighterActionType.IDLE: actionFrames=2; break;
        }
    }

    private function isAttack():Boolean { return FighterActionType.atk().indexOf(labelNow) >= 0; }
    private function impactFraction():Number {
        switch (labelNow) {
            case FighterActionType.ATK_PHY: return .46;
            case FighterActionType.ATK_SPE: return .51;
            case FighterActionType.ATK_BUF: return .52;
            case FighterActionType.ATK_POW:
            case FighterActionType.INTERCOURSE: return .55;
        }
        return .5;
    }
    private function frameFor(t:Number):int { return Math.max(1, Math.min(actionFrames, 1 + Math.round((actionFrames - 1) * t))); }

    private function tickAction(event:Event):void {
        var target:int = timed ? Math.min(actionFrames, 1 + Math.floor(Math.max(0, getTimer() - startedAt) / FRAME_INTERVAL_MS)) : Math.min(actionFrames, actionFrame + 1);
        if (target <= actionFrame) return;
        actionFrame = target;
        updateAction();
    }

    private function updateAction():void {
        if (!playing) return;
        var version:uint = generation;
        var t:Number = (actionFrame - 1) / Math.max(1, actionFrames - 1);
        applyPose(interpolate(keys, t));
        effects.seek(t);
        // Native-style event remains reliable even if elapsed-time mode skips a frame.
        if (!hitSent && isAttack() && actionFrame >= frameFor(impactFraction())) {
            hitSent = true;
            dispatchEvent(new Event("hit"));
        }
        if (version != generation || !playing) return;
        if (progressCallback != null) progressCallback({currentFrame:actionFrame,totalFrames:actionFrames});
        if (version != generation || !playing || actionFrame < actionFrames) return;
        removeEventListener(Event.ENTER_FRAME, tickAction);
        playing = false;
        var done:Function = doneCallback;
        doneCallback = null;
        progressCallback = null;
        effects.clear();
        if (done != null) done();
    }

    private static function interpolate(points:Array, t:Number):Array {
        var i:int = 0;
        while (i + 1 < points.length - 1 && t > Number(points[i+1][0])) i++;
        var a:Array = points[i];
        var b:Array = points[Math.min(i+1, points.length-1)];
        var u:Number = Math.max(0, Math.min(1, (t-Number(a[0]))/Math.max(.00001,Number(b[0])-Number(a[0]))));
        u = u*u*(3-2*u);
        var result:Array = [t];
        for (var j:int=1;j<8;j++) result.push(Number(a[j]) + (Number(b[j])-Number(a[j])) * u);
        return result;
    }

    private function applyPose(p:Array):void {
        var pulse:Number = Math.max(0, 1 - (actionFrame - lastImpact) / 4);
        if (!playing || lastImpact < 0 || actionFrame < lastImpact) pulse = 0;
        body.x = ROOT_X + p[1] + 5*pulse;
        body.y = ROOT_Y + p[2];
        body.scaleX = p[3] * (1 + .025*pulse);
        body.scaleY = p[4] * (1 - .025*pulse);
        body.rotation = p[5];
        body.alpha = p[6];
        body.visible = p[6] > 0;
        var white:Number = p[7];
        body.transform.colorTransform = new ColorTransform(1,1,1,Number(p[6]),white,white,white,0);
        shadow.x = body.x;
        shadow.y = ROOT_Y;
        shadow.visible = body.visible;
        shadow.alpha = Math.max(0, Math.min(1, 1 + p[2] / 120)) * p[6];
        shadow.scaleX = Math.max(.65, 1 + p[2] / 180);
    }

    private function beginIdle():void {
        labelNow = FighterActionType.IDLE;
        idling = true;
        idleStarted = getTimer();
        applyPose(NEUTRAL);
        addEventListener(Event.ENTER_FRAME, tickIdle);
    }
    private function tickIdle(event:Event):void {
        var breathing:Number = Math.sin((getTimer()-idleStarted)/1600 * Math.PI*2);
        applyPose([0,0,-1.8*breathing,1-.012*breathing,1+.018*breathing,0,1,0]);
    }
    private function removed(event:Event):void { cancelImageAction(); }
    private function added(event:Event):void { if (labelNow === FighterActionType.IDLE && !idling) beginIdle(); }
}
}
