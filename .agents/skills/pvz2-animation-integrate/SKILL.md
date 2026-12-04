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
- 金手指运行时：`scripts/runtime/powerup_system.gd` 读取 `data/powerups.json`，由 `LevelSession._simulate(seconds)` 推进 `zap`/`toss`/`flame`/`snow` 及全部 14 种薄荷（`mint` 及 `mint_*`）的采样动画（`SampledActorPlayer`、`set_process(false)`）、定时波次（`_mint_scheduled`）、迫击炮弹（`_mint_missiles`）、巨型豌豆/10 分裂弹/5 行圆锯（`_mint_lane_shots`）、5 行波纹烈焰（`_pepper_lanes`）、雪球与地面余火，`reset_level()` 统一清理 `Powerups` 容器。14 种薄荷均不生成植物实体，按原版机制区分 `cast_mode`：爆裂薄荷为 `charges`（3 次 / 4.5s 点哪炸哪），其余 13 种为 `instant` 单击释放原版特色效果（平射连射 6 枚 `PeaMegaPRJ` 巨型豌豆并各分裂 10 颗 `pea2`、穿刺 5 行齐发穿透圆锯、热辣 5 行波纹烈焰、军械 5 发迫击炮雨+5s 眩晕、暗影吞噬最多 6 只、魔法魅惑最多 3 只、健壮缩小最多 10 只并降速至 0.75×、启明产 150 阳光并触发产阳植物即时产阳、防御全场击退 1.4 格并为同族植物赋 `LawnPlant.apply_mint_shield(1200)` 护盾、剧毒/滞缓/电能/寒冻作用于全场僵尸），并按植物 `mint_family`（`actors.json` 与 `actor_visuals.json` 中 215 种植物已补齐 14 家族映射）调用 `LawnPlant.apply_mint_buff(...)` 仅强化对应分类植物 15s（保留半透明家族配色 `power_mint_fx` 持续 `Idle -> Die` 光环）。`LevelSession` 提供 `select_powerup`、`equip_mint`、`cancel_powerup`、`begin_powerup_stroke`、`update_powerup_stroke`、`end_powerup_stroke`；`LawnZombie` 提供 `apply_chill`、`apply_poison`、`apply_stun`、`apply_shrink(scale, speed_scale)`、`apply_charm`、`apply_shock_tint`、`launch_leap`、`fling_offscreen` 与 `eject_from_lawn`。实测：`eject_from_lawn` 需先 `queue_free()` 再 `died.emit(self)`，避免被放逐/吞噬的僵尸进入 `dying_zombies` 触发已释放引用错误；`visual.position` 计入 `get_body_rect()`/`get_body_center()` 避免滞空二段划飞漏判；植物子光环保持 `z_index = 0` 并 `move_child(aura, visual.get_index())` 避免被草坪背景遮挡。

## 植物多类型攻击与官方特效

