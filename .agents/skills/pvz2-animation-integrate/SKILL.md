---
name: pvz2-animation-integrate
description: "把角色动画绑定接入 Godot 实际实体、关卡、动作状态机、帧事件或资源生命周期时使用。"
---

# 动画工程接入

工程根目录：`GodotPamDemo`。第一关入口为 `scenes/level_01.tscn`。

- 动画资源：`data/animations/*.tres` → `PamAnimationAsset`，共享 JSON、纹理、动作段和锚点配置。
- 播放实例：`PamPlayer.load_animation(asset)`、`play_clip(name, loop)`、`seek_frame(frame)`。
- 界面展示：`PlantAnimationPreview.set_plant(definition, preview_scale)`、`play_clip()`、`set_paused()`、`clear()`；共享 PamAnimationAsset，独立播放器且动作命令不接玩法。实际调用见植物预览 skill。
- 关卡驱动：`set_process(false)` 后由统一时钟调用 `advance_seconds(dt)`，暂停/倍率随关卡。
- 事件接口：`animation_command(command, argument)`、`clip_finished(clip)`；实体实现见 `scripts/level/lawn_plant.gd`，角色参数见 `data/actors.json`。

- 单局入口：`scripts/runtime/level_session.gd` 的 `initialize_run()` / `advance_seconds()` / `reset_level()`；`FrontyardLevel` 只接场景输入与 HUD，`level_path` 选择 schema v1 关卡 JSON。植物事件由 `PlantingSystem` 连接至 `CombatSystem` / `PickupSystem`，共享动画接口不变。
- 金手指运行时：`scripts/runtime/powerup_system.gd` 读取 `data/powerups.json`，由 `LevelSession._simulate(seconds)` 推进 `PowerZapFinger`/`PowerZapPoint`/`PowerFireFinger`/`PowerFireTile`/`PowerTossWind`（`SampledActorPlayer`、`set_process(false)`）及雪球/地面余火生命周期，`reset_level()` 统一清理 `Powerups` 容器。`LevelSession` 提供 `select_powerup`、`cancel_powerup`、`begin_powerup_stroke`、`update_powerup_stroke`、`end_powerup_stroke`；`LawnZombie` 提供 `apply_chill`、`apply_shock_tint`、`launch_leap`、`fling_offscreen` 与 `eject_from_lawn`。实测遇到抛飞滞空时 `visual.position` 上移而 `get_body_rect()` 仍取地面坐标导致二段划飞漏判；将 `visual.position` 计入 `get_body_rect()` 与 `get_body_center()` 后解决。

## 僵尸受击与死亡

- 按伤害来源分死亡：`take_damage(amount, DamageContext.create(type, source_id, death_style))`，旧单参调用保留；只有致死命中被快照保存。角色 `death_responses` 支持自身 `actor`、独立 `replace`、立即 `disappear`；`clips` 为单次序列，`advance_commands` 可按源事件推进，缺事件时按片段结束推进。完整调用、配置及回退见 `GodotPamDemo/docs/damage-death-responses.md`。已核实的5个角色映射在 `data/actor_death_responses.json`，通过 `death_catalog` 合入，不写进自动普通反应映射。
- 后续玩法或展示调用见 `GodotPamDemo/docs/runtime-interfaces.md` 的“角色受击与死亡调用”：真实伤害走实体接口，单独闪白和动作展示走播放器接口，各自使用所属场景的时钟与清理流程。
- `LawnUnit.take_damage()` 统一扣血、实例闪白和反应；`died` 表示生命归零，只发一次。植物立即退出 `plants` 释放格子，僵尸退出 `zombies` 停止被索敌；尸体分别进入 `dying_plants` / `dying_zombies`，由 `CombatSystem.advance_deaths()` 统一推进并在重开时清理。
- `PamPlayer.set_hit_flash(strength)` 对当前实例所有贴图部件做亮白混合，保留透明度、普通/加法混合和原时间轴；材质属于实例，动画数据及贴图仍共享。雪豌豆受击亮度在 0.13 秒内从 0.7 衰减至 0。
- 僵尸定义可配置 `death_clip` 和 `death_fade_duration`；当前为 `die` / 0.3 秒。死亡时从 `zombies` 移至 `dying_zombies`，停止移动、啃咬和被索敌，`CombatSystem.advance_deaths()` 用关卡时钟播放一次原片段，结束后整实体（含阴影）淡出并释放。暂停、倍速、重开沿用单局接口；最后一具尸体释放后结算胜利，失败后只推进尸体表现。
- 雪豌豆原 `die` 是第 412–466 帧（30 fps），自身有无头身体倒地动作；另一个 `particles` 标签是单帧的头/手组合入口，不是自动飞散动画，本轮未把该单帧当成可直接播放的死亡后续。资源证据见 `reference/zombie-hit-death-research.md`。

- 全目录反应配置：`data/actor_library.json` 的 `reaction_catalog` 引用 `data/actor_reactions.json`，按 plants/zombies 与 id 合入定义。实体使用 `hit_clip`、`death_clip`、`death_clips_by_idle` 和 `death_fade_duration`；专用 Hit 播一次后恢复行走/啃咬或植物待机。植物 `action_pending` 期间只闪白，保留发射/产阳光源事件；反应片段自身不触发这些玩法事件。
- 重新核对并生成映射：Godot `--headless --path GodotPamDemo --script res://scripts/development/build_actor_reactions.gd`。工具只从 sampled 主体组件与 PAM 实际 clips 取动作，证据保存源路径、可用动作、选择片段帧数及事件；`statistics` 区分真实死亡/受击片段与淡出/闪白，并按 category 统计。`Shock`、`Broken` 和 `Damage0/1` 状态转换未作为普通受击动作。完整覆盖边界见 `GodotPamDemo/docs/actor-reactions.md`。

## 全角色组合动画

`ActorAnimationFactory.create(definition) -> PamPlayer` 同时加载已有 PAM `.tres` 与 `sampled_actor_v1` JSON，设置比例和脚底原点；实体与测试预览共用播放接口。DragonBones 使用官方 core 离线求值，`SampledActorPlayer` 加载共享 gzip 显示列表，支持组件动作、护甲骨骼挂点、颜色和源帧事件。目录、采样契约与准备命令见 `GodotPamDemo/docs/actor-animation-library.md`。

## 加载花与切场

- 调用或等待 `SceneTransition.change_scene("res://scenes/level_01.tscn")`；常驻 autoload 负责后台读取、目标场景 ready、`Spawn → Idle → Leave` 和遮罩退场。`busy` 期间的新请求直接忽略，不排队。
- `transition_failed(path, error)` 在恢复原场景输入后发出；每次接受的请求最终都会发 `transition_finished`，包括失败。过场为 `PROCESS_MODE_ALWAYS`，场景树暂停时仍能切换。
- 原生资源为 `scenes/ui/loading_flower.tscn` 与 `loading_flower_petals.tscn`。完成依据是 `AnimationPlayer.animation_finished`；转换保留姿态，原数据的 `tip` / `die` 帧事件未转发。
- 重新准备资源：项目根执行 `node Tools/bake_loading_flower.mjs`；依赖安装接口为 `npm ci --prefix reference/dragonbones-tooling/compiler --ignore-scripts --no-audit --no-fund`。输入为 `reference/pam-resources/original-loading-flower/`，官方 DragonBones core 只作离线求值，输出上述原生场景及 `assets/ui/loading_flower/`。
