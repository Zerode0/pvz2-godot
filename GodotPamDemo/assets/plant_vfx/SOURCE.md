# 植物投射物与攻击特效资源来源

由 `node Tools/compile_plant_vfx.mjs` 使用项目缓存的官方 `dragonBones-core.js` 离线编译生成，供 `CombatSystem` / `SampledActorPlayer` 复用。

## 贴图复用与补充

- 绝大多数特效直接复用已入库的 `GodotPamDemo/assets/actor_library/textures/` 共享图集（无重复贴图）。
- 补充复制未入库投射物图集（2 张，均来自 `verified-index.json` 已校验资源）：
  - `83c57c9fd70021c7.png` <- `reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/textures/83c57c9fd70021c76afafd0c70851896e1b59ad8470a9102729395bab972bdc6.png`（SHA-256: `83c57c9fd70021c76afafd0c70851896e1b59ad8470a9102729395bab972bdc6`）
  - `7cf98b2a5973020a.png` <- `reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/textures/7cf98b2a5973020a0127634763fe64cae7b23fd51a136f0ccee07edb1caebcfc.png`（SHA-256: `7cf98b2a5973020a0127634763fe64cae7b23fd51a136f0ccee07edb1caebcfc`）

## 已编译投射物与攻击特效（171 套）

