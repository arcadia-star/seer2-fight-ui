package animation.event {
import flash.events.Event;
import flash.events.ErrorEvent;
import flash.events.TextEvent;

public class Events {
    public static const RESOURCE_WARNING:String = "resourceWarning";

    public static function resourceWarning(message:String, error:ErrorEvent):TextEvent {
        trace("[FramePlayer] " + message + " " + error.text);
        return new TextEvent(RESOURCE_WARNING, true, false, message);
    }

    public static const ALERT_END:String = "alertEnd";
    public static const ANIMATION_END:String = "animationEnd";
    public static const BTN_MORPH_CLICK:String = "btnMorphClick";
    public static const BTN_AUTO_CLICK:String = "btnAutoClick";
    public static const BTN_SETTING_CLICK:String = "btnSettingClick";
    public static const FRAME_PLAY_END:String = "framePlayEnd";
    public static const FRAME_PET_ENTER:String = "framePetEnter";
    public static const FRAME_MOVE_HIT:String = "frameMoveHit";

    public static function alertEnd():Event {
        return new Event(Events.ALERT_END);
    }

    public static function animationEnd():Event {
        return new Event(Events.ANIMATION_END);
    }

    public static function btnMorphClick():Event {
        return new Event(Events.BTN_MORPH_CLICK, true);
    }

    public static function btnAutoClick():Event {
        return new Event(Events.BTN_AUTO_CLICK, true);
    }

    public static function btnSettingClick():Event {
        return new Event(Events.BTN_SETTING_CLICK, true);
    }

    public static function framePlayEnd():Event {
        return new Event(Events.FRAME_PLAY_END);
    }

    public static function framePetEnter():Event {
        return new Event(Events.FRAME_PET_ENTER);
    }

    public static function frameMoveHit():Event {
        return new Event(Events.FRAME_MOVE_HIT);
    }
}
}
