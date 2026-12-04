---
name: pvz2-content-integrate
description: 将植物、僵尸或关卡内容按现有 Godot 数据契约接入游戏时使用；按需衔接动画、贴图和验证技能。
---

# 游戏内容接入

工程根目录为 `GodotPamDemo/`，`project.godot` 的主场景是 `scenes/login.tscn`，登录界面默认经 `SceneTransition` 进入 `scenes/world_map.tscn`，在世界轮播进入前院后选择第一关，再打开 `scenes/level_01.tscn`。已有文件放入工程目录并不会自动出现在游戏中。

## 角色

- 参考 `data/actors.json` 的同类角色，在关卡 `actor_catalog` 指向的 JSON 文件中添加唯一 ID 和定义。`scripts/runtime/content_catalog.gd` 是 schema v1 的实际校验入口；`scripts/level/lawn_plant.gd`、`lawn_zombie.gd` 和 `scripts/runtime/` 是行为实现。
- 全角色测试目录为 `data/actor_library.json`，通过 `includes` 合并 `data/pam_library.json`；校验器合并植物/僵尸并检查重复 ID。新增仅供动作展示的植物用 `behavior: display` 和 `animation_test: true`，角色特殊行为仍需另行接入。组合动画接口见 `GodotPamDemo/docs/actor-animation-library.md`。
- 动画使用 `data/animations/*.tres` 的 `PamAnimationAsset`：配置 PAM JSON、编译时间轴、贴图目录、默认动作和原点；参考同类现有 `.tres`。`LawnUnit.setup()` 根据 `animation`、`display_scale` 创建共享资源的独立播放器。按实际需求读取 `pvz2-pam-convert`、`pvz2-texture-map`、`pvz2-rig-bind` 和 `pvz2-animation-integrate`。
- 植物现支持 `sun`、`shoot`、`block`、`instant`、`display`。全目录 211 个植物（含 4 个 PAM 植物）的战斗配置通过 `data/actor_library.json` 的 `combat_catalog` 合入 `data/actor_combat.json`（重建命令：`node Tools/compile_plant_vfx.mjs` 与 `python -X utf8 Tools/build_plant_combat.py`，不会覆盖同文件内的 `zombies` 配置）：
  - `shoot` 支持 `targeting`（`lane_ahead`/`lane_both`/`three_lanes`/`any_lane`/`cone_3x2`/`area_3x3`/`melee`/`ground_tile`/`ally_wounded`）与 13 种 `attack_style`（`projectile` 含 `straight`/`lob`/`boomerang`/`homing`/`bowling`/`meteor`、`beam`、`cone_aoe`、`radial_aoe`、`chain_lightning`、`melee`、`chomp`、`squash`、`knockback`、`spike`、`charm_bolt`、`drag_swallow`、`heal_ally`）；弹体可用 `vfx_actor` 驱动编译好的 `assets/plant_vfx/actors/*.json` 采样动画，并可配 `impact_vfx`、`tile_liquid`、`alt_projectile`、`ignite_by_torchwood` 等。
  - `instant` 支持 `trigger: "immediate" | "proximity" | "armed_proximity"`，覆盖瞬爆（樱桃/葡萄/毁灭菇）、整行火冰（火爆辣椒/寒冰辣椒）、武装地雷（土豆雷/原始土豆雷）、冰冻/减速/眩晕/缩小/吹飞/回溯及 14 薄荷与保龄球工具卡。
  - `block` 支持受损动作、自动回血（`regen_hps`）、火炬过火点燃（`ignite_peas`）、反伤（`thorns_damage`）、受咬换道/魅惑/中毒/眩晕、死亡触发区域效果（`on_death_effect`）与双攻防（`also_shoot`）。
  - `sun` 支持多产（`sun_count`、`sun_value_mult`）、成长阶段（`grow_stages`）及一次性产阳（`burst_once`）。
