package animation.pet {
// 原版每40ms一个时间轴帧。帧号从1开始，延迟回调直接追赶目标帧，末帧封顶。
public final class PetActionClock {
    public static const FRAME_INTERVAL_MS:int = 40;

    public static function frameAt(startFrame:int, totalFrames:int, elapsedMs:Number):int {
        return Math.min(totalFrames, startFrame + Math.floor(Math.max(0, elapsedMs) / FRAME_INTERVAL_MS));
    }
}
}
