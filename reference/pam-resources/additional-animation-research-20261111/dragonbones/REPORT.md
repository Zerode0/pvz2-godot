# 基线外 DragonBones 动画调查

调查日期：2026-11-11。调查范围是植物、僵尸、护甲基线之外的投射物、NPC、UI、特效、地图和场景对象。没有修改游戏场景或玩法。本会话没有可调用的 subagent 工具；共享工作区中已有并行完成的 PVZGE 原生导出，已与 Art 目录清单合并核对。

## 结论

本方向保存了两批互补数据，不能相加统计：

- **PVZGE 实际构建导出**：384 个非角色 Prefab 描述，190 份骨架、190 份图集、191 张按原 Cocos 纹理引用取得的 PNG；383 个描述带有效骨架。190 份骨架中 98 份已在角色库，**92 份此前不在角色库**。逐对象动作和帧数见 [`runtime-export/verified-index.json`](runtime-export/verified-index.json)。
- **Gardendless Plus Art 补充目录**：固定提交 `ecbcf8bf50d7a72fe47d744958b66ace1144ad0c` 中另找到 494 套骨架与图集 JSON，全部保存在 `gardendless-plus-art/`。逐目录索引每条包含本地/来源路径、固定版本、Git blob SHA、SHA-256、armature 和动作名。共解析 5,119 条 armature 记录和 14,381 条逐 armature 动作名记录；按文件内容哈希去重后为 270 份不同骨架 JSON、270 份不同图集 JSON，动作名字符串去重后为 990 种。它与 PVZGE 导出及旧资源库有重叠。

| 类别 | Art 骨架/图集目录 | PVZGE 实际 Prefab 导出 | 内容 |
|---|---:|---:|---|
| 投射物 | 277 | 278 | 豌豆、卷心菜/西瓜、玉米、星星、回旋镖、雪球、地刺、僵王导弹、割草机、爆炸与粒子等。Prefab 可能同时带有投射物、植物、粒子等多个 armature。 |
| 通用 Rig | 70 | 未纳入 Prefab 扫描 | NPC、Almanac、旅行日志、卡片/传送带、铲子、阳光、植物能量槽、暂停菜单、关卡节点、粒子/环境效果等。 |
| 草坪 | 47 | 47 | 各世界战场、夜景、前院主题及行/草皮动画。 |
| 世界地图 | 28 | 28 个 Prefab 加载失败 | 13 个常规主题及 13 个 Epic 世界地图骨架/图集。常规地图另有已核实成果。 |
| 墓碑/场景物件 | 23 | 23 | 世界主题墓碑、冰块、冲浪板、街机、帐篷等。 |
| 地砖 | 20 | 20 | 巨石陷阱、轨道、坑洞、水坑、滑轨、雷电陷阱等。 |
| 资源 Prefab | 13 | 未导出有效 Rig | 粒子、植物、投射物、场景、声音等资源包。Art 中部分为共享大骨架。 |
| 液体 | 6 | 6 | 黄油、果冻、黏液、熔岩、树液等。 |
| 恐龙 | 5 | 5 | Ankylo、Ptero、Raptor、Stego、Tyranno。 |
| Piñata / 花瓶 | 5 | 5 | 两套 Piñata 和三种教程花瓶。 |

常见可用动作例子：

- `projectiles_Pea0PRJ` 的 `par0/par1` 有 `Play/Play1/Play2`，豌豆 armature 有 `Idle`；`projectiles_Bowling0PRJ` 还含 Bowling Bulb 的 `FoodLoop/FoodShoot/Load*/Shoot*` 和滚动/爆炸部件。
- PVZGE 实际导出按 clip 帧数核对出 278 个投射物 Prefab 中有 228 个含多帧动画；其余对象不能仅凭 Prefab 存在就视为有可播放时间轴。
- `rigs_NPCAnimate_CrazyDave` 含 `Idle`、多档 `Say_*`、`Enter/Exit`、拿出/吃玉米卷动作；Winnie 有进出场、待机和说话动作。`ZombossIcon` 另有图标动作。
- UI/交互 Rig 包含 `rigs_AlmanacPages`（翻页、选中、图鉴属性页与货币堆叠状态）、`rigs_TravelLog`、`rigs_SeedPacker_Card`、`rigs_Shovel`、`rigs_PlantFoodSlot`、`rigs_Pause`、`rigs_GiftboxAnimation`、`rigs_UIAnimate_Lock` 等。
- 特效包含植物能量、火焰、护盾、龙卷风、烟雾、闪电、门户、阳光、飞溅、墓碑生成、僵尸灰烬和僵王关卡节点效果。多个动作在投射物和场景 Rig 内作为子 armature。
- 恐龙、液体、墓碑、草坪及地砖不只是静态图：例如 Raptor 有 `Walk/Kick/Turn` 及受魅惑变体；Lava Guava 液体有 `FoodStart/FoodLoop/FoodEnd/Water` 与熔岩、气泡子动画；埃及墓碑有 `Spawn` 和粒子动画。

