# 植物落地与尺寸检查

项目规则见 AGENTS.md。实际目录是 `GodotPamDemo/data/actor_library.json`（包含 `pam_library.json`），实际实体由 `LawnPlant.configure` 和 `ActorAnimationFactory` 创建。草坪格子为 81×108，脚点在格子底边上方9像素；阴影由 `LawnUnit` 创建。

检查实际实体连同阴影，按固定倍率显示草坪格子，不按角色包围盒各自缩放缩略图。记录每个 ID，核对底部/根部与阴影中心、阴影宽度、角色在格子中的尺寸、原本悬浮与地生的区别。侧伸茎叶、攻击配件和发光特效不应单独决定根部中心。对待机运动或可疑姿势再看中段/末段，静态截图不用于声称动作全程正确。

本轮画面与机器清单位于 `Artifacts/plant-visual-review/`。两位审阅者按按 ID 排序的固定索引分段，每个角色一条记录：`id`、`status`、`observation`，需要修正时增加 `visual_offset`（显示后像素）、`display_scale_multiplier`、`shadow_offset`、`shadow_scale`、`shadow_visible` 中实际必要的字段。不同审阅者写独立 JSON/Markdown，交由主 agent 合并；明确区分整体机制问题与个别角色问题。

保持源动画/图集不变；修正配置需要可复现、可被正式实体和测试预览共用。主 agent 合并并复看改后画面。当前死亡/受击接入由另一 agent 修改实体生命周期，视觉检查 agent 不同时改该路径。
