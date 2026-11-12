# 全角色动画目录

开发测试关卡 `scenes/development_sandbox.tscn` 使用 `data/actor_library.json`，并通过 `includes` 合入 `data/pam_library.json`。正式关卡仍使用 `data/actors.json`。植物和僵尸目录保留源角色名，展示变体和护甲部件另有 `category` 标记。

新增角色的 `animation_test: true` 表示动画测试内容。植物 `behavior: display` 只展示动画；僵尸沿用基础行走和啃咬，未据此宣称完成各角色的特殊技能。原三株植物与雪豌豆僵尸继续使用原实战行为。

## 播放接口

`ActorAnimationFactory.create(definition) -> PamPlayer` 根据 `animation` 路径选择 PAM 资源或采样部件播放器，完成加载、比例和脚底原点设置。返回的实例提供相同的 `clips`、`play_clip(name, loop)`、`seek_frame(frame)`、`advance_seconds(seconds)`、`animation_command`、`clip_finished` 和受击闪光接口。实体继续由关卡时钟推进，预览使用独立实例。

- PAM：`PamAnimationAsset` + `PamPlayer`，资源由现有 WASM 解码和编译。
- DragonBones：`SampledActorPlayer`，官方 DragonBones core 在离线工具中求值；Godot 只读取工程自定义的显示列表，不解析原骨架格式。
- `SampledAnimationData` 用弱引用缓存共享 JSON 数据和纹理。播放器释放后，无其它持有者的数据也可释放。

## 采样资源契约

`sampled_actor_v1` 保存 `default_clip`、`origin`、`bounds` 和 `components`。每个组件指向一个共享 `sampled_rig_v1`，保留源节点的仿射 `transform`、`visible`、`default_clip` 和 `time_scale`。护甲组件的 `attach: {component, bone}` 使用主体当前帧的骨骼矩阵组合自身变换。

共享 rig 使用 `.json.gz`，由标准 gzip 解压，再交给 Godot JSON 读取。它保存 `fps`、纹理路径、插槽名与每个动作的逐帧有序显示列表。显示部件包含插槽、纹理、区域、仿射矩阵、颜色及加法混合。动作的 `events` 保存源帧事件，`bones` 保存组合护甲需要的实际骨骼锚点。实例的帧号、播放状态和材质各自独立。

组合动作按同名（忽略大小写）选择组件动作，组件没有该动作时使用自身默认动作。UI 枚举全部可用动作供检查；角色的战斗动作由 definition 选择。

## 准备与来源

从仓库根执行 `node Tools/compile_actor_library.mjs`，随后 `python -X utf8 Tools/prepare_actor_icons.py`，准备本地 DragonBones 库和整体卡图。PAM 准备方法见 `assets/pam_library/SOURCE.md`。这些命令准备工程源素材，不导出游戏。

源文件、角色对应、警告和数量见 `assets/actor_library/manifest.json` 与该目录的来源说明。完整原始素材保留在 `reference/pam-resources/`。测试场景的 `assets/level/sandbox_frontyard.png` 复用仓库已有 Frontyard 合成图，原合成步骤见 `Tools/prepare_scene_assets.py`；独立测试场景复用现有草坪坐标和实体系统。

全目录运行检查：`Tools/project.ps1 Verify -Suite actor-library -Headless`，逐一加载全部目录项和各动作首、中、末帧，成功标记 `ACTOR_LIBRARY_OK`。卡牌输入与关卡操作检查见 `Tools/project.ps1 Verify -Suite sandbox`。
