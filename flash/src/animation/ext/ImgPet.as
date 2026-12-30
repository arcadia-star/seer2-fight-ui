package animation.ext {
import animation.pet.PetActionPlayer;
import enums.FighterActionType;
import flash.display.Bitmap;
import flash.display.MovieClip;
import flash.display.Shape;
import flash.display.Sprite;
import flash.events.Event;
import flash.geom.ColorTransform;
import flash.geom.Rectangle;
import flash.utils.getTimer;

// 外部图片没有原生时间轴，直接驱动位图本体（锚点在脚底中心）并叠加可选特效。
public class ImgPet extends MovieClip {
    private static const ROOT_X:Number = 180;
    private static const ROOT_Y:Number = 350;
    private static const MAX_SIZE:Number = 240;
    private static const IDLE_PERIOD_MS:Number = 1600;

    private static const LABELS:Array = [
        FighterActionType.IDLE,
        FighterActionType.ATK_PHY,
        FighterActionType.ATK_SPE,
        FighterActionType.ATK_BUF,
        FighterActionType.ATK_POW,
        FighterActionType.INTERCOURSE,
        FighterActionType.UNDER_ATK,
        FighterActionType.UNDER_ULTRA,
        FighterActionType.MISS,
        FighterActionType.WIN,
        FighterActionType.DEAD,
        FighterActionType.ABOUT_TO_DIE,
        FighterActionType.PRESENT,
        FighterActionType.BLANK
    ];

    // 关键帧格式：[t, x, y, scaleX, scaleY, rotation, alpha, whiteFlash]
    private static const NEUTRAL:Array = [0, 0, 0, 1, 1, 0, 1, 0];
    private static const PHYSICAL:Array = [
        NEUTRAL,
        [0.23, -25, 0, 0.94, 1.06, -7, 1, 0],
        [0.46, 108, -26, 1.10, 0.94, 10, 1, 16],
        [0.62, 73, -8, 1.02, 0.98, 4, 1, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const SPECIAL:Array = [
        NEUTRAL,
        [0.24, -34, -24, 0.94, 1.10, -10, 1, 0],
        [0.45, 28, -32, 1.13, 1.06, 8, 1, 35],
        [0.63, -17, -14, 0.98, 1.02, -5, 1, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const BUFF:Array = [
        NEUTRAL,
        [0.25, 0, -24, 0.97, 1.07, -3, 1, 5],
        [0.52, 0, -42, 1.06, 1.06, 3, 1, 22],
        [0.78, 0, -16, 1.02, 1.01, 0, 1, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const POWER:Array = [
        NEUTRAL,
        [0.20, -35, -15, 0.92, 1.09, -9, 1, 0],
        [0.39, -10, -48, 1.09, 1.12, -4, 1, 15],
        [0.55, 126, -48, 1.14, 1.02, 13, 1, 45],
        [0.72, 82, -22, 1.05, 1.02, 5, 1, 8],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const HURT:Array = [
        NEUTRAL,
        [0.23, -35, -7, 1.10, 0.90, -8, 0.90, 95],
        [0.53, -16, 0, 0.98, 1.04, 4, 1, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const CRITICAL:Array = [
        NEUTRAL,
        [0.20, -68, -16, 1.14, 0.86, -16, 0.85, 120],
        [0.42, -42, -9, 0.93, 1.06, 9, 1, 15],
        [0.66, -20, -4, 1.05, 0.95, -4, 1, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const MISS:Array = [
        NEUTRAL,
        [0.31, -80, -19, 0.96, 1.06, -12, 0.60, 0],
        [0.59, -53, -12, 1, 1, -7, 0.76, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const WIN:Array = [
        NEUTRAL,
        [0.24, 0, -37, 1.04, 1.04, -5, 1, 0],
        [0.42, 0, 0, 1.08, 0.92, 0, 1, 0],
        [0.65, 0, -28, 1.03, 1.06, 5, 1, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];
    private static const DEAD:Array = [
        NEUTRAL,
        [0.25, -12, 0, 1.04, 0.90, -10, 0.96, 10],
        [0.60, -38, 9, 1.10, 0.70, -29, 0.58, 0],
        [1, -45, 12, 1.04, 0.58, -34, 0.18, 0]
    ];
    private static const TIRING:Array = [
        NEUTRAL,
        [0.45, 0, 5, 1.06, 0.89, -4, 0.86, 0],
        [1, 0, 4, 1.04, 0.88, -3, 0.88, 0]
    ];
    private static const PRESENT:Array = [
        [0, -100, -25, 0.90, 0.92, -8, 0, 0],
        [0.48, 17, -23, 1.04, 1.05, 4, 1, 0],
        [0.76, 0, 0, 1.08, 0.94, 0, 1, 0],
        [1, 0, 0, 1, 1, 0, 1, 0]
    ];

    private const body:Sprite = new Sprite();
    private const shadow:Shape = new Shape();
    private const effects:ImgPetEffects = new ImgPetEffects();
    private const tint:ColorTransform = new ColorTransform();

    private var labelNow:String = FighterActionType.IDLE;
    private var _timeDriven:Boolean;
    private var activeTime:Boolean;
    private var holdLast:Boolean;
    private var playing:Boolean;
    private var idling:Boolean;
    private var hasTint:Boolean;

    private var keys:Array;
    private var actionFrames:int = 1;
    private var actionFrame:int = 1;
    private var startedAt:int;
    private var generation:uint;
    private var doneCallback:Function;
    private var progressCallback:Function;
    private var hitSent:Boolean;
    private var lastImpact:int = -100;

    private var idlePhaseMs:Number = 0;
    private var idleAnchorAt:int;

    private var pendingAttack:Boolean;
    private var pendingHits:Array;
    private var pendingDefaultEffect:Boolean = true;
    private var pendingMiss:Boolean;

    public function ImgPet(img:Bitmap) {
        // 用非透明像素边界确定缩放与脚底中心锚点，避免透明留白拉小精灵或浮空。
        var opaque:Rectangle = img.bitmapData.getColorBoundsRect(0xff000000, 0, false);
        if (opaque.isEmpty()) opaque = new Rectangle(0, 0, img.bitmapData.width, img.bitmapData.height);
        var fit:Number = Math.min(MAX_SIZE / opaque.width, MAX_SIZE / opaque.height);
        img.smoothing = true;
        img.scaleX = img.scaleY = fit;
        img.x = -(opaque.x + opaque.width * 0.5) * fit;
        img.y = -(opaque.y + opaque.height) * fit;

        var artworkWidth:Number = opaque.width * fit;
        body.name = "imageBody";
        body.addChild(img);

        shadow.graphics.beginFill(0x000000, 0.38);
        shadow.graphics.drawEllipse(-artworkWidth * 0.34, -10, artworkWidth * 0.68, 20);
        shadow.graphics.endFill();

        addChild(shadow);
        addChild(body);
        addChild(effects);

        addEventListener(Event.ADDED_TO_STAGE, onAddedToStage);
        addEventListener(Event.REMOVED_FROM_STAGE, onRemovedFromStage);
        applyNeutral();
        beginIdle();
    }

    public function get timeDriven():Boolean {
        return _timeDriven;
    }

    public function set timeDriven(value:Boolean):void {
        if (_timeDriven === value) return;
        if (idling && _timeDriven) {
            idlePhaseMs = currentIdlePhaseMs();
        }
        _timeDriven = value;
        if (idling && value) {
            idleAnchorAt = getTimer();
        }
    }

    override public function get currentLabels():Array {
        var result:Array = [];
        for each (var name:String in LABELS) result.push({name: name});
        return result;
    }

    override public function get currentFrameLabel():String {
        return labelNow;
    }

    override public function gotoAndStop(frame:Object, scene:String = null):void {
        setPose(String(frame));
    }

    public function setPose(label:String):void {
        if (!label) return;
        if (LABELS.indexOf(label) < 0) label = FighterActionType.IDLE;
        var hold:Boolean = FighterActionType.stopAtLastFrame().indexOf(label) >= 0;
        if (hold && labelNow === label) return;
        if (label === FighterActionType.IDLE && idling && labelNow === label) return;

        if (label === FighterActionType.IDLE) {
            cancelAction();
            beginIdle();
        } else if (label === FighterActionType.BLANK) {
            cancelAction();
            labelNow = label;
            body.visible = shadow.visible = false;
        } else {
            playAction(label, null, null, hold);
        }
    }

    // 在 play 之前配置本次攻击的特效选项，避免先创建再销毁默认特效。
    public function prepareAttack(points:Array, useDefaultEffect:Boolean, miss:Boolean):void {
        pendingAttack = true;
        pendingHits = points;
        pendingDefaultEffect = useDefaultEffect;
        pendingMiss = miss;
    }

    public function playAction(label:String, done:Function, progress:Function = null,
                               hold:Boolean = false):void {
        var useAttackCfg:Boolean = pendingAttack;
        var attackHits:Array = pendingHits;
        var useDefaultEffect:Boolean = useAttackCfg ? pendingDefaultEffect : true;
        var attackMiss:Boolean = useAttackCfg ? pendingMiss : false;

        cancelAction();
        labelNow = LABELS.indexOf(label) >= 0 ? label : FighterActionType.IDLE;
        doneCallback = done;
        progressCallback = progress;
        holdLast = hold;
        activeTime = _timeDriven;
        hitSent = false;
        lastImpact = -100;

        configureAction();

        var isAtk:Boolean = isAttack();
        if (!isAtk || useDefaultEffect) {
            var firstHit:int = (isAtk && attackHits && attackHits.length > 0 && attackHits[0].frame > 0)
                ? mappedHitFrame(attackHits, 0)
                : frameFor(impactFraction());
            var impactProgress:Number = (firstHit - 1) / Math.max(1, actionFrames - 1);
            effects.begin(labelNow, impactProgress, attackMiss);
        }

        actionFrame = 1;
        startedAt = getTimer();
        playing = true;
        if (stage) addEventListener(Event.ENTER_FRAME, tickAction);
        updateAction();
    }

    // 静态图没有模型帧表，将显式多打击点的相对间距映射到合理的命中窗口内。
    public function mappedHitFrame(points:Array, index:int):int {
        var impact:Number = impactFraction();
        if (points.length <= 1) return frameFor(impact);
        var windowStart:Number = Math.max(0.20, impact - 0.12);
        var windowEnd:Number = Math.min(0.85, impact + 0.18);
        var first:Number = Number(points[0].frame);
        var last:Number = Number(points[points.length - 1].frame);
        var ratio:Number = (Number(points[index].frame) - first) / Math.max(1, last - first);
        return frameFor(windowStart + (windowEnd - windowStart) * Math.max(0, Math.min(1, ratio)));
    }

    public function pulseImpact():void {
        if (playing) lastImpact = actionFrame;
    }

    public function cancelAction():void {
        ++generation;
        removeEventListener(Event.ENTER_FRAME, tickAction);
        removeEventListener(Event.ENTER_FRAME, tickIdle);
        playing = false;
        idling = false;
        holdLast = false;
        activeTime = false;
        doneCallback = null;
        progressCallback = null;
        lastImpact = -100;
        clearPendingAttack();
        effects.clear();
        applyNeutral();
        labelNow = FighterActionType.IDLE;
    }

    private function clearPendingAttack():void {
        pendingAttack = false;
        pendingHits = null;
        pendingDefaultEffect = true;
        pendingMiss = false;
    }

    private function configureAction():void {
        keys = [NEUTRAL, [1, 0, 0, 1, 1, 0, 1, 0]];
        actionFrames = 2;
        switch (labelNow) {
            case FighterActionType.ATK_PHY:
                keys = PHYSICAL;
                actionFrames = 18;
                break;
            case FighterActionType.ATK_SPE:
                keys = SPECIAL;
                actionFrames = 22;
                break;
            case FighterActionType.ATK_BUF:
                keys = BUFF;
                actionFrames = 16;
                break;
            case FighterActionType.ATK_POW:
            case FighterActionType.INTERCOURSE:
                keys = POWER;
                actionFrames = 40;
                break;
            case FighterActionType.UNDER_ATK:
                keys = HURT;
                actionFrames = 9;
                break;
            case FighterActionType.UNDER_ULTRA:
                keys = CRITICAL;
                actionFrames = 14;
                break;
            case FighterActionType.MISS:
                keys = MISS;
                actionFrames = 11;
                break;
            case FighterActionType.WIN:
                keys = WIN;
                actionFrames = 28;
                break;
            case FighterActionType.DEAD:
                keys = DEAD;
                actionFrames = 25;
                break;
            case FighterActionType.ABOUT_TO_DIE:
                keys = TIRING;
                actionFrames = 20;
                break;
            case FighterActionType.PRESENT:
                keys = PRESENT;
                actionFrames = 18;
                break;
            case FighterActionType.BLANK:
                keys = [[0, 0, 0, 1, 1, 0, 0, 0], [1, 0, 0, 1, 1, 0, 0, 0]];
                actionFrames = 2;
                break;
        }
    }

    private function isAttack():Boolean {
        return FighterActionType.atk().indexOf(labelNow) >= 0;
    }

    private function impactFraction():Number {
        switch (labelNow) {
            case FighterActionType.ATK_PHY: return 0.46;
            case FighterActionType.ATK_SPE: return 0.51;
            case FighterActionType.ATK_BUF: return 0.52;
            case FighterActionType.ATK_POW:
            case FighterActionType.INTERCOURSE: return 0.55;
        }
        return 0.5;
    }

    private function frameFor(t:Number):int {
        return Math.max(1, Math.min(actionFrames, 1 + Math.round((actionFrames - 1) * t)));
    }

    private function tickAction(event:Event):void {
        if (!playing) return;
        var version:uint = generation;

        if (activeTime) {
            var now:int = getTimer();
            var elapsed:int = now - startedAt;
            if (elapsed < 0) {
                startedAt = now;
                elapsed = 0;
            }
            var target:int = 1 + int(elapsed / PetActionPlayer.FRAME_MS);
            if (target > actionFrames) target = actionFrames;
            if (target > actionFrame) {
                actionFrame = target;
                updateAction();
                if (version !== generation || !playing) return;
            }
            var finished:Boolean = holdLast
                ? actionFrame >= actionFrames
                : elapsed >= actionFrames * PetActionPlayer.FRAME_MS;
            if (finished) finishAction();
            return;
        }

        if (actionFrame < actionFrames) {
            ++actionFrame;
            updateAction();
            if (version !== generation || !playing) return;
        }
        if (actionFrame >= actionFrames) finishAction();
    }

    private function updateAction():void {
        if (!playing) return;
        var version:uint = generation;
        var t:Number = (actionFrame - 1) / Math.max(1, actionFrames - 1);
        applyInterpolatedPose(t);
        effects.seek(t);

        if (!hitSent && isAttack() && actionFrame >= frameFor(impactFraction())) {
            hitSent = true;
            dispatchEvent(new Event("hit"));
            if (version !== generation || !playing) return;
        }
        if (progressCallback != null) {
            progressCallback(actionFrame, actionFrames);
        }
    }

    private function finishAction():void {
        removeEventListener(Event.ENTER_FRAME, tickAction);
        playing = false;
        var done:Function = doneCallback;
        doneCallback = null;
        progressCallback = null;
        effects.clear();
        if (done != null) done();
    }

    private function applyInterpolatedPose(t:Number):void {
        var i:int = 0;
        while (i + 1 < keys.length - 1 && t > Number(keys[i + 1][0])) ++i;
        var a:Array = keys[i];
        var b:Array = keys[Math.min(i + 1, keys.length - 1)];
        var span:Number = Math.max(0.00001, Number(b[0]) - Number(a[0]));
        var u:Number = Math.max(0, Math.min(1, (t - Number(a[0])) / span));
        u = u * u * (3 - 2 * u);

        var px:Number = Number(a[1]) + (Number(b[1]) - Number(a[1])) * u;
        var py:Number = Number(a[2]) + (Number(b[2]) - Number(a[2])) * u;
        var sx:Number = Number(a[3]) + (Number(b[3]) - Number(a[3])) * u;
        var sy:Number = Number(a[4]) + (Number(b[4]) - Number(a[4])) * u;
        var rot:Number = Number(a[5]) + (Number(b[5]) - Number(a[5])) * u;
        var alpha:Number = Number(a[6]) + (Number(b[6]) - Number(a[6])) * u;
        var white:Number = Number(a[7]) + (Number(b[7]) - Number(a[7])) * u;
        applyTransform(px, py, sx, sy, rot, alpha, white);
    }

    private function applyNeutral():void {
        applyTransform(0, 0, 1, 1, 0, 1, 0);
    }

    private function applyTransform(px:Number, py:Number, sx:Number, sy:Number,
                                    rot:Number, alpha:Number, white:Number):void {
        var pulse:Number = 0;
        if (playing && lastImpact >= 0 && actionFrame >= lastImpact) {
            pulse = Math.max(0, 1 - (actionFrame - lastImpact) / 4);
        }
        body.x = ROOT_X + px + 5 * pulse;
        body.y = ROOT_Y + py;
        body.scaleX = sx * (1 + 0.025 * pulse);
        body.scaleY = sy * (1 - 0.025 * pulse);
        body.rotation = rot;
        body.alpha = alpha;
        body.visible = alpha > 0;

        if (white > 0 || hasTint) {
            tint.alphaMultiplier = alpha;
            tint.redOffset = tint.greenOffset = tint.blueOffset = white;
            body.transform.colorTransform = tint;
            hasTint = white > 0;
        }

        shadow.x = body.x;
        shadow.y = ROOT_Y;
        shadow.visible = body.visible;
        shadow.alpha = Math.max(0, Math.min(1, 1 + py / 120)) * alpha;
        shadow.scaleX = Math.max(0.65, 1 + py / 180);
    }

    private function beginIdle():void {
        labelNow = FighterActionType.IDLE;
        idling = true;
        idlePhaseMs = 0;
        idleAnchorAt = getTimer();
        applyNeutral();
        if (stage) addEventListener(Event.ENTER_FRAME, tickIdle);
    }

    private function currentIdlePhaseMs():Number {
        if (_timeDriven) {
            var elapsed:int = getTimer() - idleAnchorAt;
            if (elapsed < 0) elapsed = 0;
            return (idlePhaseMs + elapsed) % IDLE_PERIOD_MS;
        }
        return idlePhaseMs;
    }

    private function tickIdle(event:Event):void {
        if (!idling) return;
        if (!_timeDriven) {
            idlePhaseMs = (idlePhaseMs + PetActionPlayer.FRAME_MS) % IDLE_PERIOD_MS;
        }
        var breathing:Number = Math.sin(currentIdlePhaseMs() / IDLE_PERIOD_MS * Math.PI * 2);
        applyTransform(0, -1.8 * breathing, 1 - 0.012 * breathing, 1 + 0.018 * breathing, 0, 1, 0);
    }

    // 2v2 换位会先离台再入台：只暂停/恢复帧监听，不重置死亡或濒死等姿态。
    private function onRemovedFromStage(event:Event):void {
        removeEventListener(Event.ENTER_FRAME, tickAction);
        removeEventListener(Event.ENTER_FRAME, tickIdle);
        if (idling && _timeDriven) {
            idlePhaseMs = currentIdlePhaseMs();
        }
    }

    private function onAddedToStage(event:Event):void {
        if (playing) {
            addEventListener(Event.ENTER_FRAME, tickAction);
        } else if (idling) {
            idleAnchorAt = getTimer();
            addEventListener(Event.ENTER_FRAME, tickIdle);
        }
    }
}
}
