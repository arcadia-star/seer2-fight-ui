package ui.number {
import battle.skin.*;

public class UI_NumberPetLevelN {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_NumberPetLevel0, UI_NumberPetLevel1, UI_NumberPetLevel2, UI_NumberPetLevel3,
        UI_NumberPetLevel4, UI_NumberPetLevel5, UI_NumberPetLevel6, UI_NumberPetLevel7,
        UI_NumberPetLevel8, UI_NumberPetLevel9
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
