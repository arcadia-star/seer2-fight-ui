package ui.number {
import battle.skin.*;

public class UI_NumberItemN {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_NumberItem0, UI_NumberItem1, UI_NumberItem2, UI_NumberItem3,
        UI_NumberItem4, UI_NumberItem5, UI_NumberItem6, UI_NumberItem7,
        UI_NumberItem8, UI_NumberItem9
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
