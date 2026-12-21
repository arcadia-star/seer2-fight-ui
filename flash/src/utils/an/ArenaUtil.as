package utils.an {

import flash.display.DisplayObject;

import utils.an.vibration.HorizontalDrifting;

public class ArenaUtil {

    private static var horizontalDrifting:HorizontalDrifting;

    public static const UNCHECK_ANGER_SKILLS:Array = [10494, 10498, 10503];


    public function ArenaUtil() {
        super();
    }

    public static function startDrift(param1:int, param2:DisplayObject):void {
        if (horizontalDrifting == null) {
            horizontalDrifting = new HorizontalDrifting();
        }
        horizontalDrifting.drift(param1, param2);
    }
}
}
