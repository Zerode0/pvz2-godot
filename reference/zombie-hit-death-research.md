# 雪豌豆僵尸受击与死亡动画资源调查

调查日期：2026-11-11  
范围：核对当前 `snowpea_test` 使用的 PAM、配套贴图、部件和帧事件，并查看已有僵尸动画库作对照。只读调查；未修改游戏逻辑或动画资源，也未运行 Godot 场景。

## 结论

- 当前雪豌豆僵尸 PAM 已含 `die` 死亡段：主时间轴 30 fps、468 帧，`die` 标签在第 412 帧，`particles` 在第 467 帧开始，间隔约 1.83 秒。死亡段可供现有角色直接复用。
- 没有 `hit`、`hurt` 或等价的受击标签/片段。`use_action` 命令出现在第 109、169、201、233、265、297、329、361、393 帧，不在 `die` / `particles` 段内。
- `particles` 帧会挂入 `_particles`；其组合包含 `particle_arm` 与 `particle_head`。前者由 `zombie_hand_outer_01` 和 `zombie_arm_outer_lower` 组成；后者由 `zombie_skll` 与 `Symbol 1` 组成，`Symbol 1` 又引用雪豌豆晶体、头部、眼睛、嘴和嘴唇部件。这证明资源数据有死亡拆件效果的组合结构，但没有独立的掉头/掉手动作标签；实际播放时部件是否飞散、持续多久仍需在 Godot 中核验。
- 因而，主 agent 可优先尝试播放现有 `die` 段；非致死受击没有对应动画资源，需沿用已有染色反馈或另作表现。不要把另一角色的 `weasel_shock` 直接当作雪豌豆受击动画。

## 当前角色资源与证据

| 项目 | 核验结果 |
|---|---|
| 当前资源 | `GodotPamDemo/data/animations/zombie_snowpea.tres` 指向 `GodotPamDemo/assets/animations/zombie_snowpea/ZOMBIE_SNOWPEA.pam.json`、`ZOMBIE_SNOWPEA.compiled.json` 和 `images/`；`actors.json` 中 `snowpea_test` 使用该资源。 |
| 动画 | 现有解码数据：`idle` @0、`walk` @63、`eat` @153、`die` @412、`particles` @467；主时间轴 468 帧、30 fps。 |
| 死亡部件 | 第 467 帧追加 `_particles`。`_particles` 包含 `particle_arm`、`particle_head`；这些是组合部件，不是独立命名的受击或掉落 clip。 |
| 图像映射 | 配套 ImageConfig 有 50 行，50 个 PAM 图像 ID 均精确匹配；50 张裁切图已在当前项目动画目录内。 |
| 资源来源 | `jiangnangame/Gekota` 固定提交 `e567741bac1524256a3817e6ee3b002ccbe92226`，原始资源身份为 Snow Pea Zombie。PAM SHA-256：`2bdfb1a5052121c65e0f01837d02dd026e465bc99ed9a5e7e3f8d0494ce5f521`。 |

可复用本地文件：

- 原始 PAM：`reference/pam-resources/jiangnangame-Gekota-e567741/fail_example/ZOMBIE_SNOWPEA.PAM`
- 解码动画与编译时间轴：`reference/pam-resources/jiangnangame-Gekota-e567741/decoded/ZOMBIE_SNOWPEA.pam.json`、`ZOMBIE_SNOWPEA.compiled.json`
- 原始图集与映射配置：同目录的 `ZOMBIE_SNOWPEA.png`、`ZOMBIE_SNOWPEA.ImageConfig.json`
- 已裁切部件与映射表：`reference/pam-resources/native-pam-images/zombie_snowpea/`、`image_map.json`
- 当前游戏使用的完整动画资源：`GodotPamDemo/assets/animations/zombie_snowpea/`
- 来源、映射及转换记录：`reference/pam-resources/jiangnangame-Gekota-e567741/SOURCE.md`

固定来源地址：

- [原始 PAM](https://raw.githubusercontent.com/jiangnangame/Gekota/e567741bac1524256a3817e6ee3b002ccbe92226/fail_example/ZOMBIE_SNOWPEA.PAM)
- [配套 PNG 图集](https://raw.githubusercontent.com/jiangnangame/Gekota/e567741bac1524256a3817e6ee3b002ccbe92226/fail_example/ZOMBIE_SNOWPEA.png)
- [配套 ImageConfig](https://raw.githubusercontent.com/jiangnangame/Gekota/e567741bac1524256a3817e6ee3b002ccbe92226/fail_example/ZOMBIE_SNOWPEA.ImageConfig.json)

该仓库声明 GPL-3.0，但这不等于其中 PvZ2 游戏图像资产也按 GPL 授权；资源记录未证明 EA/PopCap 游戏美术可再分发。

## 动画库对照

| 资源 | 可确认内容 | 用途边界 |
|---|---|---|
| Ice Age Weasel Hoarder Zombie 原生 PAM | `reference/pam-resources/jiangnangame-Gekota-e567741/fail_example/ZOMBIE_ICEAGE_WEASELHOARDER.PAM`；397 帧、70 张图像，标签含 `weasel_die`、`weasel_shock`、`weasel_burn`；已有配图映射记录。 | 可参考命名和不同状态的组织方式；角色不同，不能视为雪豌豆的受击动画。来源和映射细节见同目录 `SOURCE.md`。 |
| `BasicZOMBIE` DragonBones 资源 | `reference/pam-resources/pvzge-actors-462f116/actors/zombies/BasicZOMBIE.json` 使用 `BasicZombie` armature；骨架 `skeletons/24cb35cd-c835-47b0-8cb7-2a3e56fda47b.json` 含 `Idle`、`Eat`、`Death`、`Walk`，`Death` 为 36 帧（30 fps）；骨架还定义 `head`、`arm` armature。 | 仅作普通僵尸的结构/死亡片段参考，不是 PAM，也没有 `Hit` clip；头、手的独立 armature 定义本身不证明死亡时会掉落。原始导出来源和归属说明见 `reference/pam-resources/pvzge-actors-462f116/SOURCE.md`。 |

## 调查边界

- 本轮没有新增下载；相关 PAM、配套图集、ImageConfig、已裁切 PNG 和索引均已在仓库中。
- 帧标签、命令和组合部件来自现有转换 JSON 与动画库索引；本轮未逐帧渲染验证视觉效果，也未验证 Godot 播放器对 `die` / `particles` 标签的运行行为。
- 若主 agent 接入死亡播放，应在目标角色实例中检查结束时的拆件效果与移除时机；受击动画资源缺口可按本报告结论单独处理。
