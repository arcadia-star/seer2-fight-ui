package ui {
import battle.skin.*;
import ui.status.UI_WeatherIconN;
import utils.CacheUtils;

public class Resource {
    public static function init():void {
        const clazz:Object = CacheUtils.embedded;
        clazz["UI_ext_sex0"] = UI_ext_sex0;
        clazz["UI_ext_sex1"] = UI_ext_sex1;
        clazz["UI_ext_sex2"] = UI_ext_sex2;
        clazz["UI_ext_feature0"] = UI_ext_feature0;
        clazz["UI_ext_emblem1"] = UI_ext_emblem1;
        clazz["UI_ext_emblem2"] = UI_ext_emblem2;
        clazz["UI_ext_fetter0"] = UI_ext_fetter0;
        clazz["UI_ext_morph0"] = UI_ext_morph0;
        for (var i:int = 0; i <= 23; i++) {
            clazz["UI_PetTypeIcon_" + i] = UI_PetTypeIcon_N.find(i);
        }
        for (i = 1; i <= 24; i++) {
            clazz["UI_WeatherIcon" + i] = UI_WeatherIconN.find(i);
        }
        clazz.UI_FightFighterTraitIncrease_Atk = UI_FightFighterTraitIncrease_Atk;
        clazz.UI_FightFighterTraitIncrease_Defense = UI_FightFighterTraitIncrease_Defense;
        clazz.UI_FightFighterTraitIncrease_SpecialAtk = UI_FightFighterTraitIncrease_SpecialAtk;
        clazz.UI_FightFighterTraitIncrease_SpecialDefense = UI_FightFighterTraitIncrease_SpecialDefense;
        clazz.UI_FightFighterTraitIncrease_Speed = UI_FightFighterTraitIncrease_Speed;
        clazz.UI_FightFighterTraitDecrease_Atk = UI_FightFighterTraitDecrease_Atk;
        clazz.UI_FightFighterTraitDecrease_Defense = UI_FightFighterTraitDecrease_Defense;
        clazz.UI_FightFighterTraitDecrease_SpecialAtk = UI_FightFighterTraitDecrease_SpecialAtk;
        clazz.UI_FightFighterTraitDecrease_SpecialDefense = UI_FightFighterTraitDecrease_SpecialDefense;
        clazz.UI_FightFighterTraitDecrease_Speed = UI_FightFighterTraitDecrease_Speed;
    }
}
}
