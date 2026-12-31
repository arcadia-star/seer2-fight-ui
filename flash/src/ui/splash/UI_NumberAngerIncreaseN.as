package ui.splash {
import battle.skin.*;

public class UI_NumberAngerIncreaseN {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_NumberAngerIncrease0, UI_NumberAngerIncrease1, UI_NumberAngerIncrease2, UI_NumberAngerIncrease3,
        UI_NumberAngerIncrease4, UI_NumberAngerIncrease5, UI_NumberAngerIncrease6, UI_NumberAngerIncrease7,
        UI_NumberAngerIncrease8, UI_NumberAngerIncrease9
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
