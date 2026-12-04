# 非角色动画实际构建导出

- 来源：https://github.com/Gzh0821/pvzge_web/tree/462f1161d5a29423409002936f2e05f1c24ac630
- 本地输入：`reference/research/pvzge_web-readonly/docs/`，已核对 Git HEAD。
- 日期：2026-11-11。
- 格式：DragonBones JSON、原图集和 PNG，不是原生 PAM。
- 方法：复用 `Tools/export_actor_animation_library.py` 的 Cocos 原生资源导出方式；逐 Prefab 读取组件和层级，沿 `dragonAtlasAsset.texture.image.nativeUrl` 取得真实配图。

`index.json` 保留原始导出清单、来源、文件 SHA-256、源 PNG URL 和失败项；`actors/` 保留 Prefab 层级；`skeletons/`、`atlases/` 按 UUID 保存，`textures/` 按内容哈希保存。`verified-index.json` 补充逐对象骨架、图集、纹理、动作名称及帧数。固定提交内的 Prefab 与资源 UUID 是原生 bundle 定位依据。

2026-11-11 按用户要求清理重复图片：191 张纹理中的 98 张与已有角色库逐字节一致，两个索引已改指 `pvzge-actors-462f116/textures/` 原件，本目录仅保存 93 张新纹理，释放 77,145,484 字节。复现脚本也会优先复用哈希一致的原件。

扫描 427 个 Prefab，保存 384 个含 ArmatureDisplay 的对象；其中 383 个具有有效骨架，合计 478 个有效组件，使用 190 份骨架、190 份图集与 191 张纹理。相对已有角色库，98 份骨架共享，92 份此前未收录。278 个投射物中 228 个具有多帧动作；草坪多为单帧状态。

主会话检查文件 SHA-256、PNG 可读性、armature 名和全部 190 对 atlas 边界。7 个 Prefab 的 10 个组件没有赋予 skeleton/atlas，已保留 warnings；`GreenLAWN` 没有有效骨架。28 个世界地图因本地源 PNG 缺失导致 Cocos 4930 加载失败，保留在 failures，不计入保存条目。此前的常规地图成果位于 `reference/world-map/`。没有修改用户工作区中已缺失的素材。

两份带换行 JSON 在初次落盘时被 Windows 换行转换，已按实际保存的字节校正 SHA-256，并保留 `serialized_payload_sha256`；复现脚本使用原导出工具的 `write_bytes`。

复现入口（只输出 reference 资源，不构建游戏）：

```powershell
python -X utf8 reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/export_additional_animations.py
```

需要项目既有 Playwright、Pillow、Edge 和固定版本本地构建。子 agent 环境启动 Edge 失败，本次由主会话成功完成导出。导出结果未逐个在 Godot 渲染验收。

原游戏美术归 EA/PopCap，Gardendless 社区扩展保留来源归属。代码仓库许可不自动覆盖其中的美术。
