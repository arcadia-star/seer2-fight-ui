package animation.pet {
import flash.display.MovieClip;

// 模型跟随精灵换位，坐标和层级留在 FightPet 上。
public class PetModel {
    public var url:String;
    public var clip:MovieClip;
    public var player:PetActionPlayer;

    public function PetModel(url:String, clip:MovieClip, timeDriven:Boolean = false) {
        this.url = url;
        this.clip = clip;
        player = new PetActionPlayer(clip, timeDriven);
    }
}
}
