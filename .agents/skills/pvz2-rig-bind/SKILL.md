---
name: pvz2-rig-bind
description: "在 Godot 重建 PvZ2 角色的骨骼/拆件绑定、父子层级、枢轴与仿射变换，或排查绑定错位、镜像和层序时使用。"
---

# 角色绑定

流程：**解码结果 → 资源映射 → 实例层级 → 枢轴与图片局部绑定 → 时间轴驱动**。

接口与实际修正记录见 [references/binding.md](references/binding.md)。

PAM 的嵌套显示列表对应 Node2D/Sprite2D；角色资源配置为 `GodotPamDemo/data/animations/*.tres`。

## 批量 DragonBones 角色

`node Tools/compile_actor_library.mjs` 使用缓存官方 core 对本地完整角色库求值，输出 `assets/actor_library/actors/*.json` 组合描述和 `rigs/*.json.gz` 共享逐帧部件；`python -X utf8 Tools/prepare_actor_icons.py` 生成完整首帧卡图。原骨架未变化时可加 `--reuse-rigs`。完整数据契约、来源与实际遇到的修正在 `GodotPamDemo/assets/actor_library/README.md`。

护甲按 `features/ZombieProps.json` 的 `StartingArmors` 组合，`attach:{component,bone}` 跟随官方求值的 socket 矩阵；海滩路障/铁桶使用 `coneSOCKET`，其余使用 `armorSOCKET`。原 Prefab Cocos 节点转 Godot 的矩阵为 `[a,-b,-c,d,x,-y]`；DragonBones 部件保持原局部 Y 向下矩阵，父组件、socket 与部件按顺序相乘。
