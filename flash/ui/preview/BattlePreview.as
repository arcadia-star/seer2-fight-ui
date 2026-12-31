package preview {
import animation.hub.FightControlPanel;
import animation.status.FightStatusPanel;

import data.pet.ArenaData;
import data.pet.PetData;

import flash.display.MovieClip;
import flash.events.Event;
import flash.events.KeyboardEvent;
import flash.ui.Keyboard;

public class BattlePreview extends MovieClip {
    public var normalStatus:MovieClip;
    public var previewSPTStatus:MovieClip;
    public var previewDoubleStatus:MovieClip;
    public var previewDouble2v1Status:MovieClip;
    public var previewYuCunStatus:MovieClip;
    public var ui:MovieClip;

    private var arena:ArenaData;
    private var status:FightStatusPanel;

    public function BattlePreview() {
        stop();
        addEventListener(Event.EXIT_FRAME, showLayout);
        if (stage) listen(null);
        else addEventListener(Event.ADDED_TO_STAGE, listen);
    }

    private function listen(event:Event):void {
        removeEventListener(Event.ADDED_TO_STAGE, listen);
        stage.addEventListener(KeyboardEvent.KEY_DOWN, onKey);
    }

    private function pet(id:int, position:int):Object {
        return {
            pid: id, name: "精灵 " + id, level: 100, position: position, alive: 1,
            hp: 800, maxHp: 800, anger: 25, maxAnger: 100,
            petIcon: "internal://UI_WeatherIcon" + id,
            typeIcon: "internal://UI_PetTypeIcon_" + id,
            skills: [{
                id: 1, name: "示例技能", category: "物理", enable: true,
                typeIcon: "internal://UI_PetTypeIcon_1", power: 80, anger: 10
            }]
        };
    }

    // 等舞台子元件完成构造，再向新布局填充数据。
    private function showLayout(event:Event):void {
        removeEventListener(Event.EXIT_FRAME, showLayout);
        var left:Array = [pet(1, 1)];
        var right:Array = [pet(2, 1)];
        if (currentFrame == 3 || currentFrame == 4) left.push(pet(3, 2));
        if (currentFrame == 3) right.push(pet(4, 2));
        arena = ArenaData.from({round: 1, left: {pets: left}, right: {pets: right}});
        var layout:MovieClip = [normalStatus, previewSPTStatus, previewDoubleStatus,
            previewDouble2v1Status, previewYuCunStatus][currentFrame - 1];
        status = FightStatusPanel(layout.getChildByName("statusPanel"));
        status.initData(arena, false);
        var control:FightControlPanel = FightControlPanel(ui.getChildByName("controlPanel"));
        control.initData(arena.left, true);
        control.clearLogs();
        control.appendLogs(new <String>["1–5 切换布局，空格切换血量和怒气"]);
    }

    private function onKey(event:KeyboardEvent):void {
        if (event.keyCode >= Keyboard.NUMBER_1 && event.keyCode <= Keyboard.NUMBER_5) {
            gotoAndStop(event.keyCode - Keyboard.NUMBER_1 + 1);
            addEventListener(Event.EXIT_FRAME, showLayout);
        } else if (event.keyCode == Keyboard.SPACE) {
            var master:PetData = arena.left.master;
            master.hp = master.hp == master.maxHp ? 200 : master.maxHp;
            master.anger = master.hp == master.maxHp ? 25 : 100;
            status.initData(arena, true);
        }
    }
}
}
