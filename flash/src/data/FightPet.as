package data {
import data.location.FighterLocation;

import animation.pet.PetModel;
import flash.display.Sprite;

public class FightPet {
    public var side:int;
    public var position:int;
    public const slot:Sprite = new Sprite();

    public var x:Number;
    public var y:Number;
    public var scaleX:Number;
    public var scaleY:Number;

    public var model:PetModel;

    public static function build(side:int, position:int):FightPet {
        var fighter:FightPet = new FightPet();
        fighter.side = side;
        fighter.position = position;
        var location:FighterLocation = FighterLocation.build(side, position);
        fighter.x = location.targetX;
        fighter.y = location.targetY;
        fighter.scaleX = location.targetScaleX;
        fighter.scaleY = location.targetScaleY;
        return fighter;
    }
}
}
