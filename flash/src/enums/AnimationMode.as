package enums {
public class AnimationMode {

    public static const DEFAULT:int = 0;

    public static const TIME:int = 1;

    public static const FRAME:int = 2;

    // FlashVars arrive as strings; JSON and ExternalInterface use numbers.
    public static function from(value:*):int {
        if (value === TIME || value === String(TIME)) return TIME;
        if (value === FRAME || value === String(FRAME)) return FRAME;
        return DEFAULT;
    }

    public static function isTime(mode:int):Boolean {
        return mode === TIME;
    }
}
}
