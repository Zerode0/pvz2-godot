---
name: pvz2-animation-verify
description: "验证 Godot 角色动画接入或排查贴图、绑定、动作和事件故障时使用；核对实际场景及受影响调用路径。"
---

# 动画验证

按伤害来源的死亡接口：`Tools/project.ps1 Verify -Suite damage-deaths -Headless`，成功标记 `DAMAGE_DEATHS_OK`；覆盖致死上下文快照、专用片段/回退、独立替身与事件/结束序列、暂停和清理、弹体/割草机/啃咬上下文，使用实际开发关卡。

植物多类型攻击、投射物与官方特效验证：`Tools/project.ps1 Verify -Suite plant-attacks`（可加 `-Headless`），成功标记 `PLANT_ATTACKS_OK`；使用实际 `development_sandbox.tscn` 核对 214 个有效战斗植物覆盖及直飞/连发/火炬点燃/寒冰/三线/裂荚/电能/星星/回旋镖/追踪、抛射/冰瓜/黄油定身/AKEE 弹跳/树脂与岩浆地面液体/爆莓分裂/糯米黏弹/流星/保龄球、全行激光/喷火/喷冰/大喷菇/忧郁菇/魔音甜菜/连锁闪电、近战/吞咽/倭瓜压扁/甜菜击退/地刺/芦荟治疗、瞬爆化灰/武装地雷/寒冰生菜/吹飞/缩小/魅惑/大蒜换道/爆炸坚果及暂停与重开清理，有画面时截图保存至 `Artifacts/plant-attacks/`。

巨人砸击、其他僵尸专属攻击与官方化灰/电击死亡验证：`Tools/project.ps1 Verify -Suite zombie-actions`（可加 `-Headless`），成功标记 `ZOMBIE_ACTIONS_OK`；使用实际 `development_sandbox.tscn` 与 `level_01.tscn` 核对巨人 `Smash`（含超新星/未来双段砸击/死前取消）、野人/冲浪/橄榄球/机甲橄榄球/武僧/发掘者/MC/僵王专属攻击及 16 套官方化灰/电击替身序列与清理，有画面时截图保存至 `Artifacts/zombie-actions/`。

金手指攻击与特效验证：`Tools/project.ps1 Verify -Suite powerups`（可加 `-Headless`），成功标记 `POWERUPS_OK`；覆盖正式关卡与开发沙盒 HUD、14 薄荷切换浮层（`Y` 开关/`T` 施放）及点击切换、电击/弹飞/火焰/寒冰全部 4 种经典金手指，以及全部 14 种薄荷的原版机制与采样 VFX（爆裂 3 次点炸、平射 6 枚巨型豌豆+10 分裂弹、穿刺 5 行齐发穿透圆锯、热辣 5 行波纹烈焰、军械 5 发眩晕迫击炮雨、暗影拖入地下 6 只、魔法魅惑 3 只反攻、健壮缩小 10 只并降速/双倍承伤、启明产 150 阳光与产阳强化、防御全场击退与 1200 植物护盾、剧毒/滞缓/电能/寒冻全场控制/伤害）与仅强化同 `mint_family` 植物的 15s 持续光环、暂停冻结、冷却与重开清理，有画面时截图保存至 `Artifacts/powerups/`。

全角色目录加载与每个动作首/中/末帧验证：`Tools/project.ps1 Verify -Suite actor-library -Headless`，成功标记 `ACTOR_LIBRARY_OK`；覆盖 PAM 与 gzip 采样动画、护甲挂点。卡牌和实际放置用 sandbox 验证。

统一命令为 Tools/project.ps1 Verify -Suite level|transition|world-map|plant-preview|sandbox，可加 -Headless。开发测试关卡验证成功标记 DEVELOPMENT_SANDBOX_OK；有画面时输出 Artifacts/development-sandbox/sandbox.png。

僵尸受击/死亡验证：`Tools/project.ps1 Verify -Suite zombie-effects`，可加 `-Headless`。使用实际开发测试关卡和共享战斗系统，覆盖豌豆命中、独立闪白、原生 `die`、暂停/倍速、尸体不拦弹/不啃咬、重开清理、末只死亡后胜利及割草机/失败收尾。成功标记 `ZOMBIE_EFFECTS_OK`，有画面时关键帧保存到 `Artifacts/zombie-effects/`。

全目录反应接入验证：`Tools/project.ps1 Verify -Suite actor-reactions -Headless`，成功标记 `ACTOR_REACTIONS_OK`。使用实际 `development_sandbox.tscn` 核对目录映射全覆盖，抽查带护甲主体、三个 Hit 中的两种主体、Boss DeathStart、PAM 死亡、暂停与清理；验证植物源状态死亡释放格子可重种、重复伤害只通知一次、发射和产阳光事件不被受击打断、缺片段淡出以及重开清空双方尸体。

内容启动与单局公共接口验证使用 `Tools/project.ps1 Verify -Suite interfaces -Headless`，成功标记 `RUNTIME_INTERFACES_OK`，调用实际过场和战斗场景；接口契约见 `GodotPamDemo/docs/runtime-interfaces.md`。

植物预览动作/暂停/播放器释放与实际地图入口验证：同一 Godot 执行 `--path GodotPamDemo --script res://scripts/tests/verify_plant_preview.gd`，成功标记 `PLANT_PREVIEW_OK`；截图和 results.json 位于 `Artifacts/plant-preview/`。

在项目根目录运行：

```powershell
& Tools/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe --path GodotPamDemo --script res://scripts/tests/verify_level_01.gd
```

结果和截图：`Artifacts/level-01/`。加 `-- --capture-playing` 只生成开场与战斗截图；加 `-- --ready-only` 只看准备场景。

原动画实验室回归：同一引擎执行 `--path GodotPamDemo res://scenes/sunflower_demo.tscn -- --verify`。

加载模块验证：同一引擎执行 `--path GodotPamDemo --script res://scripts/tests/verify_scene_transition.gd`，覆盖真实 Play 进入地图、各动画阶段重复请求、同一目标连续重新加载、失败后重试与暂停切场；逐次核对完成次数、常驻实例、遮罩及输入复位。成功标记 `SCENE_TRANSITION_OK`，统计与截图位于 `Artifacts/scene-transition/` 的 `results.json` 及 PNG。加 `--headless` 可只验证流程。

全目录尺寸、位置与阴影图集核对（需带渲染窗口）：同一引擎执行 `--path GodotPamDemo --script res://scripts/development/capture_plant_visual_review.gd -- --group plants|zombies`（可用 `--output <dir>` 指定路径），成功标记 `ACTOR_VISUAL_CAPTURE_OK`；默认输出 `81×108` 格网拼版与含 `measured_rect` 的 `index.json` 至 `Artifacts/plant-visual-review/`（1.5×）或 `Artifacts/zombie-visual-review/`（1.0×，带 `y=-125` 参考线）。`GodotPamDemo/data/actor_visuals.json` 中的缩放、偏移与阴影配置已同时接入战斗实体、`PlantAnimationPreview` 及 `DevelopmentSandbox` 预览窗。
