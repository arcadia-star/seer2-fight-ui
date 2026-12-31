package ui {
import battle.skin.*;

public class UI_PetTypeIcon_N {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_PetTypeIcon_1, UI_PetTypeIcon_1, UI_PetTypeIcon_2, UI_PetTypeIcon_3,
        UI_PetTypeIcon_4, UI_PetTypeIcon_5, UI_PetTypeIcon_6, UI_PetTypeIcon_7,
        UI_PetTypeIcon_8, UI_PetTypeIcon_9, UI_PetTypeIcon_10, UI_PetTypeIcon_11,
        UI_PetTypeIcon_12, UI_PetTypeIcon_13, UI_PetTypeIcon_14, UI_PetTypeIcon_15,
        UI_PetTypeIcon_16, UI_PetTypeIcon_17, UI_PetTypeIcon_18, UI_PetTypeIcon_19,
        UI_PetTypeIcon_20, UI_PetTypeIcon_21, UI_PetTypeIcon_22, UI_PetTypeIcon_23
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
