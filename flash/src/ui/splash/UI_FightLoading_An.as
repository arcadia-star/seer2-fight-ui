package ui.splash {
import flash.display.MovieClip;
import flash.events.Event;

[Embed(source="/_assets/assets.swf", symbol="UI_FightLoading_An")]
public dynamic class UI_FightLoading_An extends MovieClip {

    public var leftFighterFrame:MovieClip;
    public var rightFighterFrame:MovieClip;

    public function UI_FightLoading_An() {
        super();
        addFrameScript(24, this.frame25, 39, this.frame40, 79, this.frame80, 80, this.frame81);
    }

    internal function frame25():* {
        dispatchEvent(new Event("display", true));
    }

    internal function frame40():* {
        stop();
    }

    internal function frame80():* {
        dispatchEvent(new Event("end", true));
    }

    internal function frame81():* {
        stop();
    }
}
}
