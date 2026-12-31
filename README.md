# Fight UI

赛尔号 2 战斗数据可视化编辑与预览工具。基于 React + Vite 构建，支持对战斗帧（Frames）数据进行编辑、导入导出，并通过 Ruffle 播放
SWF 战斗动画进行预览。

## Demo

https://ui.733702.xyz/

https://ui.733702.xyz/demo/demo.html

## 功能特性

- **帧编辑器**：可视化编辑战斗流程中的各类帧，按播放顺序逐帧编辑与预览
- **子编辑器**：针对竞技场、队伍、精灵、技能、道具、Buff、招式、事件等数据的专用编辑器
- **JSON5 支持**：支持 JSON5 格式的导入与导出，便于手工编辑与版本管理
- **战斗预览**：集成 Ruffle 播放器，实时预览 SWF 战斗动画与帧播放
- **互动演示**：提供独立页面 `demo.html`，可直接用播放器加载任意战斗 JSON 进行试播（见下方「互动 Demo」）
- **现代化 UI**：基于 Radix UI + Tailwind CSS，支持主题与响应式布局

## 技术栈

| 类别       | 技术                    |
|----------|-----------------------|
| 框架       | React 19              |
| 构建       | Vite 6                |
| 语言       | TypeScript 5.7        |
| 样式       | Tailwind CSS 4        |
| UI 组件    | Radix UI、shadcn/ui 风格 |
| Flash 播放 | Ruffle                |
| 动画       | GSAP                  |

## 环境要求

- Node.js 18+
- 现代浏览器（需支持 ES 模块）

## 快速开始

### 安装依赖

```bash
npm install
```

### 开发模式

```bash
npm run dev
```

启动后访问本地开发地址（通常为 `http://localhost:5173`）。仅试播战斗、不编辑时，可访问 **`/demo/demo.html`** 使用互动演示（见「互动
Demo」）。

### 构建生产版本

```bash
npm run build
```

产物在 `dist` 目录。预览构建结果：

```bash
npm run preview
```

### 代码检查

```bash
npm run lint
```

## 项目结构

```
fight-ui/
├── public/              # 静态资源
│   ├── demo/            # 互动演示：demo.html + DemoPlayer.swf + mock.json
│   ├── FallbackFont.swf
│   └── FightPlayer.swf   # 战斗播放器 SWF
├── src/
│   ├── components/      # 通用组件（Ruffle 播放器、全屏、UI 等）
│   ├── editors/        # 各类数据编辑器
│   │   ├── FramesEditor.tsx   # 主入口：帧列表与整体编辑
│   │   ├── FrameEditor.tsx   # 单帧编辑与类型分发
│   │   ├── ArenaEditor.tsx   # 竞技场
│   │   ├── TeamEditor.tsx    # 队伍
│   │   ├── FighterEditor.tsx     # 精灵
│   │   ├── SkillEditor.tsx   # 技能
│   │   ├── MoveEditor.tsx    # 招式
│   │   └── ...
│   ├── player/         # 战斗播放逻辑（FightPlayer）
│   ├── lib/            # 工具函数
│   ├── types.ts        # 战斗相关类型定义
│   ├── main.tsx
│   └── index.css
├── flash/              # Flash 相关源码（.as）
├── index.html
├── package.json
├── vite.config.ts
└── tsconfig.json
```

## 帧类型（按播放器视角）

播放器按 `frames` 数组顺序**逐帧**播放：每取到一帧就调用 SWF 的 `playFrame(frame)`；SWF 播完该帧后回传 `playEnd`
，播放器再切到下一帧。不同帧类型决定当前这一步要播什么内容。