- 投射物与攻击特效编译：`node Tools/compile_plant_vfx.mjs` 从 `pvzge-actors-462f116` 次级骨架及 `verified-index.json` 离线编译 171 套官方 DragonBones 投射物、命中溅射、爆炸、喷火/喷冰、喷雾、全行激光、闪电、音浪、风/气/治疗与地面液体到 `GodotPamDemo/assets/plant_vfx/`（仅复制 2 张未入库图集，其余复用 `actor_library/textures/`），输出 `manifest.json`（含实测 `bounds`/`origin`/`clips`）与 `SOURCE.md`。
- 运行时复用接口：`scripts/runtime/plant_vfx.gd`（`PlantVfx`，`CombatSystem` 通过 `preload` 持有 `combat.vfx`）统一管理 `create_projectile_player()`、`spawn_effect(actor_path, world_pos, options)`、`spawn_beam(points, color, width, duration, jagged)` 与 `spawn_tile_liquid(config, cell, world_pos, source_kind)`；所有节点均 `set_process(false)`，随 `LevelSession` 统一时钟推进并在 `reset_level()` 中由 `combat.reset()` 清空。
- 植物攻击状态机与行为：`LawnPlant` 支持多命令 `action_commands`、无帧事件片段回退触发 `allow_fallback_fire`、双形态动作切换（如玉米投手 `alt_action_clip: "Lob_Butter"` / `alt_action_chance`）、武装倒计时（`arm_time`/`unarmed_clip`/`arm_clip`）、成长阶段（`grow_stages`）、吞咽咀嚼（`start_chewing` / `chew_finished`）、压扁跳跃（`start_squash_leap` / `squash_landed`）、受咬回调（`on_bitten`）与常驻子特效（`ambient_vfx`，如火炬树桩火焰）。`CombatSystem` 按 `attack_style`（`projectile`/`beam`/`cone_aoe`/`radial_aoe`/`chain_lightning`/`melee`/`chomp`/`squash`/`knockback`/`spike`/`charm_bolt`/`drag_swallow`/`heal_ally`）、`projectile.motion`（`straight`/`lob`/`boomerang`/`homing`/`bowling`/`meteor`，含火炬树桩过火升级、AKEE 弹跳、爆莓分裂、糯米黏弹）及 `behavior: "instant"` 驱动 211 个目录与 PAM 植物（配置由 `python -X utf8 Tools/build_plant_combat.py` 写入 `data/actor_combat.json` 的 `plants` 段，保留原有 `zombies` 段）。
- 实测踩坑与解法：① `SnapDragon` `AttackFire` 与 `ColdSnapDragon` `AttackPar` 源骨架朝 `-x`（向左）绘制，调用 `spawn_effect` 需传 `flip_x: true` 朝右喷吐。② 带尾焰/冰尾的投射物（如 `prj_pea_snow`/`prj_pea_fire_yellow`）源骨架已将弹头置于 `[0, 0]`，编译时 `prj_*` 保持 `origin: [0, 0]`（不取包围盒中心）避免命中点偏到尾部。③ 吞噬类技能（大嘴花/金蟾菇/暗樱草等）需调用 `LawnZombie.eject_from_lawn(SWALLOW)`，直接 `take_damage(99999)` 会触发无头普通倒地残尸。④ `LawnPlant` 回调/字段不得直接用 `LawnZombie` 作静态类型注解（`LawnZombie` 已引用 `LawnPlant`），统一用父类 `LawnUnit` 避免 Godot 4.7 脚本循环依赖导致退出时 `damage_context.gd` 泄漏警告。

## 僵尸攻击、受击与死亡

