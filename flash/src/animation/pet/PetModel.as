package animation.pet {
import animation.ext.ImgPet;
import animation.ext.S1Pet;

import flash.display.Bitmap;
import flash.display.DisplayObject;
import flash.display.MovieClip;

import ui.PetFallback;

// 模型跟随精灵换位，坐标和层级留在 FightPet 上。
public class PetModel {
    public var url:String;
    public var clip:MovieClip;
    public var player:PetActionPlayer;

    public static function fromAsset(url:String, asset:DisplayObject, s1:Boolean):PetModel {
        if (asset is Bitmap) return new PetModel(url, new ImgPet(Bitmap(asset)));
        if (!(asset is MovieClip)) return missing(url);
        var clip:MovieClip = MovieClip(asset);
        return new PetModel(url, s1 ? new S1Pet(clip) : clip);
    }

    public static function missing(url:String):PetModel {
        return new PetModel(url, new PetFallback());
    }

    public function PetModel(url:String, clip:MovieClip, timeDriven:Boolean = false) {
        this.url = url;
        this.clip = clip;
        player = new PetActionPlayer(clip, timeDriven);
    }
}
}