| 帧类型        | 播放器行为                                                                      | 典型用途                         |
|------------|----------------------------------------------------------------------------|------------------------------|
| **Sleep**  | 等待指定毫秒后视为播完，触发下一帧                                                          | 控制节奏、预留黑屏或过渡时间               |
| **Start**  | 播「战斗开始」：加载 `start.urls`、展示 `start.tips`，并可用本帧附带的 `data` 渲染双方队伍与场地          | 开场展示双方精灵、回合数、地图与天气等          |
| **End**    | 播「战斗结束」：根据 `end.winner`（1=左侧胜 / 2=右侧胜 / 0=平局）显示结算                          | 结束画面、胜负与奖励展示                 |
| **Move**   | 播「一次出招」：左侧或右侧（`move.side`）使用技能 `move.skill`，包含伤害、暴击、命中、音效与特效等              | 单次技能动画与伤害数字                  |
| **Event**  | 播「战斗内事件」：如血量增减、道具回血/回怒、捕捉成功/失败等（由 `event.type` + `event.change` 等区分）       | 道具使用、捕捉、被动触发等                |
| **Change** | 播「形态/替换」：左侧和/或右侧的替换或形态变化（`change.left` / `change.right` 为 Replace / Morph） | 换宠、合体、形态切换                   |
| **Data**   | 仅同步「当前战场数据」：把本帧的 `data`（竞技场、双方队伍、回合、地图与天气等）交给 SWF，不播单独动画，播完即进入下一帧          | 在无专门动画的时机刷新 UI 状态、或为后续帧准备好数据 |

整体数据结构：

- **globalVolume / mapVolume**：全局与地图音量，播放器在每帧前会传给 SWF（如 `updateGlobalSound` / `updateMapSound`）。
- **animationMode**：可选精灵动作驱动模式，`0` 为原生帧（缺省），`1` 为按 40ms/帧（25fps）时间推进，覆盖待机、攻受、出场、变身及定格姿态；也支持 `updateAnimationMode(mode)` 动态切换。
- **frames**：上述帧类型组成的数组，顺序即播放顺序；每帧可带 `data`（当前战场快照）、`logs`、`_name` 等公共字段。

编辑器支持从 JSON/JSON5 导入，编辑后可导出为 JSON5 供本仓库播放器或 Flash 使用。

### 打击点和连击

在 `move.hits` 中按模型帧号递增传入每个打击点的伤害。下面的招式在第 4 帧打出 12、35 两段，在第 24 帧打出 8：

```json
{
    "hits": [
        { "frame": 4, "damages": [12, 35] },
        { "frame": 24, "damages": [8] }
    ]
}
```

每个打击点的首段立即播放，后续每隔 100 毫秒播放一段。不同打击点可以交错，整次攻击等待所有段播放完毕。
`damages` 至少包含一个非负整数，0 表示吸收。总伤害由所有打击点的分段伤害相加得到，示例中为 55。

单次原生命中使用 `"hits": [{"frame": 0, "damages": [55]}]`。旧录像中的单点 `damage` 或 `hitDamages` 会在导入时转换为打击点；已有逐点数据时以它为准。

---

## 互动 Demo（demo.html）

项目提供独立演示页 **`public/demo/demo.html`**，用 Ruffle 加载 **DemoPlayer.swf**，可直接在浏览器里试播战斗数据，无需跑完整编辑界面。

- **用法**：用本地静态服务打开站点后访问 `/demo/demo.html`（开发时 `npm run dev`
  下为 `http://localhost:5173/demo/demo.html`）。
- **数据来源**：页面内通过 `DemoPlayer.swf?playUrl=mock.json` 加载战斗 JSON；`playUrl` 指向的 JSON 需为符合上述 `Frames`
  结构的战斗数据。
- **用途**：快速验证某份 JSON 在播放器中的效果、调试 SWF 与 Ruffle 兼容性、或给他人一个「只播不编」的演示入口。

## Flash 编译依赖

**Foundation → Battle Resource → Battle UI → 播放器**。Animate 将 Foundation 和 Battle Resource 设置为 External。播放器链接三份 SWC，公共类只打包一次。

| 源码 | 编译产物 | 职责 |
|---|---|---|
| [flash/foundation/src](flash/foundation/src) | `foundation.swc` | 数据模型、枚举、事件、通用工具函数 |
| [flash/resource/src](flash/resource/src) | `battle-resource.swc` | 资源解析、下载、预加载、请求队列、取消和缓存 |
| [flash/ui/src](flash/ui/src) | `battle-ui.swc` | FLA 链接类、时间轴字段、显示逻辑和用户交互 |
| [flash/src](flash/src) | 播放器 SWF | 战斗调度、动画编排和精灵表现适配 |

