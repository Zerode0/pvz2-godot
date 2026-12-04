# DragonBones 基线外资源来源

本目录下存在两份互补调查成果：`gardendless-plus-art/` 保存 Art 公开提交的 494 组非角色骨架/图集目录；`runtime-export/` 是同一任务的并行 PVZGE 原生 Prefab 导出，配有按实际 Cocos atlas 引用取得的 PNG。两批存在重叠，勿累加计数。逐对象索引入口见 `index.json` 和 `runtime-export/verified-index.json`。

- 仓库：[PVZ2 Gardendless Plus Art](https://github.com/PVZ2-Gardendless-Plus-Team/PlantsVsZombies2GardendlessPlus.Art)，固定提交 `ecbcf8bf50d7a72fe47d744958b66ace1144ad0c`。
- 收集日期：2026-11-11。
- 来源目录：项目根的 `_index.json`、`projectiles_*`、`rigs_*`、`lawns_*`、`worldmaps_*`、`tombstones_*`、`tiles_*`、`tileliquids_*`、`dinosaurs_*`、`vases_*`、`pinatas_*`、`resouce_prefabs_*`。
- 本地位置：`reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/<源目录>/skeleton.json` 和 `atlas.json`；逐文件来源 URL、Git blob SHA、SHA-256、角色组和动作记录于 `index.json`。
- 数量：494 组 JSON 对，内容哈希去重为 270 份 skeleton 和 270 份 atlas；没有原生 PAM。
- PVZGE 实际 Prefab 子集：384 个对象描述、190 份骨架、190 份图集、191 张真实纹理；92 份骨架此前不在植物/僵尸/护甲库。详见 `runtime-export/SOURCE.md`，来源固定提交 `462f1161d5a29423409002936f2e05f1c24ac630`。
- 文件类型：Gardendless 从 PVZGE build 提取的 DragonBones 5.5，不是原版 PopCap PAM。
- 纹理：Art `_index.json` 提供候选 UUID，索引标注候选是否存在于源树；本次未下载/验证 PNG。正确映射须通过固定 PVZGE 构建中的原生 Cocos `dragonAtlasAsset.texture.image.nativeUrl` 核对。
- 版权：仓库 README 与 COPYRIGHT.md 说明美术归 PopCap Games、PopCap Games (Shanghai) 与 Electronic Arts，Art 仓库不许可这些素材。仓库代码许可不适用于提取的游戏美术；本地调查数据仅作为项目开发参考。
- 复现：从仓库根运行 `python -X utf8 reference/pam-resources/additional-animation-research-20261111/dragonbones/fetch_art_catalog.py`。脚本读取固定 Git tree，下载所有非植物/僵尸/护甲骨架与 atlas JSON，核对 Git blob SHA，并生成 JSON 索引。已有 PVZGE 角色、地图与加载花库路径见索引 `related_local_libraries`。
