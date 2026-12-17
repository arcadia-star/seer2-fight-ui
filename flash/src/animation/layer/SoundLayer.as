package animation.layer {
import animation.event.Events;
import flash.events.ErrorEvent;
import ui.sound.MapSound0;
import ui.sound.PetSound0;
import flash.events.EventDispatcher;
import flash.media.Sound;
import flash.media.SoundChannel;
import flash.media.SoundMixer;
import flash.media.SoundTransform;

import utils.CacheUtils;

public class SoundLayer extends EventDispatcher {
    private var currentSkillSound:SoundChannel;
    private var currentPetSound:SoundChannel;
    private var currentMapSound:SoundChannel;
    private var currentMapSoundUrl:String;
    private var cancelSkill:Function;
    private var cancelPet:Function;
    private var cancelMap:Function;
    private var _globalSound:Number = 1.0;
    private var _mapSound:Number = 1.0;

    public function playSkillSound(url:String):void {
        if (cancelSkill != null) cancelSkill();
        cancelSkill = null;
        if (currentSkillSound) currentSkillSound.stop();
        currentSkillSound = null;
        if (!url) return;
        cancelSkill = CacheUtils.loadSkillSound(url, function(sound:Sound):void {
            cancelSkill = null;
            currentSkillSound = sound.play();
        }, function(error:ErrorEvent):void {
            cancelSkill = null;
            dispatchEvent(Events.resourceWarning("技能音效加载失败，跳过播放", error));
        });
    }

    public function playPetSound(url:String):void {
        if (cancelPet != null) cancelPet();
        cancelPet = null;
        if (currentPetSound) currentPetSound.stop();
        currentPetSound = null;
        if (!url) return;
        cancelPet = CacheUtils.loadPetSound(url, function(sound:Sound):void {
            cancelPet = null;
            currentPetSound = sound.play();
        }, function(error:ErrorEvent):void {
            cancelPet = null;
            currentPetSound = new PetSound0().play();
            dispatchEvent(Events.resourceWarning("精灵音效加载失败，使用默认音效", error));
        });
    }

    public function playMapSound(url:String):void {
        if (currentMapSoundUrl === url) return;
        clearMapSound();
        if (!url) return;
        currentMapSoundUrl = url;
        cancelMap = CacheUtils.loadMapSound(url, play, function(error:ErrorEvent):void {
            play(new MapSound0());
            dispatchEvent(Events.resourceWarning("背景音乐加载失败，使用默认音乐", error));
        });
        function play(sound:Sound):void {
            cancelMap = null;
            currentMapSound = sound.play(0, int.MAX_VALUE);
            if (currentMapSound) currentMapSound.soundTransform = new SoundTransform(_mapSound);
        }
    }

    public function clearMapSound():void {
        if (cancelMap != null) cancelMap();
        cancelMap = null;
        currentMapSoundUrl = null;
        if (currentMapSound) currentMapSound.stop();
        currentMapSound = null;
    }

    public function clearSounds():void {
        playSkillSound(null);
        playPetSound(null);
        clearMapSound();
    }

    public function updateGlobalSound(sound:Number):void {
        sound = Math.max(Math.min(sound, 1), 0);
        if (sound === _globalSound) {
            return;
        }
        _globalSound = sound;
        SoundMixer.soundTransform = new SoundTransform(_globalSound);
    }

    public function updateMapSound(sound:Number):void {
        sound = Math.max(Math.min(sound, 1), 0);
        if (sound === _mapSound) {
            return;
        }
        _mapSound = sound;
        if (!currentMapSound) {
            return;
        }
        currentMapSound.soundTransform = new SoundTransform(_mapSound);
    }
}
}