- 僵尸事件驱动攻击（砸击／专属近战）：`LawnZombie` 支持 `attack_mode: "action"`、`attack_clip`、`attack_commands`、`attack_damage`、`attack_context`、`attack_range`（默认 `39.0`）与 `attack_fallback_progress`，提供 `uses_action_attack()`、`get_attack_clip()`、`get_attack_range()`、`is_attacking()` 及 `attack_impact(zombie, target, damage, context)` 信号；`CombatSystem` 按 `get_attack_range()` 索敌并在多段命中（如未来巨尸 `smash@28`/`smash@68`）时重新解析范围内目标。全目录配置由 `data/actor_library.json` 的 `combat_catalog` 合入 `data/actor_combat.json`（覆盖巨人 `Smash`、野人 `Smash`、冲浪 `Stab`、橄榄球 `Punch`、机甲橄榄球 `Push`、僵王 `Stomp`/`Shoot`、武僧/发掘者/MC `Attack` 与碾压载具等 77 个僵尸）。攻击期间受击只闪白不打断动作，死亡/抛飞/魅惑立即取消攻击状态。
- 按伤害来源分死亡：`take_damage(amount, DamageContext.create(type, source_id, death_style))`，旧单参调用保留；只有致死命中被快照保存。角色 `death_responses` 支持自身 `actor`、独立 `replace`（支持 `scale_to_unit_height: true` 自动按单位 `height` 与替身 `bounds` 缩放并脚底对齐）、立即 `disappear`；`clips` 为单次序列，`advance_commands` 可按源事件推进，缺事件时按片段结束推进；命中显式 `death_responses` 时不被 `POWERUP_DEATH_EFFECTS` 染色或截断。16 套官方灰烬/电击替身由 `node Tools/compile_death_effects.mjs` 编译至 `assets/death_effects/`，全目录 305 个僵尸映射由 `python -X utf8 Tools/build_zombie_combat_and_deaths.py` 生成至 `data/actor_death_responses.json`（第一关 `snowpea_test` 同步写入 `data/actors.json`），详见 `GodotPamDemo/docs/damage-death-responses.md`。
- 实测遇到两个编译期问题并已修复：① `vm.createContext` 中运行 `dragonBones-core.js` 时传入宿主 `JSON.parse` 对象会导致 `rawData instanceof Array` 为 `false`，使全部 DragonBones 帧 `events` 丢失；改用 `vm.runInContext('JSON.parse', context)` 解析骨架并在末帧额外推进 `1 / fps + 1e-4` 捕获终点事件（如 `ash@29`/`die@70`/`playDeath@30`），现有 rig 可通过 `node Tools/refresh_rig_events.mjs` 刷新。② `ash_chicken`/`ash_balloon` 等 `Shock` 发光轮廓高于 `PlayFloor`，编译时取 `max(PlayFloor, Shock)` 高度作为 `bounds[3]`、脚底原点沿用 `PlayFloor` 底部后缩放对齐正常。
- 后续玩法或展示调用见 `GodotPamDemo/docs/runtime-interfaces.md` 的“角色受击与死亡调用”：真实伤害走实体接口，单独闪白和动作展示走播放器接口，各自使用所属场景的时钟与清理流程。
- `LawnUnit.take_damage()` 统一扣血、实例闪白和反应；`died` 表示生命归零，只发一次。植物立即退出 `plants` 释放格子，僵尸退出 `zombies` 停止被索敌；尸体分别进入 `dying_plants` / `dying_zombies`，由 `CombatSystem.advance_deaths()` 统一推进并在重开时清理。
- `PamPlayer.set_hit_flash(strength)` 对当前实例所有贴图部件做亮白混合，保留透明度、普通/加法混合和原时间轴；材质属于实例，动画数据及贴图仍共享。雪豌豆受击亮度在 0.13 秒内从 0.7 衰减至 0。
- 僵尸定义可配置 `death_clip` 和 `death_fade_duration`；当前为 `die` / 0.3 秒。死亡时从 `zombies` 移至 `dying_zombies`，停止移动、啃咬和被索敌，`CombatSystem.advance_deaths()` 用关卡时钟播放一次原片段，结束后整实体（含阴影）淡出并释放。暂停、倍速、重开沿用单局接口；最后一具尸体释放后结算胜利，失败后只推进尸体表现。
- 僵尸速度随机性、步态曲线与断手：`LawnZombie.configure(kind, row, data, rng)` 使用单局 `rng` 为实例分配 `speed_random_scale`（默认 `speed_variance: 0.12`）、随机初始行走帧及 `entering_speed_scale`（入场阶段默认 `1.5`）；`PamPlayer.get_speed_curve(clip)` 自动从 PAM `ground_swatch` 提取归一化步速曲线，`SampledActorPlayer.get_speed_curve(clip)` 从主足部骨骼提取非匀速步态，缺省时 `LawnZombie` 按 `DEFAULT_STRIDE_CURVE_AMPLITUDE`（或配置的 `speed_curve` 数组）驱动。血量降至 `arm_drop_health_pct`（默认 `0.5`）以下且非火/电/爆炸致死时触发 `LawnZombie.break_arm()`：调用 `PamPlayer.set_arm_visible(false)`（PAM 隐藏外侧手臂部件露出 `zombie_arm_outer_upper_bone`，`SampledActorPlayer` 隐藏 `*_HAND` 槽位并显示 `*_ARM` 断臂残桩），并通过 `arm_broken` 由 `CombatSystem` 按单局时钟驱动掉落手臂抛物线弹跳、淡出及 `reset_level()` 清理。
- 血量显示接口：`LawnUnit.set_show_health(enabled)` 与 `LevelSession.set_show_health(enabled)` / `toggle_show_health()`（正式关卡与测试沙盒快捷键 `H`，快照字段 `show_health`）控制全单位常驻血条与数值显示。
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
