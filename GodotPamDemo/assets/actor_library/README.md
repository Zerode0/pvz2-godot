# 组合角色动画库

来源为 `reference/pam-resources/pvzge-actors-462f116/` 保存的 Gardendless / PVZGE 提交 `462f1161d5a29423409002936f2e05f1c24ac630`，来源网址及素材说明沿用该目录 `SOURCE.md`。纹理按原 PNG SHA-256 命名共享；角色动画由缓存的官方 DragonBones core 5.6.200 离线求值，Godot 不解析 DragonBones 文件。

重建命令（仓库根）：

```powershell
node Tools/compile_actor_library.mjs
python -X utf8 Tools/prepare_actor_icons.py
```

只重建角色目录、组合及图标而原骨架未变化时，第一条可加 `--reuse-rigs`。输出是游戏工程素材准备，不执行游戏导出或安装包构建。

当前完整来源有 793 个角色/展示变体/护甲 Prefab，编译为 587 个共享 rig、3898 段动作。目录包含 233 个具名植物、388 个具名僵尸及其展示变体，原有实战 PAM 定义保留；其他原生 PAM 由目录 includes 引用。`manifest.json` 保存每项来源、85 项护甲组合及源数据警告。

## 数据接口

- `data/actor_library.json` 是 schema v1 角色目录。新增植物使用 `behavior: "display"`，`animation_test` 标记动画测试内容；它们不因此自动获得原作特殊技能。
- `actors/*.json`：`sampled_actor_v1`，包含默认动作、脚底原点 `origin`、初始包围盒 `bounds`、主体索引 `primary_component` 和组件数组。每个组件保留原 Prefab 的组合变换、可见状态和播放倍率。
- `rigs/*.json.gz`：标准 gzip 压缩 UTF-8 JSON，`sampled_rig_v1`。含原帧率 `fps`、共享图集 `textures`、插槽名称和动作字典。`clips[name].frames[frame]` 是按绘制顺序排列的部件快照，每项含插槽、纹理索引、裁片矩形、完整仿射矩阵、颜色、旋转和叠加混合标记。`events` 保留官方帧/声音事件。
- `clips[name].bones[bone][frame]` 保存源 socket 骨骼矩阵。护甲组件的 `attach: {component, bone}` 指向主体组件及 socket，最终矩阵为 `主体组件矩阵 × 本帧 socket 矩阵 × 护甲组件矩阵`。使用实际 `ZombieProps.StartingArmors` 对应，海滩路障/铁桶沿源逻辑使用 `coneSOCKET`，其余使用 `armorSOCKET`。
- `icons/*.png` 是 192×192 透明底完整首帧组合图，仅用于卡牌；`previews.json` 是图标工具的可复现输入。

## 已核对的来源特例

- DragonBones 的首次纹理查找使用骨架缓存名；编译器把骨架和配套图集注册在同一键下。
- Modern Zomboss 缺失的 `wheelRolling` 和 Sky BattlePlane 缺失的 `backFire_blue` 由本地其他骨架内同名子骨架补齐，并使用各自真实配套图集；具体来源记录在 manifest。
- Spider Zomboss 的 Spawn 开始两帧把父骨骼缩放到零，官方 `inheritScale=false` 路径产生未定义矩阵；这些无面积子树在该姿势跳过，随后按官方求值正常显示。
- KongfuBronzeStatue 唯一的静态 Sprite 是 `health_shower` UI 血条，运行时使用游戏统一血条。
- 来源仍存在重复槽/骨骼（Grimrose、AilMint）、Caulipower 引用不存在的 `FoodLoop` 动作，以及埃及 Boss 引用本地不存在的 `snowyBase` 子骨架。前述记录保留在 manifest，未伪造缺失内容；对应角色主体与已有动作均保留。
