package {
import animation.ext.ImgPet;
import animation.pet.PetActionPlayer;
import enums.FighterActionType;
import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.Sprite;
import flash.events.Event;
import flash.external.ExternalInterface;
import flash.geom.Rectangle;
import flash.utils.getTimer;
import flash.utils.setTimeout;

[SWF(width="600",height="400",frameRate="24")]
public class ImgPetPrototypeTest extends Sprite {
    private var pet:ImgPet;
    private var player:PetActionPlayer;
    private var body:Sprite;
    private var labels:Array = [FighterActionType.ATK_PHY,FighterActionType.ATK_SPE,FighterActionType.ATK_BUF,
        FighterActionType.ATK_POW,FighterActionType.INTERCOURSE,FighterActionType.UNDER_ATK,
        FighterActionType.UNDER_ULTRA,FighterActionType.MISS,FighterActionType.WIN,FighterActionType.DEAD,
        FighterActionType.ABOUT_TO_DIE,FighterActionType.PRESENT,FighterActionType.BLANK];
    private var mode:int = 0;
    private var at:int = 0;
    private var hits:int = 0;
    private var rows:Array = [];

    public function ImgPetPrototypeTest() {
        addEventListener(Event.ADDED_TO_STAGE, begin);
        if (stage) begin(null);
    }
    private function begin(event:Event):void {
        removeEventListener(Event.ADDED_TO_STAGE, begin);
        var padded:BitmapData = new BitmapData(200,180,true,0);
        padded.fillRect(new Rectangle(30,20,100,120),0xff24a8ee);
        var bitmap:Bitmap = new Bitmap(padded);
        pet = new ImgPet(bitmap);
        addChild(pet);
        player = new PetActionPlayer(pet);
        body = pet.getChildByName("imageBody") as Sprite;
        assert(body != null,"visible bitmap body exists");
        assert(Math.abs(bitmap.x + 160) < .01 && Math.abs(bitmap.y + 280) < .01,"transparent alpha bounds anchor");
        assert(bitmap.scaleX == 2 && bitmap.scaleY == 2 && bitmap.smoothing,"aspect ratio, scale, smoothing");
        assert(pet.currentLabels.length==14,"14 supported labels");
        pet.addEventListener("hit", function(e:Event):void {
            hits++;
            if (pet.currentFrameLabel === FighterActionType.ATK_SPE) pet.pulseImpact();
        });
        player.setPose(FighterActionType.IDLE);
        var initial:String = pose();
        setTimeout(function():void {
            assert(pose() != initial,"idle breathing is visible");
            rows.push({label:FighterActionType.IDLE,changed:true});
            step();
        },350);
    }
    private function pose():String { return [body.x,body.y,body.scaleX,body.scaleY,body.rotation,body.alpha,body.visible].join(","); }
    private function step():void {
        if (at == labels.length) {
            if (mode == 0) {mode=1;at=0;step();return;}
            cancellation();return;
        }
        var label:String = labels[at++];
        hits = 0;
        var seen:Object = {};
        var frameCount:int = 0;
        var maxEffectWidth:Number = 0;
        var maxEffectHeight:Number = 0;
        var last:int = 0;
        var began:int = getTimer();
        var doneCount:int = 0;
        var useTime:Boolean = mode == 1;
        if (useTime) stage.frameRate = 10; else stage.frameRate = 24;
        pet.playImageAction(label, function():void {
            ++doneCount;
            assert(last == frameCount,label+" completes at final frame");
            assert(hits == (FighterActionType.atk().indexOf(label)>=0 ? 1 : 0),label+" correct native hit count");
            var unique:int=0;for(var k:String in seen)unique++;
            if (label !== FighterActionType.BLANK) assert(unique>1,label+" actual transform changes");
            if (label === FighterActionType.BLANK) assert(!body.visible,"blank invisible");
            if (label === FighterActionType.DEAD) assert(body.alpha<.25,"death fade holds");
            if (label === FighterActionType.ATK_SPE) {
                assert(maxEffectWidth >= 180 && maxEffectHeight >= 100,"native special effect has substantial visible area");
            }
            if (label === FighterActionType.ATK_PHY || label === FighterActionType.ATK_BUF ||
                label === FighterActionType.ATK_POW || label === FighterActionType.UNDER_ATK ||
                label === FighterActionType.UNDER_ULTRA || label === FighterActionType.MISS) {
                assert(maxEffectWidth > 20 && maxEffectHeight > 20,"native effect rendered: "+label);
            }
            assert(pet.getChildAt(2).getBounds(pet).isEmpty(),"effect cleared at completion: "+label);
            rows.push({label:label,mode:mode,frames:frameCount,ms:getTimer()-began,transforms:unique,hits:hits,
                effectWidth:maxEffectWidth,effectHeight:maxEffectHeight});
            setTimeout(function():void { assert(doneCount == 1,label+" done once");step(); },30);
        },function(progress:Object):void {
            assert(progress.currentFrame>=last,label+" monotonic frames");
            last=progress.currentFrame;frameCount=progress.totalFrames;seen[pose()]=true;
            if (label !== FighterActionType.BLANK) {
                var bounds:Rectangle = pet.getChildAt(2).getBounds(pet);
                maxEffectWidth=Math.max(maxEffectWidth,bounds.width);
                maxEffectHeight=Math.max(maxEffectHeight,bounds.height);
            }
            if (FighterActionType.atk().indexOf(label)>=0) {
                var points:Array=[{frame:2,damages:[10]},{frame:5,damages:[20]},{frame:11,damages:[30]}];
                var a:int=pet.mappedHitFrame(points,0),b:int=pet.mappedHitFrame(points,1),c:int=pet.mappedHitFrame(points,2);
                assert(a>=1&&a<=b&&b<=c&&c<frameCount,"mapped multihit order and bounds");
            }
        },useTime);
    }
    private function cancellation():void {
        stage.frameRate=24;
        var oldDone:Boolean=false;
        var newDone:int=0;
        player.play(FighterActionType.ATK_POW,function():void{oldDone=true;},null);
        setTimeout(function():void {
            player.cancel();
            player.restart(FighterActionType.UNDER_ATK,function():void{
                newDone++;
                setTimeout(function():void {
                    assert(!oldDone&&newDone==1,"cancelled action callbacks suppressed");
                    player.setPose(FighterActionType.DEAD);
                    setTimeout(function():void {
                        assert(body.alpha<.25,"dead pose held after setPose");
                        report("PASS",rows);
                    },1500);
                },100);
            });
        },70);
    }
    private function assert(ok:Boolean,msg:String):void {
        if (!ok) {report("FAIL",msg);throw new Error(msg);}
    }
    private function report(status:String,data:Object):void {
        trace(status,JSON.stringify(data));
        if(ExternalInterface.available)ExternalInterface.call("testResult",status,data);
    }
}
}