设置 `AIR_SDK_HOME`，在仓库根目录执行：

1. 首次打开 Animate 或单独运行 Flash 测试前，执行 `bash flash/resource/build.sh`。它会依次生成 `foundation.swc` 和 `battle-resource.swc`，这两份库不提交到 Git。
2. 修改 UI 源码、元件或它引用的公共接口后，用 Animate 2020 打开 [battle-ui.fla](flash/ui/battle-ui.fla)，发布并提交同目录的 `battle-ui.swc`。两份外部依赖只链接 SWC，不引入其源码目录。
3. `bash flash/build.sh` 自动重建 Foundation 和 Battle Resource，并编译正式播放器、Demo、备用字体和 `flash/out/FramePlayer.swf`。只需要帧播放器时用 `bash flash/build.sh --frame-only`。

表现层分布在播放器和 Animate 组件库中。播放器决定展示时机、适配素材，组件库负责把数据填入时间轴元件并发出操作事件。

- 操作栏：`UILayer` 在开战、回合变化或己方主精灵 PID 变化时通知操作栏回到技能首页。普通刷新保留面板及页码，列表缩短时收至最后一页。
- 内嵌资源：`internal://元件名` 指向当前 SWF 应用域中的 `battle.skin.元件名`。`CacheUtils.loadItem("internal://UI_PetTypeIcon_1", callback)` 按需查找导出类，逐次创建独立实例。新增元件只需在 Animate 中以 `battle.skin.元件名` 导出，无需维护列表。
- 状态栏变体：在 Animate 的元件链接属性里指定单独的导出类名（`animation.status.skins.*`）及实际基类（如 `animation.status.NormalFighterStatusBar`），由 Animate 生成子类。只有声明字段或实现行为的元件才保留 AS 源文件。
- 精灵：`CacheUtils.preloadPet` 预热素材，`CacheUtils.loadPet` 交付独立实例，`PetModel.fromAsset` 将 S2、S1 和图片装配成统一的精灵模型。`PetActionPlayer` 适配动作标签、原生命中和打击帧，`MovePlayer` 编排连击、受击、音效和伤害表现。

播放器整库链接 UI，避免按需链接重复生成时间轴元件。只有字体使用 Embed。

### IntelliJ IDEA 构建

**用 IDEA 单独打开 [flash/](flash/)，仓库根目录留给 WebStorm。** 下文路径均相对 `flash/`。四个模块及库定义由 Git 共享，个人工作区和 SDK 安装路径保留在本机。

1. 启用 Flash/Flex 插件，在 `File → Project Structure → SDKs` 中以 Flex SDK 类型添加 AIR SDK。四个模块引用的 SDK 名称为 `AIRSDK_50.2.5.1`。
2. 在 `Project Structure → Modules` 确认下表四个模块都已加载。若之前打开的是单模块工程，重新打开 `flash/` 并加载磁盘上的配置。
3. 首次执行 **Build → Rebuild Project**。日常修改基础库、资源库或播放器源码后按 **Ctrl+F9**，IDEA 按依赖关系构建，最终输出 `out/production/flash/FramePlayer.swf`。

| 模块 | 源码根目录 | 构建方式 | 产物 |
|---|---|---|---|
| [foundation](flash/foundation/foundation.iml) | `foundation/src` | IDEA 编译基础库 | `out/production/foundation/foundation.swc` |
| [battle-resource](flash/resource/battle-resource.iml) | `resource/src` | IDEA 编译资源库，Foundation 为 External | `out/production/battle-resource/battle-resource.swc` |
| [battle-ui](flash/ui/battle-ui.iml) | `ui/src` | IDEA 勾选 Skip compilation，Animate 发布 | `ui/battle-ui.swc` |
| [flash](flash/flash.iml) | `src` | IDEA 编译播放器，入口为 `FramePlayer` | `out/production/flash/FramePlayer.swf` |

**源码导航**：四个 `src` 分别属于自己的模块。用 Ctrl+B 查看手写类的定义。只有 Animate 生成的元件类（如 `battle.skin.UI_NumberHp0`）没有对应的手写源码，UI 模块通过 External 引用发布库来识别这些符号。

