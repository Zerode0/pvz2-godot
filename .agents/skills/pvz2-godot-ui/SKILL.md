---
name: pvz2-godot-ui
description: "修改 Godot 关卡 HUD、卡槽、图标尺寸和排版时使用，复用已有 UI 接口及实测修正。"
---

# Godot 界面

测试关卡原版 UI 子集在 `GodotPamDemo/assets/ui/sandbox/`，由 `Tools/prepare_sandbox_ui_assets.py` 从原图库准备，逐图来源见 `sources.json`。共享样式 `scripts/development/sandbox_ui_style.gd` 提供 `paper()`、`card(button)`、`button(button, brown)`、`palette_theme(font)`。植物横卡底与僵尸金属框用于图片区，纸色框承载中文文字。实际遇阻：225×130 原按钮直接九宫格压至30高会夹扁边角；先等比缩至69×40，再用7像素边距恢复正常。侧栏四行卡片使用100高、间距6、底部内距18；回归检查面板不超610高且状态行落在纸边内。`Verify -Suite sandbox` 在实际窗口输出 `Artifacts/development-sandbox/sandbox.png`、`sandbox-zombie.png`、`sandbox-library.png`，最后一张通过实际卡牌接口摆放七种植物与普通/路障/铁桶三种僵尸。

地图验证实测修正：注入通过 get_global_transform_with_canvas() 算出的视口坐标时，root.push_input(event, true) 避免再次 stretch；默认参数曾使 headless 的滚轮和点击坐标错位。地图和植物预览验证均使用此接口。

团队测试关卡 `scenes/development_sandbox.tscn` 复用正式关卡的节点契约与 `FrontyardLevel`，使用独立背景和 `scripts/development/sandbox_hud.gd`。`development_sandbox.gd` 从 `data/actor_library.json` 生成植物/僵尸图像卡牌，每页 8 张；`set_filter(query, group)`、`show_page(index)`、`select_actor(group, kind)` 和 `place_selected(cell)` 提供操作入口。右侧通过 `ActorAnimationFactory.create(definition)` 保留一个独立预览播放器，动作菜单读取完整 `clips`。共享接口与命令见 `docs/开发测试关卡.md`。

正式关卡与开发测试关卡接收左键点击时使用 `get_canvas_transform().affine_inverse() * event.position`，将事件中的视口坐标转为棋盘、阳光拾取共用的画布全局坐标；读取系统鼠标位置会使 headless 注入点击落到错误格子。测试在改变 Container 子控件后等待布局帧，再按实际矩形中心注入。

植物卡片预览/图鉴见 `../pvz2-plant-preview/SKILL.md`；入口 `scenes/plant_preview.tscn`，地图通过 `WorldMapScreen.open_plant_preview()` 嵌入并保留原状态。完整架构与数据契约见 `GodotPamDemo/docs/plant-preview.md`。

入口：`GodotPamDemo/scripts/level/level_hud.gd`；现成接口 `_panel`、`_text`、`_image`、`_button`。

登录页：`GodotPamDemo/scenes/login.tscn`，在 `ReferenceCanvas` 下用 Godot 原生节点编辑背景、按钮、文案及样式。根节点 `next_scene_path` 控制 Play 目标；关闭 `navigate_on_start` 并连接 `start_requested` 可接管导航，`action_requested` 提供其他按钮接口。坐标基准 1024×640，`scripts/ui/login_screen.gd` 自动等比适配窗口。

Gardendless 主场景在 resources bundle 的 `config.json` 中索引0、pack `import/09/09ec05540.json`。参考网页可用 Python Playwright `chromium.launch(channel="msedge", headless=True)` 运行本机 Edge；通过网页原生 `System.import("cc")`、`assetManager.getBundle("resources").loadScene("mainScene", callback)` 获取真实 Node、SpriteFrame 及九宫格元数据。当前接口与来源见 `assets/ui/login/SOURCE.md`。

实际遇阻：TextureRect 图标按纹理原尺寸挤出卡槽。有效顺序是先设置 `expand_mode = EXPAND_IGNORE_SIZE`，再赋 texture、加入父节点，最后设置 position/size；已实现在 `_image()`。

过场接口：`GodotPamDemo/scenes/scene_transition.tscn` 为自动加载的 `SceneTransition`，在 AnimationPlayer 编辑 `fade_out` / `fade_in`；调用 `SceneTransition.change_scene(path)`，可监听 `transition_finished` 与 `transition_failed(path, error)`。默认 1 秒黑色遮罩；后台读取期间播放加载花 `Spawn / Idle / Leave` 并屏蔽输入，失败保留原场景。花的位置由 `Overlay/FlowerAnchor` 编辑，根节点 `flower_scale` 默认 0.2，按 1024×640 界面基准等比适配。

