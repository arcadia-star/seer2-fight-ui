package ui.number {
import battle.skin.*;

public class UI_NumberHpN {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_NumberHp0, UI_NumberHp1, UI_NumberHp2, UI_NumberHp3,
        UI_NumberHp4, UI_NumberHp5, UI_NumberHp6, UI_NumberHp7,
        UI_NumberHp8, UI_NumberHp9
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
