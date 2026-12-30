package data.pet {
public class FramesData {
    public static const ANIMATION_MODE_FRAME:int = 0;
    public static const ANIMATION_MODE_TIME:int = 1;

    public var uiStyle:int;
    public var globalVolume:int;
    public var mapVolume:int;
    public var animationMode:int;
    public var frames:Vector.<FrameData>;

    public static function from(obj:Object, defaultAnimationMode:int = ANIMATION_MODE_FRAME):FramesData {
        var target:FramesData = new FramesData;
        target.uiStyle = obj.uiStyle;
        target.globalVolume = obj.globalVolume;
        target.mapVolume = obj.mapVolume;
        target.animationMode = parseAnimationMode(obj.animationMode == null ? defaultAnimationMode : obj.animationMode);
        target.frames = transFrame(obj.frames);
        return target;
    }

    // FlashVars use strings; JSON uses numbers. Any other value keeps frame mode.
    public static function parseAnimationMode(value:*):int {
        return value === ANIMATION_MODE_TIME || value === String(ANIMATION_MODE_TIME)
            ? ANIMATION_MODE_TIME : ANIMATION_MODE_FRAME;
    }

    private static function transFrame(array:Array):Vector.<FrameData> {
        var res:Vector.<FrameData> = new Vector.<FrameData>();
        if (!array) {
            return res;
        }
        for (var i:int = 0; i < array.length; i++) {
            res.push(FrameData.from(array[i]));
        }
        return res;
    }

}
}
