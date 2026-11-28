---
name: pvz2-animation-verify
description: "验证 Godot 角色动画接入或排查贴图、绑定、动作和事件故障时使用；核对实际场景及受影响调用路径。"
---

# 动画验证

按伤害来源的死亡接口：`Tools/project.ps1 Verify -Suite damage-deaths -Headless`，成功标记 `DAMAGE_DEATHS_OK`；覆盖致死上下文快照、专用片段/回退、独立替身与事件/结束序列、暂停和清理、弹体/割草机/啃咬上下文，使用实际开发关卡。

金手指攻击与特效验证：`Tools/project.ps1 Verify -Suite powerups`（可加 `-Headless`），成功标记 `POWERUPS_OK`；覆盖正式关卡与开发沙盒 HUD、按键与鼠标拖拽施放、电击 `PowerZapFinger`/`PowerZapPoint` 及电击死亡、弹飞 `PowerTossWind` 两段划飞离场、火焰 `PowerFireFinger`/`PowerFireTile`/余火燃烧与烧焦死亡、寒冰抛射/溅射/减速、暂停冻结、冷却与重开清理，有画面时截图保存至 `Artifacts/powerups/`。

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
