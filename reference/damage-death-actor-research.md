# 按伤害来源的角色死亡资源核对

日期：2026-11-11。只读检查已入库原生 PAM 解码/compiled、PvZGE DragonBones 原始骨架及 Godot sampled rig；没有运行构建或改动游戏。核对包含真实帧部件、透明度与事件，不等于逐帧实机视觉验收。

## 可直接复用

| 来源与角色 | 动作 / 30fps 帧数 | 内容证据 | 工程入口 |
| --- | --- | --- | --- |
| 原生 PAM 小冰鼬 | `weasel_burn`，301–396，96 帧 | 第301帧切换身体，第324帧起 `zombie_ash_pile_bottom`、第336帧起 `zombie_ash_pile_top`，伴 `zombie_ash_particles`；396帧残余部件 alpha 为0。确认为化灰表现。 | `GodotPamDemo/data/animations/pam_iceage_weasel.tres`；`assets/pam_library/pam_iceage_weasel/*.compiled.json` |
| 同上 | `weasel_shock`，262–300，39 帧 | 开始仅 `zombie_weasel_shock_glow` / `zombie_weasel_shock_bone`；不是完整冰鼬受击姿势。片段末仍保留 glow，需由生命周期结束隐藏。 | 同上，动画目录ID `pam_iceage_weasel` |
| 钢琴僵尸 / 圣诞钢琴僵尸 | `Death_Ash`，75 帧 | 原始动画含 `die`@65；开始有 `expl_smoke_here/there`，末帧身体/钢琴消失，仅椅子三部件及淡出 dirt。是带爆散的专用死亡，不宜理解成通用人形灰烬。 | `assets/actor_library/actors/piano.json`、`feastivus_piano.json`；rig `73b51faa7d0a99a701d560cf.json.gz` / `c3dc2bc8f01a6c81e908ffe0.json.gz` |
| 渡渡鸟骑手 / 圣帕特里克变体 | `Shock`，115 帧 | 原始事件 `expl`@30、`die`@115；采样0帧仅 `shockBone`，57帧只有羽毛，114帧仅淡出羽毛。确有电击骨架→羽毛散落的死亡内容，不能按名字一概排除 Shock。 | `assets/actor_library/actors/iceage_dodo.json`、`stpatrick_dodo.json`；rig `29bd1dbc1acd13281129520e.json.gz` / `3a7226ba7c9c5731d03ff975.json.gz` |
| 公牛 / 黑牛 | `Shock`，30 帧 | 0帧 `shock_skeleton`，15帧 `shock_black`+骨架，29帧仅黑色轮廓；身体被替代，适合作为电击终结候选，但原始动作没有明确 die 证据，不能证明来源玩法将它用于死亡。 | `assets/actor_library/actors/west_bull.json`、`west_bull_veteran.json`；rig `26f113e718f21cb4ea40c7ab.json.gz` / `2fc2fa61c5e270f99cc47345.json.gz` |

上述 sampled rig 引用的真实纹理已在 `assets/actor_library/textures/`。**现有采样 rig 的上述片段 `events` 均为空**，表内事件来自原始 DragonBones，不能直接等同于 Godot 当前播放器会发出事件。终结接口应按片段长度清理，除非另行补齐事件转换。

原生 PAM 文件名 `ZOMBIE_ICEAGE_WEASELHOARDER.PAM` 有误导性，内容实际为小冰鼬；已有技能和贴图核对也确认此点。70张配图完整，不应把它绑定到携带鼬鼠的冰鼬僵尸本体。原生片段按相邻标签确定区间；不代表每帧都可见。

## 存在但不宜直接泛化

- 原始骨架 `8e219398-5293-4fb4-aa76-fe21681adacd.json` 中 `_Imp_Intro` / `_Imp_Smashed` 均有 `Smashed` 60帧，15条slot、5条bone时间轴；属于特定小鬼组件，当前 Godot sampled rigs 没有 `Smashed`，不能当通用僵尸碾压动作直接调用。
- 一批 `Ash`、`ChickenAsh`、`WeaselAsh`、`ParrotAsh` 等独立 armature 只有 `Shock` 30帧，属于替换表现而非原身体动画。例 `899c8078-80c8-4c64-b9a1-d0e8dfd471bf.json` 的 `Ash/Shock` 在30帧发 `ash`。这些未出现在当前 Godot sampled rig 的同名可调用片段中；交由通用特效方向继续核对，不能仅按 Ash 名称宣称已接入。
- 雪橇车、海鸥、投石车、小鬼炮、冰鼬携带者、爆炸僵尸等各有 `Explode`，但这是角色专属行为名，需核对来源玩法才能绑定“受到爆炸伤害”。`Smash` 大多是巨人攻击动作，不是被碾压死亡。

## 本轮未找到的覆盖

- 普通僵尸 `tutorial` 的现有 sampled rig 只有通用 `Death`，没有燃烧/电击/冻碎/碾压/吞食的独立死亡动作。
- 角色库原始骨架中未找到 `Shatter` / `Frozen` / `Crush` / `Swallow` 等通用特殊死亡片段。植物的 `Freeze`、巨人的 `Smash`、僵尸自身 `Eat` 均不能代替受害者死亡。
- 原生 PAM 清单共13份，僵尸相关只有小冰鼬与雪豌豆僵尸。后者仅 `die`@412至466共55帧，另有 `particles`@467，没有分伤害死亡标签。该方向已有资源配图完整；没有发现“特殊死亡已找到但缺贴图”的僵尸 PAM。
- 吞食可由攻击者动作与受害者隐藏的协议表达，但本轮没有取得受害者通用吞入动画；冻碎和普通人形碾压仍需后续补资源。

## 来源与复核入口

- DragonBones：`reference/pam-resources/pvzge-actors-462f116/SOURCE.md`、`library.json`、`actors/zombies/` 与 `skeletons/`。固定来源 [Gzh0821/pvzge_web@462f1161d5a29423409002936f2e05f1c24ac630](https://github.com/Gzh0821/pvzge_web/tree/462f1161d5a29423409002936f2e05f1c24ac630)。原始骨架对应：钢琴 `7e1ee550-9ce6-44d4-bef1-04126dabd265`、节日钢琴 `b1674dfd-0cc0-413f-a462-5b8532f2a9ab`、渡渡鸟 `73e9b90b-6181-4e77-bfb0-85bc118c5040` / `b094a154-3469-4271-b464-327a4aca1e42`、公牛 `b73b4f84-a54b-4aef-a0a2-30c7d9e9af07`。
- 原生小冰鼬：`reference/pam-resources/jiangnangame-Gekota-e567741/ZOMBIE_ICEAGE_WEASELHOARDER.PAM`；固定版本 `e567741bac1524256a3817e6ee3b002ccbe92226`，PAM SHA256 `00a1357718d916f6d657722ffc9e21a44312836a32795792303fb6bbb85b9efe`。来源 [jiangnangame/Gekota](https://github.com/jiangnangame/Gekota/tree/e567741bac1524256a3817e6ee3b002ccbe92226)。现成解码、编译数据在工程 `assets/pam_library/pam_iceage_weasel/`，配图索引在 `reference/pam-resources/animation-library.json` 的 `native_pams`。
- 既有反应配置：`GodotPamDemo/data/actor_reactions.json` 的上述角色默认仍选 `Death`；本轮未修改配置。
- 来源代码许可与美术归属分开；DragonBones源仓库代码Apache-2.0不代表EA/PopCap及Gardendless角色美术同许可。Gekota及原生素材归属沿来源记录，不新增授权判断。
