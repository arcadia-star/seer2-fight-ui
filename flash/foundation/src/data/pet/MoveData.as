package data.pet {
public class MoveData {
    public var side:int;
    public var skill:String;
    public var category:String;
    public var critical:int;
    public var miss:int;
    public var rate:int;
    public var soundUrl:String;
    public var effectUrl:String;
    public var hits:Array; // 每个打击点为 {frame:int, damages:int[]}，frame 为 0 表示模型原生 hit。
    public var hitTipIds:Vector.<int>;

    public function totalDamage():Number {
        var total:Number = 0;
        for each (var point:Object in hits) {
            for each (var amount:int in point.damages) total += amount;
        }
        return total;
    }

    public static function from(obj:Object):MoveData {
        if (!obj) {
            return null;
        }
        var target:MoveData = new MoveData();
        target.side = obj.side;
        target.skill = obj.skill;
        target.category = obj.category;
        target.critical = obj.critical;
        target.miss = obj.miss;
        target.rate = obj.rate;
        target.soundUrl = obj.soundUrl;
        target.effectUrl = obj.effectUrl;
        target.hits = copyHits(readHits(obj));
        target.hitTipIds = obj.hitTipIds ? Vector.<int>(obj.hitTipIds) : null;
        return target;
    }

    public static function clone(obj:MoveData):MoveData {
        if (!obj) {
            return null;
        }
        var target:MoveData = new MoveData();
        target.side = obj.side;
        target.skill = obj.skill;
        target.category = obj.category;
        target.critical = obj.critical;
        target.miss = obj.miss;
        target.rate = obj.rate;
        target.soundUrl = obj.soundUrl;
        target.effectUrl = obj.effectUrl;
        target.hits = copyHits(obj.hits);
        target.hitTipIds = obj.hitTipIds ? obj.hitTipIds.concat() : null;
        return target;
    }

    // 仅在导入旧录像时转换单点伤害。已有逐点数据时忽略旧总值。
    private static function readHits(obj:Object):Array {
        var hits:Array = obj.hits;
        if (hits && hits.length && !(hits[0] is Number)) return hits;
        if (hits && hits.length > 1) throw new ArgumentError("多打击点请逐点传入 {frame, damages}");
        var frame:int = hits && hits.length ? Math.max(1, hits[0]) : 0;
        var damages:Array = obj.hitDamages;
        if (!damages || !damages.length) damages = [obj.damage];
        return [{frame:frame, damages:damages}];
    }

    private static function copyHits(hits:Array):Array {
        var result:Array = [];
        var previous:int = -1;
        for each (var point:Object in hits) {
            var frame:int = point.frame;
            if (point.frame !== frame || frame <= previous || (frame === 0 && hits.length > 1)) {
                throw new ArgumentError("打击帧须按正整数递增，单点可用 0 表示原生命中");
            }
            var damages:Array = point.damages;
            if (!damages || !damages.length) throw new ArgumentError("打击点缺少伤害: " + frame);
            for each (var value:* in damages) {
                if (value !== int(value) || value < 0) throw new ArgumentError("每段伤害必须是非负整数");
            }
            result.push({frame:frame, damages:damages.slice()});
            previous = frame;
        }
        return result;
    }
}
}
