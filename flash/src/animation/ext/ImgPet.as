package animation.ext {
import flash.display.Bitmap;
import ui.PetFallback;
import utils.an.DisplayObjectUtil;

public class ImgPet extends PetFallback {
    [Embed(source="/_assets/assets.swf", symbol="UI_ImgPet0")]
    private static var ImageAction:Class;

    public function ImgPet(img:Bitmap) {
        super(new ImageAction());
        DisplayObjectUtil.setSize(img, 240, 240);
        img.x = 70;
        img.y = 110;
        addChildAt(img, 0);
    }
}
}
