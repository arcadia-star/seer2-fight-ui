# 外部图片精灵：特效素材与命中时序

## 默认素材

- 现有仓库 `flash-assets/src/_assets/img-pet0.swf`（60,298 bytes，SHA-256 `3d60309a6c1de5896147c0625c0b66024dbc1114e04313a2e7c4e19b3cd6e3f4`）已通过 `flash-assets/src/Assets.as` 注册为 `UI_ImgPet0`，包含去除精灵本体的原生动作特效与原地阴影。新版仅引用已经存在的内嵌符号，不新增原游戏资源文件。
- 内层时间轴：物理68帧、属性70帧、特殊95帧、必杀200帧、被打20帧、被暴击20帧、闪避33帧。沿用 `PetFallback.hitFrame` 的原素材命中关键帧39/22/58/123，分段映射到现有动作逻辑的首个伤害点，保留图片变形和当前伤害事件、结束回调。
- 源特效有水系元素（不是任意属性的专属特效），所以只作为默认演出；用户配置 `move.effectUrl` 时，图片攻击不再叠加默认素材，沿用已有 FrontLayer 特效加载、镜像及错误回退，不改变 S1/S2 的原行为。攻击 miss 在首个打击点后不继续默认命中演出，受方仍播放闪避。
- 额外比较了 [历史原始效果目录](https://github.com/arcadia-star/seer2-origin-client/tree/1.0.0/seer2.61.com/res/skill/effect) 中 `01_1_001.swf`、`01_1_004.swf`、`01_2_003.swf`、`01_3_001.swf`；均有导出 `effect`，其中001与现有项目的 `UI_SkillEffect0` 源文件哈希一致。该历史档不是开放素材授权，未将其他样本复制入本 PR，也没有添加自动访问外部服务器的默认资源地址。

## 其他来源比较

[Game-icons.net](https://game-icons.net/faq.html) 的 [plasma-bolt](https://game-icons.net/1x1/lorc/plasma-bolt.html)、[lightning-slashes](https://game-icons.net/1x1/lorc/lightning-slashes.html)、[spiky-explosion](https://game-icons.net/1x1/lorc/spiky-explosion.html) 均为 Lorc 的 CC BY 3.0 SVG，需要署名与许可证说明；它们是静态矢量图标，不是现成的游戏时间轴。此次仅作为资源调研备选，未采用、未转制或重新发布这些 SVG。

## 生命周期

`ImgPetEffects` 只负责显示、定位在攻击者局部坐标（沿用左右镜像）和根据进度跳转当前源素材帧，不派发命中/完成事件。动作结束、取消或移出舞台时停止并清除素材，避免与下一动作串场。现有原图缩放、底部锚点、位移、旋转、压缩拉伸均由 `ImgPet` 原有动画实现负责。
