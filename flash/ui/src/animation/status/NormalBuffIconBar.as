package animation.status {
import data.pet.BuffData;
import data.pet.ItemData;
import data.pet.PetData;

import flash.display.MovieClip;
import flash.display.Sprite;

public class NormalBuffIconBar extends MovieClip {
    public var origin:Sprite;
    public var column:Sprite;
    public var row:Sprite;
    public var lineEnd:Sprite;
    public var items:Sprite;
    private var _columnX:Number;
    private var _columnY:Number;
    private var _rowX:Number;
    private var _rowY:Number;
    private var _maxLine:uint;
    private const _icons:Vector.<NormalBuffIcon> = new Vector.<NormalBuffIcon>();

    public function NormalBuffIconBar() {
        _columnX = this.column.x - origin.x;
        _columnY = this.column.y - origin.y;
        _rowX = this.row.x - origin.x;
        _rowY = this.row.y - origin.y;
        _maxLine = int((lineEnd.x - origin.x) / _columnX);
    }

    public function initData(pet:PetData):void {
        var index:int = 0;
        function trait(value:int, name:String, key:String):void {
            if (value == 0) return;
            var url:String = "internal://UI_FightFighterTrait" + (value > 0 ? "Increase_" : "Decrease_") + key;
            var count:int = Math.abs(value);
            slot(index++).initData(url, name + (value > 0 ? "强化" : "弱化") + "[" + count + "]", count, 1);
        }

        trait(pet.atk, "物攻", "Atk");
        trait(pet.def, "物防", "Defense");
        trait(pet.spa, "特攻", "SpecialAtk");
        trait(pet.spd, "特防", "SpecialDefense");
        trait(pet.spe, "速度", "Speed");
        for each (var item:ItemData in pet.items) {
            slot(index++).initData(item.icon, item.tips, item.count);
        }
        for each (var buff:BuffData in pet.buffs) {
            slot(index++).initData(buff.icon, buff.tips, buff.count);
        }
        while (_icons.length > index) items.removeChild(_icons.pop().view);
    }

    private function slot(index:int):NormalBuffIcon {
        if (index < _icons.length) return _icons[index];
        var icon:NormalBuffIcon = new NormalBuffIcon();
        var col:int = index % _maxLine;
        var rowIndex:int = int(index / _maxLine);
        icon.view.x = origin.x + col * _columnX + rowIndex * _rowX;
        icon.view.y = origin.y + col * _columnY + rowIndex * _rowY;
        _icons.push(icon);
        items.addChild(icon.view);
        return icon;
    }
}
}
