package {
import data.pet.ArenaData;
import data.pet.ChangeData;
import data.pet.EndData;
import data.pet.EventData;
import data.pet.FrameData;
import data.pet.FramesData;
import data.pet.MoveData;
import data.pet.PetData;
import enums.FighterActionType;

public class DataTests {
    public static function register(t:TestRunner):void {
        t.addSync("Data/FramesData defaults and animationMode", function ():void {
            t.assertEqual(FramesData.ANIMATION_MODE_FRAME, 0, "FRAME constant");
            t.assertEqual(FramesData.ANIMATION_MODE_TIME, 1, "TIME constant");

            var empty:FramesData = FramesData.from({uiStyle: 1, globalVolume: 80, mapVolume: 60});
            t.assertEqual(empty.uiStyle, 1, "uiStyle");
            t.assertEqual(empty.globalVolume, 80, "globalVolume");
            t.assertEqual(empty.mapVolume, 60, "mapVolume");
            t.assertEqual(empty.animationMode, 0, "missing animationMode defaults to 0");
            t.assertEqual(empty.frames.length, 0, "missing frames defaults to empty vector");

            t.assertEqual(FramesData.from({animationMode: 1}).animationMode, 1, "explicit time mode");
            t.assertEqual(FramesData.from({animationMode: 0}).animationMode, 0, "explicit frame mode");
        });

        t.addSync("Data/MoveData hits parsing, legacy migration, validation, and clone", function ():void {
            var multi:MoveData = MoveData.from({
                side: 1,
                skill: "连击",
                category: "物理",
                critical: 1,
                miss: 0,
                rate: 200,
                soundUrl: "",
                effectUrl: "",
                hits: [
                    {frame: 4, damages: [12, 35]},
                    {frame: 24, damages: [8]}
                ],
                hitTipIds: [101, 102]
            });
            t.assertEqual(multi.hits.length, 2, "two hit points");
            t.assertEqual(multi.totalDamage(), 55, "totalDamage sums all points and combo hits");

            var cloned:MoveData = MoveData.clone(multi);
            multi.hits[0].damages[0] = 999;
            multi.hitTipIds[0] = 888;
            t.assertEqual(cloned.hits[0].damages[0], 12, "clone deep-copies damages");
            t.assertEqual(cloned.hitTipIds[0], 101, "clone deep-copies hitTipIds");

            // 单点原生 hit (frame: 0)
            var nativeHit:MoveData = MoveData.from({
                side: 1, skill: "撞击", category: "物理",
                hits: [{frame: 0, damages: [0]}]
            });
            t.assertEqual(nativeHit.hits[0].frame, 0, "native frame 0 allowed for single point");
            t.assertEqual(nativeHit.totalDamage(), 0, "zero damage allowed (absorb)");

            // 旧录像迁移：damage / hitDamages / 数字 hits
            var legacySingle:MoveData = MoveData.from({side: 1, skill: "旧单段", category: "物理", damage: 42});
            t.assertEqual(legacySingle.hits[0].frame, 0, "legacy without hits maps to frame 0");
            t.assertEqual(legacySingle.totalDamage(), 42, "legacy damage migrated");

            var legacyCombo:MoveData = MoveData.from({
                side: 1, skill: "旧连击", category: "特殊", hits: [18], hitDamages: [10, 20, 30]
            });
            t.assertEqual(legacyCombo.hits[0].frame, 18, "legacy numeric hit frame");
            t.assertEqual(legacyCombo.totalDamage(), 60, "legacy hitDamages migrated");

            var legacyZero:MoveData = MoveData.from({side: 1, skill: "旧0帧", category: "物理", hits: [0], damage: 5});
            t.assertEqual(legacyZero.hits[0].frame, 1, "legacy numeric [0] clamps to 1");

            // 非法输入抛 ArgumentError
            t.assertThrows(function ():void {
                MoveData.from({hits: [{frame: 10, damages: [5]}, {frame: 10, damages: [5]}]});
            }, "duplicate frame must throw");
            t.assertThrows(function ():void {
                MoveData.from({hits: [{frame: 20, damages: [5]}, {frame: 10, damages: [5]}]});
            }, "non-ascending frame must throw");
            t.assertThrows(function ():void {
                MoveData.from({hits: [{frame: 0, damages: [5]}, {frame: 10, damages: [5]}]});
            }, "frame 0 with multiple points must throw");
            t.assertThrows(function ():void {
                MoveData.from({hits: [{frame: 5, damages: []}]});
            }, "empty damages must throw");
            t.assertThrows(function ():void {
                MoveData.from({hits: [{frame: 5, damages: [-1]}]});
            }, "negative damage must throw");
            t.assertThrows(function ():void {
                MoveData.from({hits: [4, 24], damage: 10});
            }, "legacy numeric multi-point must throw");
        });

        t.addSync("Data/PetData pose and rate semantics", function ():void {
            var omitted:PetData = PetData.from({pid: 1, name: "A", rate: 200});
            t.assertEqual(omitted.pose, FighterActionType.IDLE, "omitted pose defaults to IDLE");
            t.assertEqual(omitted.rate, 200, "numeric rate preserved");

            var hold:PetData = PetData.from({pid: 2, name: "B", pose: null, rate: null});
            t.assertEqual(hold.pose, null, "null pose preserved (hold current pose)");
            t.assert(isNaN(hold.rate), "null rate becomes NaN");

            var dead:PetData = PetData.from({pid: 3, name: "C", pose: FighterActionType.DEAD});
            var deadClone:PetData = PetData.clone(dead);
            t.assertEqual(deadClone.pose, FighterActionType.DEAD, "clone preserves explicit pose");
        });

        t.addSync("Data/FrameData, ArenaData, ChangeData, EndData, EventData", function ():void {
            var frame:FrameData = FrameData.from({
                sleep: 120,
                smooth: FrameData.SMOOTH_TRUE,
                angerPayment: {side: 1, before: 50, after: 30},
                hpChanges: [{side: 2, kind: "Damage", change: 88}],
                logs: ["line1"],
                change: {left: ChangeData.REPLACE, right: ChangeData.MORPH},
                end: {winner: 1, alert: EndData.HIDDEN},
                event: {side: 1, type: EventData.HP_INCREASE, change: 50, delay: 100},
                data: {
                    round: 3,
                    left: {pets: [
                        {pid: 1, position: 1, hp: 100, maxHp: 100},
                        {pid: 2, position: 2, hp: 80, maxHp: 100}
                    ]},
                    right: {pets: [
                        {pid: 3, position: 1, hp: 90, maxHp: 100}
                    ]}
                }
            });
            var copy:FrameData = FrameData.clone(frame);
            frame.angerPayment.after = 0;
            frame.logs.push("line2");
            t.assertEqual(copy.sleep, 120, "sleep cloned");
            t.assertEqual(copy.smooth, FrameData.SMOOTH_TRUE, "smooth cloned");
            t.assertEqual(copy.angerPayment.after, 30, "angerPayment cloned deeply");
            t.assertEqual(copy.logs.length, 1, "logs cloned deeply");
            t.assertEqual(copy.change.left, ChangeData.REPLACE, "change.left");
            t.assertEqual(copy.change.right, ChangeData.MORPH, "change.right");
            t.assertEqual(copy.end.alert, EndData.HIDDEN, "end.alert");
            t.assertEqual(copy.event.type, EventData.HP_INCREASE, "event.type");

            var arena:ArenaData = copy.data;
            t.assertEqual(arena.activePets.length, 4, "activePets always 4 slots");
            t.assertEqual(arena.activePets[0].pid, 2, "slot 0 is LEFT_SUB");
            t.assertEqual(arena.activePets[1], null, "slot 1 is RIGHT_SUB");
            t.assertEqual(arena.activePets[2].pid, 1, "slot 2 is LEFT_MAIN");
            t.assertEqual(arena.activePets[3].pid, 3, "slot 3 is RIGHT_MAIN");
        });
    }
}
}