**修改 UI 后**：如果公共接口也有变化，在 `flash/` 下设置 `AIR_SDK_HOME` 并运行 `bash resource/build.sh`，更新 Animate 引用的 `foundation/foundation.swc` 和 `resource/battle-resource.swc`。用 Animate 的 **Default** 配置重新发布 `ui/battle-ui.swc`，再回 IDEA 构建播放器。只修改播放器、基础库或资源库的内部实现时，直接 Ctrl+F9 即可。

**链接方式**：播放器对两个基础模块使用 Merged，对 `ui/battle-ui.swc` 使用 **Include**，保证 `internal://` 按名称查找的元件保留在播放器中。IDEA 编译的三个模块都使用 `-single-thread=true`。

**可选的本机脚本入口**：在 `Run → Edit Configurations` 添加 Shell Script，工作目录为 `$PROJECT_DIR$`，解释器选择 Git Bash 的 `bin/bash.exe`，环境变量 `AIR_SDK_HOME` 填 SDK 根目录。下表的配置复用仓库脚本，适合更新依赖或构建发布文件。

| 名称 | Script path | Script options | 输出 |
|---|---|---|---|
| Build Libraries | `$PROJECT_DIR$/resource/build.sh` | 留空 | 两份基础 SWC |
| Build FramePlayer | `$PROJECT_DIR$/build.sh` | `--frame-only` | `out/FramePlayer.swf` |
| Build Flash | `$PROJECT_DIR$/build.sh` | 留空 | 帧播放器、网页播放器、Demo、备用字体 |

### Animate 独立预览

打开 [battle-ui.fla](flash/ui/battle-ui.fla)，在「文件 → 发布设置」里切换配置：

- **Preview**：合并依赖，按 Ctrl+Enter 测试影片。用主键盘 1–5 依次切换普通、SPT、双打、双打对单、渔村，按空格切换左侧主精灵的血量和怒气。样例数据在 [BattlePreview.as](flash/ui/preview/BattlePreview.as)，头像使用内嵌图标，方便离线预览。发布输出为 `flash/out/battle-preview.swf`。
- **Default**：正式发布前切回此配置，使用 External 链接并输出 `flash/ui/battle-ui.swc`。预览类只在 Preview 中使用。

独立测试宿主也可以链接三份 SWC 和 `flash/lib/greensock-taomee.swc`，直接创建 FLA 绑定的具体元件（如 `animation.status.skins.NormalLeftFighter`），调用 `initData(pet, true)`。无需创建 `FramePlayer` 或逐个注册图标。

CI 归档三份 SWC。SNAPSHOT 使用同一个构建入口，服务器只需要部署最终的帧播放器。

### SNAPSHOT 自动发布

推送到 `master` 后，GitHub Actions 会执行 `flash/build.sh`，将 `FightPlayer.swf`、`FramePlayer.swf`、`DemoPlayer.swf`、`FallbackFont.swf` 和 SHA-256 校验文件上传到新的 GitHub 预发布。也可以在 **Actions → Build and release SNAPSHOT → Run workflow** 手动触发，构建所选分支。

Release 标题包含北京时间和短提交号，标签包含 UTC 时间、提交号和运行编号，历史快照会保留。发布说明汇总上次已发布且属于当前提交历史的 SNAPSHOT 之后的提交标题和作者；首次发布包含全部提交，重复构建会标明没有新增提交。

工作流使用 Windows、Java 17 和 AIR SDK 50.0.1.1，并通过 SDK 安装 Action 接受 AIR SDK 许可协议。发布使用自带的 `GITHUB_TOKEN`（`contents: write`），无需配置额外 Secret。FLA 需用 Adobe Animate 发布为 `flash/ui/battle-ui.swc` 后提交。

## 开发说明

- 路径别名：`@` 指向 `src/`
- 构建时会通过 `vite-plugin-static-copy` 将 Ruffle 运行时复制到输出目录的 `ruffle/`
- SWF 通过 `assetsInclude: ['**/*.swf']` 被 Vite 视为静态资源处理

## 许可证

Private 项目，未指定开源许可证。