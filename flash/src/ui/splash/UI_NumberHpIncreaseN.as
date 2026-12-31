package ui.splash {
import battle.skin.*;

public class UI_NumberHpIncreaseN {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_NumberHpIncrease0, UI_NumberHpIncrease1, UI_NumberHpIncrease2, UI_NumberHpIncrease3,
        UI_NumberHpIncrease4, UI_NumberHpIncrease5, UI_NumberHpIncrease6, UI_NumberHpIncrease7,
        UI_NumberHpIncrease8, UI_NumberHpIncrease9
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