## 对本地 PVZGE 清单的交叉核对

交叉核对来源是 `reference/research/pvzge_web-readonly/docs/assets/resources/config.json`，固定构建 `462f1161d5a29423409002936f2e05f1c24ac630`。按 Prefab 路径比较，PVZGE 实际导出覆盖 278 个投射物、47 个草坪、23 个墓碑、20 个地砖、6 个液体、5 个恐龙、3 个花瓶和 2 个 Piñata。Art 目录在这些类别中分别有 277、47、23、20、6、5、3、2 套骨架/图集对。特别是 `projectiles/ElectricPeaMGPUGPRJ` 虽无 Art 独立目录，但已出现在 PVZGE 实际导出中。Art 有 28 套地图目录；PVZGE 源构建的对应 Prefab 因缺少本地源 PNG 未成功导出。15 个资源 Prefab 中，`WorldMapsRP`、`ZenGardenRP` 没有独立 Art Rig 目录，13 套有目录的资源 Rig 也未进入实际 Prefab 导出条目。

本地已有 [`reference/world-map/`](../../../world-map/) 的实际地图 Prefab、Rig 和贴图引用导出，以及加载花的正确配图 Rig [`original-loading-flower/`](../../original-loading-flower/)。索引的 `related_local_libraries` 指向这些现有文件，未重复复制。已有 PAM 库 13 项也未重复调查；新原生 PAM 属于并行方向。

## 配图与验证状态

Art 的新增骨架和图集都来自固定提交真实文件，并与 Git tree blob SHA 校验；所有 JSON 成功解析，未发现缺失 atlas。Art `_index.json` 给出 494 条 PNG 映射线索，其中 493 条指向该提交中存在的 PNG，共 262 个不同 PNG 路径。它们仅作为 `texture_candidates` 写入 Art 索引，没有下载或标成已配对：仓库索引曾把加载花指向布局错误的图片，`rigs_ParticleAnimate_MintFX` 也被指向同一个 UIAnimate PNG。

另一路 PVZGE 导出通过 Cocos 原生 `dragonAtlasAsset.texture.image.nativeUrl` 取得 191 张实际 PNG。其 `SOURCE.md` 记录 571 个骨架/图集/纹理文件哈希核验、190 对 atlas 边界检查均通过；`verified-index.json` 记录 10 个未赋资源组件警告（集中于 7 个 Prefab）、`GreenLAWN` 无有效骨架，以及 28 个地图 Prefab 的加载失败。我们本轮复核这批 571 个文件的 SHA-256 均通过。资源仍未逐个在 Godot 画面验收。新增 Art 目录的 PNG 候选仍需按原 PVZGE 引用链核对；已有地图和加载花的正确配图结论沿用各自 `SOURCE.md`。

## 来源和后续

- DragonBones/Prefabs 来源：`PVZ2-Gardendless-Plus-Team/PlantsVsZombies2GardendlessPlus.Art` 固定提交 `ecbcf8bf50d7a72fe47d744958b66ace1144ad0c`；抓取脚本为 [`fetch_art_catalog.py`](fetch_art_catalog.py)。完整归档与版权说明见同提交 README、COPYRIGHT.md 链接和 `SOURCE.md`。
- PVZGE 实际构建配图导出：[`runtime-export/verified-index.json`](runtime-export/verified-index.json) 与 [`runtime-export/SOURCE.md`](runtime-export/SOURCE.md)，来源固定构建 `462f1161d5a29423409002936f2e05f1c24ac630`。它包含 92 份此前未在角色库的骨架和真实 PNG 引用；与 Art 数据集不累加。
- 资源属 PopCap Games、PopCap Games (Shanghai) 与 Electronic Arts；该 Art 仓库明确不授予这些美术资源许可，代码许可不能扩展为素材许可。
- 下一步配图时按索引的候选 UUID 查本地 PVZGE 原生 Cocos API `dragonAtlasAsset.texture.image.nativeUrl`，再核验 atlas 尺寸、区域和图像后才标记为完整配套资源。
