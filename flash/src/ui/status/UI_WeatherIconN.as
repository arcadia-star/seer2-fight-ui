package ui.status {
import battle.skin.*;

public class UI_WeatherIconN {
    private static const symbols:Vector.<Class> = new <Class>[
        UI_WeatherIcon1, UI_WeatherIcon1, UI_WeatherIcon2, UI_WeatherIcon3,
        UI_WeatherIcon4, UI_WeatherIcon5, UI_WeatherIcon6, UI_WeatherIcon7,
        UI_WeatherIcon8, UI_WeatherIcon9, UI_WeatherIcon10, UI_WeatherIcon11,
        UI_WeatherIcon12, UI_WeatherIcon13, UI_WeatherIcon14, UI_WeatherIcon15,
        UI_WeatherIcon16, UI_WeatherIcon17, UI_WeatherIcon18, UI_WeatherIcon1,
        UI_WeatherIcon20, UI_WeatherIcon1, UI_WeatherIcon22, UI_WeatherIcon23,
        UI_WeatherIcon24
    ];

    public static function find(idx:int):Class {
        return idx >= 0 && idx < symbols.length ? symbols[idx] : symbols[0];
    }
}
}
