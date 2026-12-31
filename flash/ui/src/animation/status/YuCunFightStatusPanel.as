package animation.status {
import data.pet.ArenaData;

public class YuCunFightStatusPanel extends FightStatusPanel {
    public var petItems:NormalPetItemBar;

    override public function initData(data:ArenaData, smooth:Boolean):void {
        super.initData(data, smooth);
        petItems.initData(data.left.master.ext);
    }
}
}