- 僵尸实现行走（支持 `speed_variance`、`speed_curve`、`entering_speed_scale`、`use_speed_curve`）、啃咬（`bite_clip`/`bite_damage`/`bite_interval`）、事件驱动砸击/近战攻击（`attack_mode: "action"`、`attack_clip`、`attack_commands`、`attack_damage`、`attack_context`、`attack_range`，由 `combat_catalog` -> `data/actor_combat.json` 合入）、受击闪白、断手（`arm_drop_health_pct`、`has_breakable_arm`、`arm_hide_sprites`、`arm_drop_sprites`、`arm_show_sprites`）及 `death_clip` / `death_fade_duration`；当前雪豌豆僵尸血量 300、目录普通僵尸 360。`LevelSession.toggle_show_health()` / `H` 键切换常驻血条与血量数值显示。生命周期与实例材质接口见动画集成技能。新机制需要在实体和相应系统中实现，不能仅增加配置字段。
- 将植物 ID 加入目标关卡的 `deck`，或按需求添加到 `starting_plants`；僵尸 ID 加入 `waves[].enemies`。行列索引从 0 开始。植物卡片使用 `icon`；当前 HUD 布局面向三张卡，更多卡需检查并调整 HUD。

## 关卡

分伤害来源死亡使用 `DamageContext`、角色 `death_responses` 及独立 `death_catalog`；`data/actor_death_responses.json` 已为 305 个僵尸（含巨人、强壮、普通、小鬼及 12 种专属僵尸灰烬，另含第一关 `actors.json` 的 `snowpea_test`）绑定火焰/爆炸化灰（`PlayFloor`/`PlaySky`）与电击骨架转灰（`Shock -> ash -> PlayFloor`/`PlaySky`）以及牛/渡渡鸟/钢琴/小冰鼬原生元素死亡。重建命令为 `node Tools/compile_death_effects.mjs` 与 `python -X utf8 Tools/build_zombie_combat_and_deaths.py`。新伤害来源调用 `take_damage(amount, context)`，弹体在 `projectile` 中填 `damage_type/death_style`。完整契约见 `GodotPamDemo/docs/damage-death-responses.md`。

- 参考 `data/levels/level_01.json`，包括 `schema_version`、`actor_catalog`、棋盘、牌组、初始植物和波次；启动时由 `ContentCatalog.load_content()` 读取和校验。`LevelSession` 的 `level_path` 指向关卡 JSON。
- 复用现有场景契约：`FrontyardLevel` / `LevelSession` 派生根节点需要 `PlantingGrid`、`Actors`、`Projectiles`、`Pickups`；`FrontyardLevel` 还需要 `HUD/LevelHUD`。地图节点的 `scene` 指向战斗场景，`level_path` 指向配置，`level_id` 与配置 `id` 一致，`requires` 引用前置通关 ID；同一场景可复用多个配置。省略 `level_path` 时沿用场景 Inspector 配置。胜利自动记录通关，`map_scene_path` 控制返回地图入口。

## 公共调用入口

完整参数、返回值和接入示例见 `GodotPamDemo/docs/runtime-interfaces.md`。脚本启动使用 `LevelLaunchRequest` + `SceneTransition.launch_level(request) -> Error`；请求可指定配置、牌组、存档和返回场景。单局通过 `check_placement(kind, cell)` / `plant(kind, cell)` 返回结构化种植结果；`spawn_zombie(kind, row)` 返回实际僵尸或 null；`get_run_state()` 返回独立快照；`level_finished(result)` 提供每局一次的胜负事件。现有 HUD、种植预览、地图入口和测试刷怪均已接入。

## 完成与验证

统一开发测试入口为 scenes/development_sandbox.tscn，可通过 Tools/project.ps1 TestLevel 启动。它复用正式战斗系统，选择器自动读取 actor catalog；支持手动刷怪、阳光、冷却、清场，不记录地图通关。接口见 docs/开发测试关卡.md。新行为仍在实际实体及系统中实现。

公共接口实际场景验证：`Tools/project.ps1 Verify -Suite interfaces -Headless`，成功标记 `RUNTIME_INTERFACES_OK`；覆盖启动参数、牌组、种植、刷怪、暂停、快照和完成事件。

确认资源路径、动作名与事件、角色 ID 和关卡引用相互对应，并在目标实际场景验证显示、操作及受影响的玩法。校验器检查动画资源路径等部分字段，动作、贴图、图标及弹体的完整可用性仍需在实际加载路径核实。涉及角色动画运行时读取 `pvz2-animation-verify`；现有第一关验证脚本针对原有三卡和波次，并会写入 `Artifacts/level-01/`，按本次改动选择验证范围。架构和已知能力边界见 `GodotPamDemo/ARCHITECTURE.md`。