| 特效 ID | Armature | 默认动作 | Bounds | 动作列表 |
| --- | --- | --- | --- | --- |
| `prj_pea` | `pea0` | `Idle` | `-32.2, -29.4, 64.4, 58.8` | Idle(1f) |
| `par_pea` | `par0` | `Play` | `-210.88191, -93.66185, 245.94299, 174.06222` | Play(8f), Play1(8f), Play2(8f) |
| `prj_pea_fire_yellow` | `YellowPeaPrj` | `Idle` | `-155.545, -75.6, 232.52, 158.96` | Idle(5f) |
| `par_pea_fire_yellow` | `YellowParticle` | `Play` | `-120.95537, -109.32421, 238.01532, 177.93571` | Play(10f) |
| `prj_pea_fire_blue` | `BluePeaPrj` | `Idle` | `-155.545, -75.6, 232.52, 158.96` | Idle(5f) |
| `par_pea_fire_blue` | `BlueParticle` | `Play` | `-121.54437, -104.93382, 239.1746, 173.83092` | Play(10f) |
| `prj_pea_snow` | `prj0` | `Idle` | `-161.0141, -28.5, 192.1641, 56` | Idle(20f) |
| `par_pea_snow` | `par0` | `Play` | `-78.55972, -45.00732, 120.53674, 81.2796` | Play(7f) |
| `prj_pea_primal` | `prj0` | `Idle` | `-52, -46, 104, 92` | Idle(1f) |
| `par_pea_primal` | `par0` | `Play` | `-166.72507, -85.51567, 180.70641, 168.27277` | Play(16f) |
| `prj_pea_primal_fire` | `prj0_yellow` | `Idle` | `-182.73426, -137.79522, 331.25858, 275.59044` | Idle(20f) |
| `prj_pea_goo` | `Prj0` | `i` | `-110.11186, -36.12177, 143.97586, 70.97177` | i(12f) |
| `par_pea_goo` | `Par0` | `Play` | `-210.73284, -93.09776, 241.03157, 172.40114` | Play(8f) |
| `prj_pea_shadow` | `Prj0` | `i` | `-91.4684, -20.5, 111.9684, 41` | i(7f) |
| `par_pea_shadow` | `Par0` | `Play` | `-98.53489, -100.3233, 165.358, 138.74943` | Play(8f) |
| `prj_pea_electric` | `ProjectileBig` | `Idle` | `-89.45153, -69.59798, 172.5201, 146.3216` | Idle(40f) |
| `prj_pea_electric_small` | `ProjectileSmall` | `Idle` | `-17.25856, -16.42076, 34.40322, 32.84127` | Idle(40f) |
| `par_pea_electric` | `PointerParticle` | `Play` | `-26.86, -40.59, 203.33, 81.18` | Play(10f) |
| `prj_pea_sea` | `pea0` | `Idle` | `-81.10047, -30.53, 118.11047, 64.4` | Idle(12f) |
| `par_pea_sea` | `par0` | `Play` | `-210.88191, -93.66185, 245.94299, 174.06222` | Play(8f) |
| `prj_pea_sky` | `prj0` | `Idle` | `-61.75831, -53.28872, 102.26647, 87.22932` | Idle(8f) |
| `par_pea_sky` | `par0_yellow` | `Play` | `-243.53455, -109.32421, 484.16598, 205.5848` | Play(10f) |
| `prj_pea_sling` | `prj0` | `Idle` | `-21.29635, -19.3968, 41.60226, 37.82376` | Idle(8f) |
| `par_pea_sling` | `par0` | `Play` | `-156.25996, -73.15063, 185.12537, 131.85754` | Play(8f), Play1(8f), Play2(8f) |
| `prj_cactus_thorn` | `Prj0` | `Idle` | `-21.22, -20.5, 63, 41` | Idle(1f) |
| `par_cactus_thorn` | `Par0` | `Play` | `-54.1765, -57.8466, 81.8296, 119.34796` | Play(8f) |
| `prj_citron` | `Prj0` | `Idle` | `-120.0579, -95.21845, 213.79754, 195.5493` | Idle(12f) |
| `par_citron` | `Par0` | `Play` | `-219.59764, -145.49332, 374.24585, 271.71392` | Play(40f) |
| `prj_coconut` | `Prj0` | `Idle` | `-58.61069, -87.11761, 147.77479, 175.9264` | Idle(10f) |
| `par_coconut` | `Par0` | `Play` | `-436.89544, -706.17103, 873.79128, 967.9579` | Play(20f) |
| `prj_redstinger` | `Prj0` | `Idle` | `-109.08447, -19.55377, 140.81614, 39.10748` | Idle(4f) |
| `par_redstinger` | `Par0` | `Play` | `-137.55397, -82.98322, 179.18804, 133.99819` | Play(7f) |
| `prj_puff_spore` | `prj0` | `Idle` | `-15.6, -14.4, 31.2, 28.8` | Idle(1f) |
| `prj_scaredy_spore` | `Spore0` | `Idle` | `-35.57874, -26.58241, 61.14623, 49.82534` | Idle(5f), Fade(1f) |
| `prj_sea_spore` | `prj0` | `Idle` | `-15.6, -14.4, 31.2, 28.8` | Idle(1f) |
| `prj_spore_shroom` | `Prj0` | `i` | `-38.68491, -38.78929, 77.36982, 77.57858` | i(60f) |
| `par_spore_shroom` | `Par0` | `Play` | `-230.27409, -224.74454, 477.34922, 467.9005` | Play(20f) |
| `prj_mag_grass` | `prj0` | `Idle` | `-180.5, -34, 363, 69` | Idle(4f) |
| `par_mag_grass` | `par0` | `Play` | `-193.98874, -67.69828, 310.5544, 125.48546` | Play(7f) |
| `prj_darkmatter` | `Prj` | `idle` | `-262.276, -74.6245, 379.62008, 188.11468` | idle(4f) |
| `par_darkmatter` | `RayHit` | `Idle` | `-614.69845, -603.33108, 1226.45848, 1248.53416` | Idle(20f), Die(20f) |
| `prj_dragonbruit` | `Projectile0` | `Idle` | `-121.20542, -46.32614, 153.17014, 118.7153` | Idle(8f) |
| `par_dragonbruit` | `Particle0` | `Play` | `-83.56832, -77.59537, 151.57952, 176.35818` | Play(17f) |
| `prj_anthurium` | `Prj0` | `i` | `-75.91567, -77.7317, 153.64736, 153.64613` | i(32f) |
| `par_anthurium` | `Par0` | `Play` | `-101.36013, -109.92806, 202.72001, 219.85603` | Play(14f) |
| `prj_lotorpedo` | `prj0` | `i` | `-16, -15.5, 32, 31` | i(1f) |
| `par_lotorpedo` | `par0` | `Play` | `-149.29607, -123.76732, 200.44486, 183.89848` | Play(8f), Play1(8f), Play2(8f) |
| `prj_guacodile` | `prj0` | `idle` | `-29.5, -20.5, 59, 41` | idle(1f) |
| `par_guacodile` | `par0` | `Play` | `-210.88191, -93.66185, 245.94299, 174.06222` | Play(8f), Play1(8f), Play2(8f) |
| `prj_nightshade` | `Prj_S` | `i` | `-80.21, -51.26, 168.53, 106.07238` | i(4f) |
| `prj_dandelion` | `Prj0` | `Idle` | `-67.23466, -87.66723, 135.91069, 110.77143` | Idle(60f) |
| `par_dandelion` | `Par0` | `Play` | `-172.23518, -246.4372, 344.46985, 360.37765` | Play(20f) |
| `prj_inferno` | `PrjFront` | `Idle` | `-229.21078, -239.09139, 467.07636, 315.44099` | Idle(10f), Death(20f) |
| `par_inferno` | `Par` | `Play` | `-120.95537, -146.94089, 238.01532, 215.55239` | Play(10f) |
| `prj_cranjelly` | `Cranjelly_Projectile` | `Start` | `-223.70349, -287.45157, 382.81922, 361.81827` | Start(39f), Idle0(10f), Idle1(8f), Idle2(64f) |
| `prj_boomerang` | `Projectile0` | `Idle` | `-55.46336, -33.27787, 110.92672, 66.55576` | Idle(8f) |
| `par_boomerang` | `Particle0` | `Hit` | `-116.49074, -54.22116, 168.52634, 108.4422` | Hit(9f), Hit1(11f) |
| `prj_thistle` | `prj0` | `Idle` | `-61.76, -15.6, 99, 33` | Idle(1f) |
| `par_thistle` | `par0` | `Play` | `-46.93681, -47.28972, 93.16824, 94.57988` | Play(6f) |
| `prj_star` | `Projectile0` | `Idle` | `-65.11724, -44.6814, 129.17406, 90.02847` | Idle(50f) |
| `par_star` | `Particle0` | `Play` | `-278.48044, -115.60801, 400.36675, 222.91306` | Play(19f) |
| `prj_pinkstar` | `Projectile0` | `Idle` | `-65.11724, -44.6814, 129.17406, 90.02847` | Idle(50f) |
| `prj_shootingstar` | `Projectile0` | `Idle` | `-65.11724, -63.82983, 129.17406, 128.61135` | Idle(50f) |
| `prj_rotobaga` | `prj0` | `Idle` | `-245.23046, -15.3629, 263.43744, 31.0658` | Idle(6f) |
| `par_rotobaga` | `prj0Par` | `Play` | `-60.6637, -56.02454, 81.23068, 79.94939` | Play(8f) |
| `prj_bowling0` | `Prj0` | `Idle` | `-57.29156, -61.13925, 111.4321, 122.27874` | Idle(3f) |
| `prj_bowling1` | `Prj1` | `Idle` | `-70.65057, -74.03865, 136.4416, 148.60286` | Idle(3f) |
| `prj_bowling2` | `Prj2` | `Idle` | `-84.09032, -89.81739, 161.79123, 179.63477` | Idle(3f) |
| `prj_bowling_wallnut` | `Bowling` | `Idle` | `-114.12895, -161.40661, 220.66003, 212.38589` | Idle(119f) |
| `prj_bowling_explodeonut` | `Bowling` | `Idle` | `-78.53, -139.66555, 157.06, 159.5011` | Idle(90f) |
| `prj_bowling_iceberg` | `Bowling` | `Idle` | `-71.12454, -75.90217, 140.23763, 151.80404` | Idle(3f) |
| `prj_grapeshot` | `Projectile` | `WalkR` | `-49.32454, -52.38387, 95.2412, 105.20839` | WalkR(3f), WalkL(3f), WalkU(3f), WalkD(3f) |
| `prj_cabbage` | `Projectile1` | `Idle` | `-53.07614, -53.07614, 104.81624, 106.1526` | Idle(20f) |
| `par_cabbage` | `Particle1` | `Pop` | `-104.32679, -113.99206, 206.13176, 239.05217` | Pop(17f) |
| `prj_kernel` | `Projectile0` | `Idle` | `-30.81771, -29.89538, 61.98426, 60.66385` | Idle(50f) |
| `par_kernel` | `Particle0` | `Play` | `-60.77196, -63.49777, 77.82626, 71.40918` | Play(16f) |
| `prj_butter` | `ProjectileButter0` | `Idle` | `-60.02567, -57.50846, 120.51864, 116.91517` | Idle(50f) |
| `par_butter` | `ParticleButter0` | `Play` | `-78.7661, -126.29892, 130.47955, 171.43365` | Play(16f) |
| `prj_melon` | `Projectile0` | `Idle` | `-82.16778, -91.31863, 164.33555, 182.63726` | Idle(60f) |
| `par_melon` | `Particle0` | `Play` | `-144.36419, -147.48693, 387.37716, 346.02607` | Play(15f) |
| `prj_wintermelon` | `Projectile0` | `Idle` | `-83.53332, -92.68396, 167.06664, 185.36792` | Idle(60f) |
| `par_wintermelon` | `Particle0` | `Play` | `-144.36419, -147.48693, 387.37716, 346.02607` | Play(15f) |
| `prj_cantaloupe` | `Projectile0` | `Idle` | `-84.21683, -93.36768, 168.43365, 186.73536` | Idle(60f) |
| `par_cantaloupe` | `Particle0` | `Play` | `-144.36419, -147.48693, 387.37716, 346.02607` | Play(15f) |
| `prj_pepper` | `Prj0` | `Idle` | `-133.5544, -132.82236, 267.10879, 265.64478` | Idle(30f) |
| `par_pepper` | `Par0` | `Play` | `-286.83273, -284.65304, 573.666, 484.85913` | Play(15f) |
| `prj_dusk` | `Prj0` | `idle` | `-42.55222, -40.36793, 85.3174, 82.19102` | idle(50f) |
| `par_dusk` | `Par0` | `Play` | `-149.06088, -249.78012, 291.68107, 377.28467` | Play(34f), Play2(34f) |
| `prj_apple` | `Prj0` | `Idle` | `-76.0461, -34.5, 158.86, 69` | Idle(1f) |
| `par_apple` | `Par0` | `Play` | `-148.9466, -275.86148, 363.53193, 351.12729` | Play(36f) |
| `prj_akee` | `Prj` | `idle` | `-36, -17.8, 72, 35` | idle(1f) |
| `par_akee` | `Par` | `Play1` | `-64.33736, -81.23893, 143.73684, 114.48061` | Play0(7f), Play1(7f), Play2(7f) |
| `prj_banana` | `Projectile0` | `Idle` | `-251.05362, -41.817, 349.11448, 83.634` | Idle(4f) |
| `par_banana` | `Particle0` | `Play` | `-468.06588, -512.90024, 936.25632, 718.44266` | Play(30f) |
| `prj_missiletoe` | `prj0` | `Idle` | `-126.82155, -49.14431, 153.16608, 96.476` | Idle(4f) |
| `par_missiletoe` | `par0` | `Play` | `-463.64705, -428.8724, 927.2941, 638.11136` | Play(23f) |
| `prj_snowdrop` | `Prj` | `Idle` | `-66.79148, -60.06233, 120.95733, 109.78463` | Idle(4f) |
| `par_snowdrop` | `Par` | `Play` | `-132.62179, -136.1711, 271.15145, 280.8949` | Play(15f) |
| `prj_bloomingheart` | `Prj0` | `idle` | `-57.02643, -56.83259, 114.05321, 113.66545` | idle(40f) |
| `par_bloomingheart` | `Hit` | `Play1` | `-153.64392, -236.588, 310.32394, 287.3593` | Play2(35f), Play1(35f), Play0(35f) |
| `prj_sapfling` | `Projectile` | `Idle` | `-61.21748, -53.24207, 122.43496, 106.48414` | Idle(60f) |
| `par_sapfling` | `Particle` | `Play` | `-76.28529, -123.76273, 127.99874, 168.89746` | Play(16f) |
| `prj_blastberry` | `Prj0` | `i` | `-50.70469, -50.42252, 101.40937, 100.84503` | i(60f) |
| `prj_blastberry_small` | `PrjSmall0` | `i` | `-11.5, -11.5, 23, 23` | i(1f) |
| `par_blastberry` | `Par` | `Play1` | `-197.06522, -253.35978, 402.78549, 488.27807` | Play0(30f), Play1(30f), Play2(30f), Play3(30f) |
| `prj_stickybomb` | `Prj0` | `i` | `-28.05, -20.88, 58, 36` | i(1f) |
| `par_stickybomb` | `Par` | `Play` | `-72.70662, -77.33234, 136.20887, 133.25617` | Play(32f) |
| `prj_strawburst` | `Prj0` | `i` | `-64.8226, -32.7, 100.5115, 66` | i(1f) |
| `par_strawburst` | `Par0` | `Play` | `-197.28073, -294.74323, 394.56146, 478.32806` | Play(40f) |
| `prj_meteor` | `Meteor` | `Idle` | `-458.52661, -124.75877, 695.57328, 216.61512` | Idle(6f), Break(9f) |
| `par_meteor` | `BlastParticle` | `Play` | `-259.04001, -596.16958, 518.08128, 703.06498` | Play(10f) |
| `prj_turkey` | `_chicken` | `idle` | `-83.92229, -101.86925, 130.29884, 124.90985` | idle(30f) |
| `par_turkey` | `Par` | `Pop` | `-104.32679, -113.99206, 206.13176, 239.05217` | Pop(17f) |
| `prj_holly` | `Prj` | `idle` | `-255.9545, -52.73963, 294.5454, 105.47872` | idle(12f) |
| `prj_bamboozle` | `Prj` | `Idle` | `-234.79, -14.5, 236, 29` | Idle(1f) |
| `par_bamboozle` | `Par` | `Play` | `-236.80716, -165.24128, 303.79233, 324.75976` | Play(12f) |
| `prj_caulipower` | `Prj` | `idle` | `-74.02356, -87.57706, 145.49006, 175.1536` | idle(19f) |
| `prj_atombomb` | `Prj` | `Idle` | `-121.20542, -46.32614, 153.15733, 118.7153` | Idle(8f) |
| `vfx_snapdragon_fire` | `AttackFire` | `Play1` | `-616.527, -192.36433, 665.21304, 381.55124` | Play1(25f), Play2(25f) |
| `vfx_snapdragon_ground` | `groundFire` | `Idle` | `-194.86819, -466.81853, 440.97438, 544.74839` | Idle(20f) |
| `vfx_coldsnap_ice` | `AttackPar` | `Play1` | `-842.18605, -188.31572, 932.36808, 368.8938` | Play1(33f), Play2(40f) |
| `vfx_fume_attack` | `AttackParticle` | `Play` | `-44.74967, -137.72708, 715.92607, 211.0103` | Play(18f) |
| `vfx_fume_hurt` | `HurtParticle` | `Play` | `-105.18635, -86.45384, 149.36824, 153.83852` | Play(6f) |
| `vfx_gloom_attack` | `AttackParticle` | `Play` | `-50.98613, -60.48767, 230.98327, 120.9754` | Play(18f), PlayDark(18f) |
| `vfx_gloom_here` | `AttParHere` | `Play` | `-123.47866, -21.92892, 249.912, 122.25146` | Play(18f), PlayDark(18f) |
| `vfx_gloom_vine` | `attackParticles` | `Play` | `-127.53031, -80.15748, 253.86719, 111.06126` | Play(32f) |
| `vfx_laser_muzzle` | `shoot` | `Play` | `-519.70588, -50.24372, 5841.92419, 97.75943` | Play(20f) |
| `vfx_lightning_shoot` | `AttackShoot` | `Play1` | `-1.05, -55.33, 2318.63, 110.66` | Play1(14f), Play2(14f), Play0(14f), Play3(14f), Play4(14f), Play5(14f) |
| `vfx_lightning_hit` | `Particle` | `Play` | `-88.44156, -89.98525, 170.3094, 187.90512` | Play(14f) |
| `vfx_blueberry_cloud` | `Cloud` | `Spawn` | `-204.66099, -289.02501, 349.64233, 152.57071` | Spawn(40f), Idle0(40f), Death(30f), Idle1(40f), Attack(40f) |
| `vfx_currant_ground` | `GroundEffect` | `food0` | `-56.80386, -103.3833, 129.14756, 207.52606` | food0(32f), food1(32f), food2(32f), normal0(32f), normal1(32f), normal2(33f) |
| `vfx_phatbeet_wave` | `Wave` | `Play` | `-238.15921, -238.15921, 473.59668, 473.59668` | Play(12f), Play_Heavy(12f), Play_PF(13f) |
| `vfx_phatbeet_hit` | `Hit` | `Play` | `-51.28705, -22.90032, 102.57464, 49.01551` | Play(25f) |
| `vfx_cherry_explode` | `Explosion` | `Play` | `-379.10405, -496.16816, 700.6558, 784.6491` | Play(25f) |
| `vfx_grapeshot_explode` | `Explosion` | `Play` | `-386.30069, -542.78542, 768.4395, 730.40652` | Play(23f) |
| `vfx_potato_spudow` | `ExplosionSpudow` | `Explode` | `-189.17995, -297.52863, 379.456, 378.98583` | Explode(30f) |
| `vfx_primal_potato_spudow` | `ExplosionSpudow` | `Explode` | `-454.8269, -452.38531, 948.1554, 616.66791` | Explode(32f) |
| `vfx_doom_explode` | `Particle` | `Play` | `-804.07402, -1824.36207, 1556.80269, 2108.08149` | Play(150f) |
| `vfx_atombomb_explode` | `Explode2` | `Play` | `-775.30709, -1274.45835, 1491.62407, 1717.01982` | Play(34f), Play2(34f) |
| `vfx_chilly_strong` | `StrongPar` | `Play` | `-310.40662, -186.34557, 961.99997, 366.2586` | Play(50f) |
| `vfx_ice_glitter` | `ParticleGlitter` | `Glittering` | `-68.33, -80.28, 125.74, 108.28` | Glittering(30f) |
| `vfx_icebloom_burst` | `bursting_snow` | `Play` | `-59.52854, -84.75584, 132.19627, 189.0469` | Play(180f) |
| `vfx_glacier_splat` | `t_splat` | `Play` | `-125.34172, -107.14731, 249.89135, 188.10121` | Play(32f) |
| `vfx_stunion_gas` | `GasExpl` | `Play` | `-344.53947, -351.47639, 690.38713, 402.24045` | Play(50f) |
| `vfx_stallia_slow` | `ZombieParticle` | `Idle` | `-157.7679, -311.71706, 318.88415, 355.1567` | Idle(60f), Die(60f) |
| `vfx_hurrikale_wind` | `WindUpper` | `Play` | `-1084.25191, -283.90454, 2352.45191, 311.21715` | Play(40f) |
| `vfx_blover_wind` | `wind` | `Idle` | `-85.9308, -41.37, 362.67445, 93.7278` | Idle(16f) |
| `vfx_shrink_par` | `Par` | `Play` | `-242.50591, -588.31082, 492.60544, 651.21872` | Play(55f), Play2(55f) |
| `vfx_chilibean_fart` | `FartParticle` | `Play` | `-96.53965, -255.67785, 2162.5009, 387.7241` | Play(121f) |
| `vfx_shadowshroom_par` | `particle` | `Play` | `-336.52878, -289.29654, 673.05756, 390.54196` | Play(38f), Food(38f) |
| `vfx_solartomato_splat` | `splat` | `Play` | `-101.38919, -348.69003, 194.82596, 349.85982` | Play(24f) |
| `vfx_thymewarp_par` | `Par` | `Play` | `-116, -299.77885, 230, 369.27885` | Play(30f) |
| `vfx_grimrose_beam` | `BeamPar` | `Idle` | `0.0001, -15, 199.9998, 30` | Die(10f), Idle(5f), Spawn(22f) |
| `vfx_witchhazel_hit` | `HitPar` | `Play` | `-88.44156, -89.98525, 170.3094, 187.90512` | Play(14f) |
| `vfx_aloe_heal` | `HealPar` | `Start` | `-134.9702, -278.82001, 262.37388, 342.7896` | Throw(60f), Loop(60f), End(40f), Start(60f) |
| `vfx_iceweed_hit` | `Hit` | `Idle` | `-130.40712, -91.21377, 179.568, 136.2662` | Idle(24f) |
| `vfx_iceweed_saw` | `Saw` | `Idle` | `-225.83011, -121.7246, 375.58092, 192.27292` | Idle(6f) |
| `vfx_firegourd_fire` | `Fire` | `Idle` | `-12.04469, -152.36645, 334.36093, 266.73016` | Idle(20f), Start(12f), Die(7f) |
| `vfx_jackolantern_fire` | `foodFire` | `Start0` | `-103.92405, -264.62872, 230.29392, 330.77095` | Start0(70f), Start1(70f), Idle0(40f), Idle1(40f), Fade(40f) |
| `vfx_ghostpepper_fog` | `Fog` | `Idle` | `-382.20544, -64.52356, 758.12201, 138.50469` | Spawn(60f), Fade(60f), Idle(60f) |
| `vfx_vamporcini_bats` | `bats` | `Idle` | `-298.97008, -246.94172, 591.52016, 470.88345` | Idle(30f), Death(30f), Start(30f) |
| `vfx_bambooshoot_prj` | `Prj` | `Spawn` | `-147.95618, -124.39761, 224.93208, 155.73556` | IdleL(10f), IdleR(10f), DieR(30f), DieL(30f), Turn(13f), Spawn(10f) |
| `vfx_asparagus_hit` | `HitY` | `Play1` | `-94.32287, -78.56737, 163.58551, 183.18971` | Play0(7f), Play1(7f) |
| `vfx_buttercup_attack` | `_attackParticle` | `PlayFood` | `-196.20586, -235.47915, 531.02645, 277.49435` | PlayFood(12f) |
| `vfx_tanglekelp_hands` | `TanglingHands` | `Play` | `-268.70194, -429.05663, 504.17769, 503.50943` | Play(95f) |
| `vfx_torchwood_yellow` | `YellowFire` | `Idle` | `-133.81886, -161.316, 268.66408, 225.85221` | Idle(10f) |
| `tile_lava` | `Lava` | `Idle` | `-80, -94, 219.96462, 188` | Idle(60f), Spawn(16f), Fade(70f) |
| `tile_sap` | `sapflingTile` | `Idle` | `-131, -152.67, 262, 278` | Spawn(6f), Idle(1f), Fade(20f) |
| `tile_butter` | `butterTile` | `Idle` | `-131, -152.67, 262, 278` | Spawn(7f), Idle(10f), Fade(20f) |
| `tile_goo` | `Tile` | `Idle` | `-83, -97.5, 166, 195` | Idle(5f), Fade(30f), Spawn(10f) |
| `tile_cranjelly` | `JellyTile` | `Idle` | `-130.5, -152.17, 261, 278` | Fade(20f), Idle(10f), Spawn(7f) |
