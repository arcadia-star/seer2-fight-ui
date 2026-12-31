package animation.status {
import animation.common.IconDisplay;
import animation.common.TipsDisplay;

import data.pet.PetExtData;

import flash.display.MovieClip;
import flash.display.Sprite;

import utils.an.DisplayObjectUtil;

public class NormalPetItemBar extends MovieClip {
    public var items:Sprite;
    public var origin:Sprite;
    public var featureOffset:Sprite;
    public var featureColumn:Sprite;
    public var column:Sprite;

    public function initData(data:PetExtData):void {
        DisplayObjectUtil.removeAllChildren(items);
        if (!data) return;
        var entries:Array = [{icon: "UI_ext_sex" + (data.sex > 2 ? 0 : data.sex), tips: "", feature: false}];
        if (data.featureTips) entries.push({icon: "UI_ext_feature0", tips: data.featureTips, feature: true});
        if (data.emblem1Tips) entries.push({
            icon: data.emblem1 ? "UI_ext_emblem1" : "UI_ext_emblem2",
            tips: data.emblem1Tips,
            feature: false
        });
        if (data.emblem2Tips) entries.push({
            icon: data.emblem2 ? "UI_ext_emblem1" : "UI_ext_emblem2",
            tips: data.emblem2Tips,
            feature: false
        });
        if (data.fetterTips) entries.push({icon: "UI_ext_fetter0", tips: data.fetterTips, feature: false});
        if (data.morphTips) entries.push({icon: "UI_ext_morph0", tips: data.morphTips, feature: false});
        var x:Number = origin.x, y:Number = origin.y;
        for each(var entry:Object in entries) {
            var icon:IconDisplay = new IconDisplay();
            icon.initData("internal://" + entry.icon);
            var content:Sprite = icon;
            if (entry.tips) {
                var tip:TipsDisplay = new TipsDisplay(icon);
                tip.initData(entry.tips);
                content = tip;
            }
            content.x = x;
            content.y = y;
            if (entry.feature) {
                content.x += featureOffset.x - origin.x;
                content.y += featureOffset.y - origin.y;
            }
            items.addChild(content);
            var step:Sprite = entry.feature ? featureColumn : column;
            x += step.x - origin.x;
            y += step.y - origin.y;
        }
    }
}
}
