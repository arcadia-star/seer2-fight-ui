package {
import flash.display.Sprite;
import flash.events.Event;

[SWF(width="1200", height="660", frameRate="24")]
public class FlashTestSuite extends Sprite {
    public function FlashTestSuite() {
        addEventListener(Event.ADDED_TO_STAGE, begin);
        if (stage) begin(null);
    }

    private function begin(event:Event):void {
        removeEventListener(Event.ADDED_TO_STAGE, begin);
        var runner:TestRunner = new TestRunner(this);
        DataTests.register(runner);
        PetActionTests.register(runner);
        S1PetTests.register(runner);
        ImgPetTests.register(runner);
        MoveAndFrameTests.register(runner);
        runner.run();
    }
}
}