- 关卡卡组入口：`LevelHUD.build(definitions, title, deck)`，`deck: Array[String]` 来自关卡 JSON；原三卡布局沿用，新增牌组数量时同步处理排版。
- 金手指工具栏：`LevelHUD.build_powerups(definitions, order, rect, mints)` 与 `refresh_powerups(snapshot)` 在正式关卡右下角（`Rect2(1080, 742, 334, 96)`）及沙盒顶栏中间（`Rect2(518, 77, 304, 126)`）渲染 5 槽按钮（`Q/W/E/R/T`）、冷却遮罩、简短施放提示（`hint`）与悬停说明（`description`）；`T` 槽动态显示 `equipped_mint` 图标与冷却，右上角“换薄荷”按钮及 `Y` 键开关 7×2 的 14 薄荷选择浮层（`mint_picker_panel`，正式关在上方、沙盒在下方，打开时置顶于普通面板之上且位于 `modal` 之下），`toggle_mint_picker()` / `close_mint_picker()` 供快捷键与取消/重开调用。实测：`ProgressBar` 默认字体最小高度会把 5px 倒计时条撑高溢出，改用 `ColorRect` 轨道/填充条；沙盒高面板（`paper_panel` 九宫格边距 22px）将倒计时条上移至 `rect.size.y - 26` 落在纸面内。
- 关卡状态读取：`LevelSession.get_run_state()` 返回独立快照，现有 `LevelHUD.refresh(session)` 已使用它。鼠标种植预览与实际种植共用 `check_placement(kind, cell)`；玩家操作入口为 `select_plant`、`set_shovel`、`set_paused`、`set_speed`。参数与返回字段见 `GodotPamDemo/docs/runtime-interfaces.md`。
- 取消当前工具调用 `LevelSession.cancel_selection()`，将 `selected` 清空并退出铲子；空选择不显示种植预览或卡片高亮。右键由 `FrontyardLevel._input()` 在 GUI 前处理：原先 `_unhandled_input()` 的右键会被卡片/按钮吞掉，而且仅 `set_shovel(false)` 会保留种植选择。开发关卡同时清空 `selected_actor`，再次点击同一卡牌即可恢复；`reset_level()` 通过 `select_actor("plants", selected)` 同步恢复默认选择、卡牌分组、高亮和详情预览。

地图入口：`GodotPamDemo/scenes/world_map.tscn`，`WorldMapScreen.catalog_path` 默认 `data/adventure/worlds.json`；各世界引用独立地图 JSON，节点 `scene`、`level_id`、`requires` 连接实际关卡与通关状态。`MapPanView` 复用裁剪拖动视口，接口为 `pan_to`、`tapped`、`position_changed`、`gesture_finished`；`WorldMapCanvas` 实例化原生岛屿场景并裁剪装饰、更新视差及暂停屏幕外动画；`MapLevelButton` 表示选择、锁定及完成。`ReferenceCanvas` 以 1024×640 编辑标题、视口和详情。

世界/选关页右上角的 `PlantPreviewButton` 打开植物图鉴，`DevelopmentSandboxButton` 通过 `WorldMapScreen.open_development_sandbox()` 切换到 `development_sandbox_scene_path`；测试关卡的“返回地图”仍由正式 `LevelHUD.map_requested` 接口处理。

`frontyard_map.tscn` 继承同一场景、`initial_view = LEVELS`，供关卡直接返回。`LevelHUD.map_requested` 连接 `FrontyardLevel.return_to_map()`，目标由 `map_scene_path` 指定。`AdventureProgress` 使用 ConfigFile 保存地图位置/选择和通关 ID；胜利由 `FrontyardLevel.map_level_id` 记入。`progress_path` / `map_progress_path` 为空时共用 `AdventureProgress.active_profile_path`，测试替换该路径隔离存档。

真实地图准备接口：依次运行 `python -X utf8 Tools/export_world_map_reference.py`、`node Tools/sample_world_map.mjs`、`python -X utf8 Tools/prepare_adventure_maps.py`；输入为只读 Gardendless 网页及已缓存官方 DragonBones core，输出 `reference/world-map/`、`data/adventure/`、`assets/ui/adventure/`，其中 `rigs/*.tscn` 是按原帧率生成、可复用的 Sprite2D/AnimationPlayer idle 场景，恒定属性直接保存在节点。来源见后者 `SOURCE.md`。

地图验证：Godot 执行 `--path GodotPamDemo --script res://scripts/tests/verify_world_map.gd`，涵盖实际鼠标/触摸、惯性/边界、13 个世界、锁定入口、进关及存档返回；截图在 `Artifacts/world-map/`，加 `-- --maps-only` 跳过战斗往返。实际遇阻：返回页给地图节点 `grab_focus()` 会触发定位并覆盖已恢复的偏移，改将焦点放在开始或定位按钮。按钮九宫格复用登录 PNG 时，70 像素高按钮使用 24 像素边距并清零内容边距；60 像素上下边距会造成图纹重叠。
