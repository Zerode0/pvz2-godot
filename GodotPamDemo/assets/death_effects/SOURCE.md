# 僵尸化灰／电击死亡替代资源来源

由 `node Tools/compile_death_effects.mjs` 使用项目缓存的官方 `dragonBones-core.js` 离线编译生成，供 `SampledActorPlayer` 通过 `death_responses` (`mode: "replace"`) 调用。

## 通用僵尸灰烬贴图（从固定 PVZGE Cocos 资源链核对并复制）

来源构建：`Gzh0821/pvzge_web@462f1161d5a29423409002936f2e05f1c24ac630`（本地镜像 `reference/research/pvzge_web-readonly/`）。

- `zombie_ash_tough_tex.png` <- `reference/research/pvzge_web-readonly/docs/assets/resources/native/4f/4f288b06-0427-484d-91e5-712bf41b1b19.png`（Cocos 映射：import/06/06b8259f5.json (uuid 4f288b06-0427-484d-91e5-712bf41b1b19@6c48a)；SHA-256: `2e67ad4f5635b7128e3537902f02ca9e61ade48e31f12a9fb6dafff0c2e4dd24`）
- `zombie_ash_gargantuar_tex.png` <- `reference/research/pvzge_web-readonly/docs/assets/resources/native/f8/f861ec89-2ec5-45f6-9c33-14676edf2dba.png`（Cocos 映射：import/05/0506b3b5c.json (uuid f861ec89-2ec5-45f6-9c33-14676edf2dba@6c48a)；SHA-256: `7776b6770f2dc7b697ef12da04214adfea0248f320458eb938e7c8cd183761ba`）

其余 12 套角色专属灰烬（Allstar、Balloon、SportzBalloon、Bug、Chicken、ChickenPumpkin、Turkey、Jane、Parrot、Pelican、Seagull、Weasel）直接复用已入库的 `GodotPamDemo/assets/actor_library/textures/` 共享图集，无重复图片。

## 已编译替代效果（16 套）

| 效果 ID | 骨架 Armature | 尺寸 Bounds | 动作与源帧事件 |
| --- | --- | --- | --- |
| `ash_normal` | `Normal` | `-86.89996, -232.0802, 185, 265` | PlayFloor(71f:die@70), PlaySky(51f:die@50), Shock(30f:ash@29) |
| `ash_tough` | `Tough` | `-102.0485, -280.7592, 241, 312` | PlayFloor(71f:die@70), PlaySky(51f:die@50), Shock(30f:ash@29) |
| `ash_imp` | `Imp` | `-83.5785, -165.0919, 137, 183` | PlayFloor(72f:die@71), PlaySky(51f:die@50), Shock(30f:ash@29) |
| `ash_gargantuar` | `GargantuarAsh` | `-192.35702, -403.67284, 371.07462, 449.70534` | PlayFloor(71f:sound@0,die@70), PlaySky(50f:die@49), Shock(30f:ash@29) |
| `ash_allstar` | `ash` | `-123.6206, -262.25602, 229, 299.68682` | PlayFloor(71f:die@70), PlaySky(51f:die@50), Shock(30f:ash@29) |
| `ash_balloon` | `Ash` | `-176.43166, -576.61314, 551.18052, 576.96413` | PlayFloor(71f:die@70), Shock(30f:ash@29), PlaySky(50f:die@49) |
| `ash_sportz_balloon` | `Ash` | `-176.43166, -484.23138, 453.92158, 487.78662` | PlayFloor(71f:die@70), Shock(30f:ash@29), PlaySky(50f:die@49) |
| `ash_bug` | `BugAsh` | `-78.7222, -303.0502, 240.5116, 319.15605` | Shock(30f:ash@29), PlaySky(50f:die@49), PlayFloor(71f:die@70) |
| `ash_chicken` | `ChickenAsh` | `-46.85771, -89.9, 81.59052, 118` | PlayFloor(85f:birdExpl@1,die@84), Shock(30f:ash@29), PlaySky(85f:birdExpl@1,die@84), PlayFloorFried(85f:birdExpl@1,die@84) |
| `ash_chicken_pumpkin` | `ChickenAshPumpkin` | `-46.85771, -89.9, 81.59052, 118` | PlayFloor(85f:birdExpl@1,die@84), Shock(30f:ash@29), PlaySky(85f:birdExpl@1,die@84), PlayFloorFried(85f:birdExpl@1,die@84) |
| `ash_turkey` | `ChickenAsh` | `-56.56806, -104.46, 135, 122` | PlayFloor(85f:birdExpl@1,die@84), Shock(30f:ash@29), PlaySky(85f:birdExpl@1,die@84), PlayFloorFried(85f:birdExpl@1,die@84) |
| `ash_jane` | `Ash` | `-169.2006, -322.9802, 245, 355` | PlayFloor(71f:die@70), PlaySky(51f:die@50), Shock(30f:ash@29) |
| `ash_parrot` | `ParrotAsh` | `-47.97148, -63.12, 120, 93` | PlaySky(85f:birdExpl@1,die@84), Shock(30f:ash@29), PlayFloor(85f:birdExpl@1,die@84) |
| `ash_pelican` | `AshPelican` | `-103.05299, -418.5202, 322, 434.62605` | PlayFloor(84f:birdExpl@1,die@83), PlaySky(84f:birdExpl@1,die@83), Shock(30f:ash@29) |
| `ash_seagull` | `AshSeagull` | `-86.89996, -324.0471, 150, 357.2069` | PlayFloor(84f:birdExpl@1,die@83), PlaySky(84f:birdExpl@1,die@83), Shock(30f:ash@29) |
| `ash_weasel` | `WeaselAsh` | `-57.97514, -128.2734, 128, 156` | PlayFloor(71f:die@70), PlaySky(51f:die@50), Shock(30f:ash@29) |
