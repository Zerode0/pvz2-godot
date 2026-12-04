---
name: pvz2-art-style
description: "在本 PvZ2 工程设计或重组特效、补充美术时使用，依据现有图片和动画层保持画风；提供实际资源入口。"
---

# PvZ2 画风与特效

- 先按目标查原图：`python -X utf8 Tools/classify_source_images.py --category 特效 --query 名字 --resolution 1536 --limit 20`，用输出的 `original_path` 看图。
- 动画从 `Tools/animation_library.py --query 名字` 和 `reference/pam-resources/pvzge-actors-462f116/library.json` 查；描述中的 skeleton、atlas、texture 引用是一套。
- 造型用清楚的卡通轮廓和少量大色块；土块、果皮有深色边与分面，火光、冰雾、能量的边缘按各自原图保留。
- 火焰保留淡黄本体、橙黄柔光、白色闪帧三者关系；参考 SnapDragon 的 `groundFire/Idle` 与 CherryBomb 的 `Explosion/Play`。
- 冰系保留青白色透明雾、细长风尾和少量亮星；参考 ColdSnapdragon 的 `AttackPar/Play1`，`star/star1` 使用 `add`。
- 能量/汁液命中保留主体溅形、外壳/碎片、小亮点的尺度差；参考 Citron 的 `Par0/Play`，投射物另用 `Prj0/Idle`。
- 爆炸的本体、高光/闪帧、前后烟、颗粒按原 slot 层序与时间错开；CherryBomb 的闪帧只出现数帧，烟继续淡出。
- 烟尘用低饱和软边，碎片用清晰小色块；`dirt_spawn_dirt` 已有烟、地面土堆和三种土块，先复用这些图。
- 蓄力、爆发、持续、消散沿用目标动作的缩放、换图与透明度节奏；保留局部白亮峰值和低亮度辅助层。
- `Par`、`Particle` 在上述骨架中是动画拆件；是否另有粒子发射配置、何时触发，由实际调用数据核对。
- 金手指特效已由 `Tools/prepare_powerup_assets.py`（从 1536 原图按 `rigs_fingersPowerUp/atlas.json` 打包 `GodotPamDemo/assets/powerups/fingersPowerUp_tex.png` 及图标/雪球/雪花溅射/火焰地表贴图）与 `Tools/compile_powerup_rigs.mjs`（用缓存官方 DragonBones core 编译 `power_zap_finger`、`power_zap_point`、`power_fire_finger`、`power_fire_tile`、`power_toss_wind` 到 `assets/powerups/actors/`）生成；发光槽位保留 `additive` 混合。
- 植物投射物与攻击特效（171 套官方 DragonBones 投射物、命中溅射、爆炸、喷火/喷冰、喷雾、激光、闪电、音浪、风/气/治疗与地面液体）由 `node Tools/compile_plant_vfx.mjs` 编译至 `GodotPamDemo/assets/plant_vfx/`（`manifest.json` 与 `SOURCE.md` 记录尺寸、动作与来源，复用 `actor_library/textures/` 共享图集）；运行时通过 `PlantVfx.spawn_effect()` / `spawn_beam()` / `spawn_tile_liquid()` 复用。
- 精确文件、动作、帧段与看图结论见 [特效组成与画风](../../../docs/特效组成与画风.md)；接入动画再读对应集成/验证技能。
