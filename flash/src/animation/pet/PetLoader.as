package animation.pet {
import animation.ext.ImgPet;
import animation.ext.S1Pet;

import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.MovieClip;

import utils.CacheUtils;

public final class PetLoader {
    private static const S1:String = "ext-s1://";

    private static function source(url:String, priority:int, ready:Function, failed:Function):Function {
        if (url && url.indexOf(S1) == 0) url = url.slice(S1.length);
        return CacheUtils.source(url, "pet", priority, ready, failed);
    }

    public static function preload(url:String, ready:Function, failed:Function, priority:int):Function {
        return source(url, priority, function(value:*):void {
            if (ready != null) ready();
        }, failed);
    }

    public static function load(url:String, ready:Function, failed:Function):Function {
        return source(url, CacheUtils.ACTIVE, function(value:*):void {
            if (value is BitmapData) {
                ready(new ImgPet(new Bitmap(value.clone())));
            } else {
                var model:Class = value;
                var pet:MovieClip = new model();
                ready(url.indexOf(S1) == 0 ? new S1Pet(pet) : pet);
            }
        }, failed);
    }
}
}
