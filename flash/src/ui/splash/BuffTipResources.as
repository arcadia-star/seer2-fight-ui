package ui.splash {
import battle.skin.*;

public class BuffTipResources {
    private static const tips:Object = {
        1: UI_BuffTip_1,
        2: UI_BuffTip_2,
        3: UI_BuffTip_3,
        5: UI_BuffTip_5,
        6: UI_BuffTip_6,
        7: UI_BuffTip_7,
        8: UI_BuffTip_8,
        9: UI_BuffTip_9,
        12: UI_BuffTip_12
    };

    public static function getTip(buffId:int):Class {
        return tips[buffId];
    }
}
}
