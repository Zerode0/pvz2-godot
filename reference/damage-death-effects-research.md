# 伤害死亡通用特效资源调查

调查日期：2026-11-11。只读资源与来源源码核对，未改游戏、未构建、未运行视觉预览。角色本体死亡片段由另一调查负责。

## 结论

已找到真正独立替换僵尸身体的灰烬／电击死亡 DragonBones 骨架；不是只能在原僵尸身上切 clip。灰烬骨架与图集区域映射完整，但 PNG 在 Art 索引中仍为候选，尚未按 Cocos 实际 atlas→texture 引用确认，因此目前不能宣称可直接运行复用。当前 verified-index 的 384 对象不含这些 rigs。

接口应同时支持角色 clip、独立死亡效果、无尸体消失，并允许独立效果选择 skeleton、atlas/texture、armature、clip、尺寸/落点、是否隐藏原身体、结束清理。电击需要 Shock→ash 事件→PlayFloor/PlaySky→die 事件→淡出链，不能只等首个 clip 结束。

## 真实死亡效果

下面目录均相对于 `reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/`，各含 skeleton.json、atlas.json。

| 目录 / armature | 帧率 | 动作与帧数 | 骨骼/槽 | 贴图状态 |
|---|---:|---|---|---|
| rigs_zombieAsh_Tough / Tough | 24 | PlayFloor 71；PlaySky 51；Shock 30 | 18/31 | 43 图片引用全部命中 atlas；PNG 候选见下 |
| rigs_zombieAsh_Tough / Normal | 24 | PlayFloor 71；PlaySky 51；Shock 30 | 18/31 | 同一 atlas |
| rigs_zombieAsh_Tough / Imp | 24 | PlayFloor 72；PlaySky 51；Shock 30 | 18/29 | 同一 atlas |
| rigs_zombieAsh_GargantuarAsh / GargantuarAsh | 30 | PlayFloor 71；PlaySky 50；Shock 30 | 16/38 | 28 图片引用全部命中 atlas；PNG 候选见下 |

Tough atlas 为 1024×512，候选 `_textures/4f288b06-0427-484d-91e5-712bf41b1b19.png`；Gargantuar atlas 为 1024×1024，候选 `_textures/f861ec89-2ec5-45f6-9c33-14676edf2dba.png`。两个 atlas 的 imagePath 都叫 zombieAsh_tex.png，不能据同名混用。候选在源树存在，本地本批没有下载验证 PNG。候选原始 URL 前缀：
`https://raw.githubusercontent.com/PVZ2-Gardendless-Plus-Team/PlantsVsZombies2GardendlessPlus.Art/ecbcf8bf50d7a72fe47d744958b66ace1144ad0c/`

实际读取的来源代码 `reference/research/pvzge_web-readonly/docs/assets/main/index.js`：`Zombie.ts` 的 playAsh 创建 zombieAshParticle_，继承世界位置、高度、深度、比例，并销毁原僵尸节点；`ZombieAshParticle.ts` 根据高度>5或水/海/天空选择 PlaySky，否则 PlayFloor，并明确单次播放。该组件处理 ash 事件重新播放灰烬，die 事件 fadeAway；骨架确实含这两个事件。说明这是身体替代效果，而非普通命中闪光。骨架原始 playTimes=0，接入须覆盖为单次或按事件退出，不能无条件沿用无限循环。

## 其他伤害类别与误判项

| 类别 | 本轮核对结果 |
|---|---|
| 爆炸、火焰致死 | 可由上面灰烬替代效果表达；本轮未证实所有伤害来源在原逻辑中的具体映射。爆炸本身应作为额外攻击效果，与尸体表现分别配置。 |
| 电击 | 上述 Shock 是真实灰烬资源的一段，并在末尾发 ash 事件；不是 ElectricPea 投射物自身 Idle。 |
| 冰冻粉碎 | 未找到确认的通用僵尸冰碎替身。IceblockZombieTOMB 的 Particle 是冰块墓碑破碎候选，不能当作已经确认的僵尸死亡动画。 |
| 碾压／吞食 | 本批未找到确认的独立通用死亡效果；应留 hide/remove 或后续专用资源入口。不能用草坪割草机 Attack 充当被碾僵尸死亡。 |
| 普通火焰 | rigs_PlantBurn / PlantBurn / Play：24fps、30帧、14骨6槽，名称与贴图为植物燃烧烟尘；PNG 仍候选，不是确认的僵尸尸体替身。 |
| EMP | rigs_EMPEffect / EMPEffect：30fps，Idle1/Idle2 各50帧，Die 25帧，5骨5槽；Die 指 EMP 效果自身结束，不能据此认定电击死亡。 |
| 通用粒子 | rigs_Particles 含 fire Spawn/Idle/Fade、Icetrap Idle/Die、Deadplant Play 等；索引 PNG 候选甚至不在源树，不能称配套完整的僵尸死亡资源。 |

原图库 `Tools/classify_source_images.py --query zombieash --limit 8` 返回0；本轮没有扩大下载。

## 来源与复用等级

已取得且可直接复用的是结构化骨架/atlas JSON 与来源记录；实际游戏使用前仍需补齐真实 PNG 并烘焙或通过既有 DragonBones 工具导入。没有取得这些效果的原生 PAM。

来源仓库 `PVZ2-Gardendless-Plus-Team/PlantsVsZombies2GardendlessPlus.Art` 固定提交 `ecbcf8bf50d7a72fe47d744958b66ace1144ad0c`。逐文件 SHA256、源路径、候选纹理 URL 已在本批 `dragonbones/index.json` 中，不另复制一套索引。来源说明见 `dragonbones/SOURCE.md`。实际源码构建提交 `462f1161d5a29423409002936f2e05f1c24ac630`。素材归 PopCap/EA，Art 仓库说明不许可美术；代码许可不代表美术授权。

下一步最小验证：只为两个 zombieAsh atlas 按原 Cocos 资源引用取真实纹理，使用既有 DragonBones core 烘焙 Normal 的 PlayFloor/Shock，检查 ash/die 事件及落脚锚点；无需下载整库。
