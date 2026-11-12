# 测试关卡 UI 素材

来自本项目只读原图库 `SourceAssets/pvz2/images/` 的 1536 分辨率拆件，逐图原路径、资源 ID、图集、尺寸与 SHA-256 见 `sources.json`。使用原图，不重新绘制角色或装饰。

- `paper_panel` / `paper_card`：原图鉴统计面板与分段框，用于两侧信息区及卡牌文字底。
- `plant_packet`：原植物选卡 ready 底图，保留横向比例用于角色图片区。
- `zombie_packet`：原僵尸图鉴 ready 金属框，用九宫格适配角色图片区。
- `button_green*` / `button_brown*`：原通用按钮及按下态，等比缩至约 69×40，九宫格保留 7 像素边角，适配 30–54 高的小按钮。
- `arrow_left` / `arrow_right`：原通用绿色翻页箭头。

复现：仓库根运行 `python -X utf8 Tools/prepare_sandbox_ui_assets.py`。按钮由原图缩小，其余直接复制；原游戏素材权利属于相应权利人。
