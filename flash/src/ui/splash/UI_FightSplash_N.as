package ui.splash {
import battle.skin.*;

public class UI_FightSplash_N {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_FightSplash0, UI_FightSplash1, UI_FightSplash2, UI_FightSplash3,
        UI_FightSplash4, UI_FightSplash5, UI_FightSplash6, UI_FightSplash7,
        UI_FightSplash8, UI_FightSplash9
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
