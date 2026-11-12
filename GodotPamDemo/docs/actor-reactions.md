# 角色受击与死亡

开发测试关卡通过 `actor_library.json.reaction_catalog` 加载 `data/actor_reactions.json`。正式关卡未引用该补丁目录，原雪豌豆 `die` 与 0.3 秒淡出继续使用原定义。原生 PAM 与 sampled 播放器共用 `LawnUnit` 的反应生命周期。

## 使用接口

伤害调用实体 `take_damage(amount, context)`，第二参数可省略，旧调用保留普通死亡。按火焰、电击、爆炸等选择死亡以及独立替身接口见 [damage-death-responses.md](damage-death-responses.md)。非正伤害与已死亡实体不再触发反馈或 `died`。生命归零后，植物立即释放格子，僵尸立即退出索敌；尸体由 `CombatSystem.advance_deaths(seconds)` 使用同一单局时钟推进，暂停、倍速、失败画面与重开沿用单局入口。结束片段后连同阴影淡出。

角色定义可配置：

- `hit_clip`：非循环播放的专用受击动作，结束恢复原待机或当前行走/啃咬。连续命中更新闪白，不重置正在播放的受击。
- `death_clip`：非循环死亡动作；无片段时停住当前姿态并淡出。
- `death_clips_by_idle`：实际源 `Idle1 → Death1`、`Idle_Hidden → Death_Hidden` 等状态配对，保留当前主体状态。
- `death_fade_duration`：片段结束后的实体淡出时间，默认 0.3 秒。

植物的发射/产阳光动作未完成时，受击只闪白，保证原动作命令继续到达。命令必须来自当前 `action_clip` 且 `action_pending`，死亡或专用反应不会误触发玩法。所有植物和僵尸的闪白使用播放器实例材质。

## 真实覆盖范围

2026-11-11 全目录包含 467 植物条目与 391 僵尸条目（包括展示变体、工具条目及单独护甲）：

| 目录 | 原资源死亡片段 | 仅淡出 | 专用 Hit | 仅实例闪白 |
| --- | ---: | ---: | ---: | ---: |
| 植物 | 375 / 467（80.3%） | 92 | 0 | 467 |
| 僵尸 | 389 / 391（99.5%） | 2 | 3 | 388 |

角色分类下植物为 189/240 个真实死亡片段，展示变体为 186/227；僵尸角色为 389/390，另一个独立护甲条目无死亡动作。此统计表示已接入源片段，不表示每条已逐帧人工视觉验收；少数源死亡段本身只有一至两帧。

专用 `Hit` 仅为 `future_protector_shield`（14帧）、`sky_arbiterx`（20帧）和 `sky_airraid_arbiterx`（20帧），均在主体且无源玩法事件。未把 `Shock`、Murkadamia 的 `Damage0/1` 状态转换、护甲 `Broken`、攻击动作算作普通受击。25个 Boss 使用真实 `DeathStart` 播一次后淡出，没有把 `DeathIdle` 无限循环作为清理条件。缺死亡片段的条目清单可由配置中 `death_mode: fade` 筛出。

映射记录 `reaction_evidence.primary_source`、全部可用动作与所选动作帧数/事件。动作选择限定主体组件，避免副组件有 Death 而主体回退默认动作的误判；明确的 `Death` / `Die` / `die` / `DeathStart`、原定义指定动作及真实 Idle/Death 状态配对会被采用。其它特殊死亡状态保留为预览可选动作，未猜测为通用死亡。

## 重新生成与验证

从仓库根执行 Godot `--headless --path GodotPamDemo --script res://scripts/development/build_actor_reactions.gd` 重新生成配置；它读取项目现有标准 gzip/JSON 与原生 PAM Resource，不解析原 PAM 二进制。成功标记为 `ACTOR_REACTIONS_BUILT`。

运行 `Tools/project.ps1 Verify -Suite actor-reactions -Headless`，实际加载 `development_sandbox.tscn` 与完整目录，核对映射应用、代表性片段与战斗生命周期，成功标记为 `ACTOR_REACTIONS_OK`。原僵尸效果回归仍使用 `zombie-effects`。
