package ui.number {
import battle.skin.*;

public class UI_NumberAngerN {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_NumberAnger0, UI_NumberAnger1, UI_NumberAnger2, UI_NumberAnger3,
        UI_NumberAnger4, UI_NumberAnger5, UI_NumberAnger6, UI_NumberAnger7,
        UI_NumberAnger8, UI_NumberAnger9
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
