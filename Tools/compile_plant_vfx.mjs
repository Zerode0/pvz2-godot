/** Compile official PvZ2 / PVZGE plant projectiles, splats, attack effects, explosions, and tile liquids
 * using the cached official DragonBones core evaluator.
 * Emits project-owned sampled_rig_v1 (.rig.json.gz), sampled_actor_v1 (.json), manifest.json, and SOURCE.md.
 * Run: node Tools/compile_plant_vfx.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {gzipSync} from 'node:zlib';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const project = path.join(root, 'GodotPamDemo');
const pvzgeActors = path.join(root, 'reference/pam-resources/pvzge-actors-462f116');
const verifiedIndexPath = path.join(
  root,
  'reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/verified-index.json'
);
const actorTexDir = path.join(project, 'assets/actor_library/textures');

const outRoot = path.join(project, 'assets/plant_vfx');
const rigsOut = path.join(outRoot, 'rigs');
const actorsOut = path.join(outRoot, 'actors');
const texOut = path.join(outRoot, 'textures');
for (const d of [rigsOut, actorsOut, texOut]) fs.mkdirSync(d, {recursive: true});

const res = file => 'res://' + path.relative(project, file).replaceAll('\\', '/');
const sha256 = file => createHash('sha256').update(fs.readFileSync(file)).digest('hex');

const pvzgeLib = JSON.parse(fs.readFileSync(path.join(pvzgeActors, 'library.json'), 'utf8'));
const verifiedIdx = JSON.parse(fs.readFileSync(verifiedIndexPath, 'utf8'));
const verifiedById = new Map(verifiedIdx.entries.map(e => [e.id, e]));
const existingActorTextures = new Set(fs.readdirSync(actorTexDir));

// Build plant descriptor index (case-insensitive stem -> descriptor path)
const plantDescDir = path.join(pvzgeActors, 'actors/plants');
const plantDescMap = new Map();
for (const fn of fs.readdirSync(plantDescDir)) {
  if (fn.endsWith('.json') && !fn.toLowerCase().endsWith('dis.json')) {
    plantDescMap.set(fn.slice(0, -5).toLowerCase(), path.join(plantDescDir, fn));
  }
}

const copiedTextures = new Map(); // sha -> {name, src, res}
function resolveTextureRes(srcAbsPath) {
  const bn = path.basename(srcAbsPath);
  if (existingActorTextures.has(bn)) {
    return `res://assets/actor_library/textures/${bn}`;
  }
  if (!fs.existsSync(srcAbsPath)) {
    throw new Error(`Missing source texture: ${srcAbsPath}`);
  }
  const hash = sha256(srcAbsPath);
  if (existingActorTextures.has(`${hash}.png`)) {
    return `res://assets/actor_library/textures/${hash}.png`;
  }
  if (!copiedTextures.has(hash)) {
    const outName = `${hash.slice(0, 16)}.png`;
    const dst = path.join(texOut, outName);
    fs.copyFileSync(srcAbsPath, dst);
    copiedTextures.set(hash, {
      name: outName,
      src: path.relative(root, srcAbsPath).replaceAll('\\', '/'),
      res: res(dst),
      sha256: hash,
    });
  }
  return copiedTextures.get(hash).res;
}

function fromPlantDesc(descStem, armatureName) {
  const fp = plantDescMap.get(descStem.toLowerCase());
  if (!fp) throw new Error(`Missing plant descriptor: ${descStem}`);
  const desc = JSON.parse(fs.readFileSync(fp, 'utf8'));
  for (const node of desc.nodes ?? []) {
    for (const a of node.armatures ?? []) {
      if (!a.skeleton || !a.atlas) continue;
      const skel = path.join(pvzgeActors, a.skeleton);
      const atlas = path.join(pvzgeActors, a.atlas);
      const skData = JSON.parse(fs.readFileSync(skel, 'utf8'));
      const found = (skData.armature ?? []).find(arm => arm.name === armatureName);
      if (found) {
        const texInfo = pvzgeLib.textures[a.texture_image];
        const texAbs = texInfo ? path.join(root, texInfo.local_path) : null;
        return {skeleton: skel, atlas, texture: resolveTextureRes(texAbs), armature: armatureName};
      }
    }
  }
  throw new Error(`Armature "${armatureName}" not found in plant descriptor ${descStem}`);
}

function fromVerified(entryId, armatureOverride = null) {
  const entry = verifiedById.get(entryId);
  if (!entry) throw new Error(`Missing verified-index entry: ${entryId}`);
  const rig = entry.rigs?.[0];
  if (!rig) throw new Error(`No rigs in verified-index entry: ${entryId}`);
  const skel = path.join(root, rig.skeleton);
  const atlas = path.join(root, rig.atlas);
  const texAbs = path.join(root, rig.texture);
  const armature = armatureOverride ?? rig.armature;
  return {skeleton: skel, atlas, texture: resolveTextureRes(texAbs), armature};
}

// Curated comprehensive catalog of official DragonBones plant projectiles, hit particles,
// explosions, breaths, beams, fumes, lightning, gas/wind clouds, and tile liquids.
// originMode: 'zero' (preserve DB authored pivot, ideal for directional breaths/beams/splats/projectiles),
//             'center' (visual bounding box center), 'bottom' (foot-aligned).
const SPECS = [
  // --- Peas & Straight Projectiles + Splats ---
  {id: 'prj_pea', src: () => fromVerified('projectiles/Pea0PRJ', 'pea0'), originMode: 'center'},
  {id: 'par_pea', src: () => fromVerified('projectiles/Pea0PRJ', 'par0'), originMode: 'zero'},
  {id: 'prj_pea_fire_yellow', src: () => fromVerified('projectiles/PeaFireYellowPRJ', 'YellowPeaPrj'), originMode: 'center'},
  {id: 'par_pea_fire_yellow', src: () => fromVerified('projectiles/PeaFireYellowPRJ', 'YellowParticle'), originMode: 'zero'},
  {id: 'prj_pea_fire_blue', src: () => fromVerified('projectiles/PeaFireBluePRJ', 'BluePeaPrj'), originMode: 'center'},
  {id: 'par_pea_fire_blue', src: () => fromVerified('projectiles/PeaFireBluePRJ', 'BlueParticle'), originMode: 'zero'},
  {id: 'prj_pea_snow', src: () => fromPlantDesc('SnowPeaPLANT', 'prj0'), originMode: 'center'},
  {id: 'par_pea_snow', src: () => fromPlantDesc('SnowPeaPLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_pea_primal', src: () => fromVerified('projectiles/PeaPrimal0PRJ', 'prj0'), originMode: 'center'},
  {id: 'par_pea_primal', src: () => fromVerified('projectiles/PeaPrimal0PRJ', 'par0'), originMode: 'zero'},
  {id: 'prj_pea_primal_fire', src: () => fromVerified('projectiles/PeaPrimalFireYellow0PRJ', 'prj0_yellow'), originMode: 'center'},
  {id: 'prj_pea_goo', src: () => fromPlantDesc('GooPeashooterPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_pea_goo', src: () => fromPlantDesc('GooPeashooterPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_pea_shadow', src: () => fromPlantDesc('ShadowPeashooterPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_pea_shadow', src: () => fromPlantDesc('ShadowPeashooterPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_pea_electric', src: () => fromVerified('projectiles/ElectricPeaBigPRJ', 'ProjectileBig'), originMode: 'center'},
  {id: 'prj_pea_electric_small', src: () => fromVerified('projectiles/ElectricPeaSmallPRJ', 'ProjectileSmall'), originMode: 'center'},
  {id: 'par_pea_electric', src: () => fromVerified('projectiles/ElectricPeaPRJ', 'PointerParticle'), originMode: 'zero'},
  {id: 'prj_pea_sea', src: () => fromPlantDesc('SeashooterPLANT', 'pea0'), originMode: 'center'},
  {id: 'par_pea_sea', src: () => fromPlantDesc('SeashooterPLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_pea_sky', src: () => fromPlantDesc('SkyshooterPLANT', 'prj0'), originMode: 'center'},
  {id: 'par_pea_sky', src: () => fromPlantDesc('SkyshooterPLANT', 'par0_yellow'), originMode: 'zero'},
  {id: 'prj_pea_sling', src: () => fromPlantDesc('SlingPeaPLANT', 'prj0'), originMode: 'center'},
  {id: 'par_pea_sling', src: () => fromPlantDesc('SlingPeaPLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_cactus_thorn', src: () => fromPlantDesc('CactusPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_cactus_thorn', src: () => fromPlantDesc('CactusPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_citron', src: () => fromPlantDesc('CitronPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_citron', src: () => fromPlantDesc('CitronPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_coconut', src: () => fromPlantDesc('CoconutCannonPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_coconut', src: () => fromPlantDesc('CoconutCannonPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_redstinger', src: () => fromPlantDesc('RedStingerPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_redstinger', src: () => fromPlantDesc('RedStingerPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_puff_spore', src: () => fromVerified('projectiles/PuffSpore0PRJ', 'prj0'), originMode: 'center'},
  {id: 'prj_scaredy_spore', src: () => fromVerified('projectiles/ScaredySpore0PRJ', 'Spore0'), originMode: 'center'},
  {id: 'prj_sea_spore', src: () => fromVerified('projectiles/SeaSpore0PRJ', 'prj0'), originMode: 'center'},
  {id: 'prj_spore_shroom', src: () => fromPlantDesc('SporeShroomPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_spore_shroom', src: () => fromPlantDesc('SporeShroomPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_mag_grass', src: () => fromPlantDesc('MagnifyingGrassPLANT', 'prj0'), originMode: 'center'},
  {id: 'par_mag_grass', src: () => fromPlantDesc('MagnifyingGrassPLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_darkmatter', src: () => fromPlantDesc('DarkMatterDragonfruitPLANT', 'Prj'), originMode: 'center'},
  {id: 'par_darkmatter', src: () => fromPlantDesc('DarkMatterDragonfruitPLANT', 'RayHit'), originMode: 'zero'},
  {id: 'prj_dragonbruit', src: () => fromPlantDesc('DragonbruitPLANT', 'Projectile0'), originMode: 'center'},
  {id: 'par_dragonbruit', src: () => fromPlantDesc('DragonbruitPLANT', 'Particle0'), originMode: 'zero'},
  {id: 'prj_anthurium', src: () => fromPlantDesc('AnthuriumPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_anthurium', src: () => fromPlantDesc('AnthuriumPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_lotorpedo', src: () => fromPlantDesc('LotorpedoPLANT', 'prj0'), originMode: 'center'},
  {id: 'par_lotorpedo', src: () => fromPlantDesc('LotorpedoPLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_guacodile', src: () => fromPlantDesc('GuacodilePLANT', 'prj0'), originMode: 'center'},
  {id: 'par_guacodile', src: () => fromPlantDesc('GuacodilePLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_nightshade', src: () => fromPlantDesc('NightShadePLANT', 'Prj_S'), originMode: 'center'},
  {id: 'prj_dandelion', src: () => fromPlantDesc('DandelionPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_dandelion', src: () => fromPlantDesc('DandelionPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_inferno', src: () => fromVerified('projectiles/InfernoTornadoPRJ', 'PrjFront'), originMode: 'bottom'},
  {id: 'par_inferno', src: () => fromPlantDesc('InfernoPLANT', 'Par'), originMode: 'zero'},
  {id: 'prj_cranjelly', src: () => fromVerified('projectiles/CranJellyPRJ', 'Cranjelly_Projectile'), originMode: 'center'},

  // --- Boomerang, Homing, Multi-Angle Stars, Bowling ---
  {id: 'prj_boomerang', src: () => fromPlantDesc('BloomerangPLANT', 'Projectile0'), originMode: 'center'},
  {id: 'par_boomerang', src: () => fromPlantDesc('BloomerangPLANT', 'Particle0'), originMode: 'zero'},
  {id: 'prj_thistle', src: () => fromPlantDesc('HomingThistlePLANT', 'prj0'), originMode: 'center'},
  {id: 'par_thistle', src: () => fromPlantDesc('HomingThistlePLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_star', src: () => fromPlantDesc('StarFruitPLANT', 'Projectile0'), originMode: 'center'},
  {id: 'par_star', src: () => fromPlantDesc('StarFruitPLANT', 'Particle0'), originMode: 'zero'},
  {id: 'prj_pinkstar', src: () => fromVerified('projectiles/PinkStar0PRJ', 'Projectile0'), originMode: 'center'},
  {id: 'prj_shootingstar', src: () => fromVerified('projectiles/Shootingstar0PRJ', 'Projectile0'), originMode: 'center'},
  {id: 'prj_rotobaga', src: () => fromPlantDesc('RotobagaPLANT', 'prj0'), originMode: 'center'},
  {id: 'par_rotobaga', src: () => fromPlantDesc('RotobagaPLANT', 'prj0Par'), originMode: 'zero'},
  {id: 'prj_bowling0', src: () => fromVerified('projectiles/Bowling0PRJ', 'Prj0'), originMode: 'center'},
  {id: 'prj_bowling1', src: () => fromVerified('projectiles/Bowling1PRJ', 'Prj1'), originMode: 'center'},
  {id: 'prj_bowling2', src: () => fromVerified('projectiles/Bowling2PRJ', 'Prj2'), originMode: 'center'},
  {id: 'prj_bowling_wallnut', src: () => fromVerified('projectiles/BowlingWallnutPRJ', 'Bowling'), originMode: 'center'},
  {id: 'prj_bowling_explodeonut', src: () => fromVerified('projectiles/BowlingExplodeONutPRJ', 'Bowling'), originMode: 'center'},
  {id: 'prj_bowling_iceberg', src: () => fromVerified('projectiles/BowlingIcebergPRJ', 'Bowling'), originMode: 'center'},
  {id: 'prj_grapeshot', src: () => fromPlantDesc('GrapeShotPLANT', 'Projectile'), originMode: 'center'},

  // --- Lobbed / Catapult / Mortar Projectiles + Splats ---
  {id: 'prj_cabbage', src: () => fromPlantDesc('CabbagePultPLANT', 'Projectile1'), originMode: 'center'},
  {id: 'par_cabbage', src: () => fromPlantDesc('CabbagePultPLANT', 'Particle1'), originMode: 'zero'},
  {id: 'prj_kernel', src: () => fromPlantDesc('KernelPultPLANT', 'Projectile0'), originMode: 'center'},
  {id: 'par_kernel', src: () => fromPlantDesc('KernelPultPLANT', 'Particle0'), originMode: 'zero'},
  {id: 'prj_butter', src: () => fromPlantDesc('KernelPultPLANT', 'ProjectileButter0'), originMode: 'center'},
  {id: 'par_butter', src: () => fromPlantDesc('KernelPultPLANT', 'ParticleButter0'), originMode: 'zero'},
  {id: 'prj_melon', src: () => fromPlantDesc('MelonPultPLANT', 'Projectile0'), originMode: 'center'},
  {id: 'par_melon', src: () => fromPlantDesc('MelonPultPLANT', 'Particle0'), originMode: 'zero'},
  {id: 'prj_wintermelon', src: () => fromPlantDesc('WinterMelonPLANT', 'Projectile0'), originMode: 'center'},
  {id: 'par_wintermelon', src: () => fromPlantDesc('WinterMelonPLANT', 'Particle0'), originMode: 'zero'},
  {id: 'prj_cantaloupe', src: () => fromVerified('projectiles/Cantaloupe0PRJ', 'Projectile0'), originMode: 'center'},
  {id: 'par_cantaloupe', src: () => fromVerified('projectiles/Cantaloupe0PRJ', 'Particle0'), originMode: 'zero'},
  {id: 'prj_pepper', src: () => fromPlantDesc('PepperPultPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_pepper', src: () => fromPlantDesc('PepperPultPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_dusk', src: () => fromPlantDesc('DuskLobberPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_dusk', src: () => fromPlantDesc('DuskLobberPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_apple', src: () => fromPlantDesc('AppleMortarPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_apple', src: () => fromPlantDesc('AppleMortarPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_akee', src: () => fromPlantDesc('AKEEPLANT', 'Prj'), originMode: 'center'},
  {id: 'par_akee', src: () => fromPlantDesc('AKEEPLANT', 'Par'), originMode: 'zero'},
  {id: 'prj_banana', src: () => fromPlantDesc('BananaLauncherPLANT', 'Projectile0'), originMode: 'center'},
  {id: 'par_banana', src: () => fromPlantDesc('BananaLauncherPLANT', 'Particle0'), originMode: 'zero'},
  {id: 'prj_missiletoe', src: () => fromPlantDesc('MissileToePLANT', 'prj0'), originMode: 'center'},
  {id: 'par_missiletoe', src: () => fromPlantDesc('MissileToePLANT', 'par0'), originMode: 'zero'},
  {id: 'prj_snowdrop', src: () => fromPlantDesc('SnowDropPLANT', 'Prj'), originMode: 'center'},
  {id: 'par_snowdrop', src: () => fromPlantDesc('SnowDropPLANT', 'Par'), originMode: 'zero'},
  {id: 'prj_bloomingheart', src: () => fromVerified('projectiles/BloomingHeart0PRJ', 'Prj0'), originMode: 'center'},
  {id: 'par_bloomingheart', src: () => fromPlantDesc('BloomingHeartPLANT', 'Hit'), originMode: 'zero'},
  {id: 'prj_sapfling', src: () => fromPlantDesc('SapflingPLANT', 'Projectile'), originMode: 'center'},
  {id: 'par_sapfling', src: () => fromPlantDesc('SapflingPLANT', 'Particle'), originMode: 'zero'},
  {id: 'prj_blastberry', src: () => fromVerified('projectiles/BlastBerry0PRJ', 'Prj0'), originMode: 'center'},
  {id: 'prj_blastberry_small', src: () => fromVerified('projectiles/BlastBerrySmall0PRJ', 'PrjSmall0'), originMode: 'center'},
  {id: 'par_blastberry', src: () => fromPlantDesc('BlastBerryVinePLANT', 'Par'), originMode: 'zero'},
  {id: 'prj_stickybomb', src: () => fromPlantDesc('StickyBombRicePLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_stickybomb', src: () => fromPlantDesc('StickyBombRicePLANT', 'Par'), originMode: 'zero'},
  {id: 'prj_strawburst', src: () => fromPlantDesc('StrawburstPLANT', 'Prj0'), originMode: 'center'},
  {id: 'par_strawburst', src: () => fromPlantDesc('StrawburstPLANT', 'Par0'), originMode: 'zero'},
  {id: 'prj_meteor', src: () => fromPlantDesc('MeteorFlowerPLANT', 'Meteor'), originMode: 'center'},
  {id: 'par_meteor', src: () => fromPlantDesc('MeteorFlowerPLANT', 'BlastParticle'), originMode: 'zero'},
  {id: 'prj_turkey', src: () => fromVerified('projectiles/TurkeyPRJ', '_chicken'), originMode: 'center'},
  {id: 'par_turkey', src: () => fromPlantDesc('TurkeyPultPLANT', 'Par'), originMode: 'zero'},
  {id: 'prj_holly', src: () => fromVerified('projectiles/HollyLeafPRJ', 'Prj'), originMode: 'center'},
  {id: 'prj_bamboozle', src: () => fromPlantDesc('BamboozlePLANT', 'Prj'), originMode: 'center'},
  {id: 'par_bamboozle', src: () => fromPlantDesc('BamboozlePLANT', 'Par'), originMode: 'zero'},
  {id: 'prj_caulipower', src: () => fromPlantDesc('CaulipowerPLANT', 'Prj'), originMode: 'center'},
  {id: 'prj_atombomb', src: () => fromPlantDesc('AtomBombPLANT', 'Prj'), originMode: 'center'},

  // --- Area / Breath / Fume / Beam / Lightning / Wave / Explosion / Status VFX ---
  {id: 'vfx_snapdragon_fire', src: () => fromPlantDesc('SnapDragonPLANT', 'AttackFire'), originMode: 'zero'},
  {id: 'vfx_snapdragon_ground', src: () => fromPlantDesc('SnapDragonPLANT', 'groundFire'), originMode: 'zero'},
  {id: 'vfx_coldsnap_ice', src: () => fromPlantDesc('ColdSnapDragonPLANT', 'AttackPar'), originMode: 'zero'},
  {id: 'vfx_fume_attack', src: () => fromPlantDesc('FumeShroomPLANT', 'AttackParticle'), originMode: 'zero'},
  {id: 'vfx_fume_hurt', src: () => fromPlantDesc('FumeShroomPLANT', 'HurtParticle'), originMode: 'zero'},
  {id: 'vfx_gloom_attack', src: () => fromPlantDesc('GloomShroomPLANT', 'AttackParticle'), originMode: 'zero'},
  {id: 'vfx_gloom_here', src: () => fromPlantDesc('GloomShroomPLANT', 'AttParHere'), originMode: 'zero'},
  {id: 'vfx_gloom_vine', src: () => fromPlantDesc('GloomVinePLANT', 'attackParticles'), originMode: 'zero'},
  {id: 'vfx_laser_muzzle', src: () => fromPlantDesc('LaserBeanPLANT', 'shoot'), originMode: 'zero'},
  {id: 'vfx_lightning_shoot', src: () => fromPlantDesc('LightningReedPLANT', 'AttackShoot'), originMode: 'zero'},
  {id: 'vfx_lightning_hit', src: () => fromPlantDesc('LightningReedPLANT', 'Particle'), originMode: 'zero'},
  {id: 'vfx_blueberry_cloud', src: () => fromPlantDesc('ElectricBlueBerryPLANT', 'Cloud'), originMode: 'zero'},
  {id: 'vfx_currant_ground', src: () => fromPlantDesc('ElectricCurrantPLANT', 'GroundEffect'), originMode: 'zero'},
  {id: 'vfx_phatbeet_wave', src: () => fromPlantDesc('PhatBeetPLANT', 'Wave'), originMode: 'zero'},
  {id: 'vfx_phatbeet_hit', src: () => fromPlantDesc('PhatBeetPLANT', 'Hit'), originMode: 'zero'},
  {id: 'vfx_cherry_explode', src: () => fromPlantDesc('CherryBombPLANT', 'Explosion'), originMode: 'zero'},
  {id: 'vfx_grapeshot_explode', src: () => fromPlantDesc('GrapeShotPLANT', 'Explosion'), originMode: 'zero'},
  {id: 'vfx_potato_spudow', src: () => fromPlantDesc('PotatoMinePLANT', 'ExplosionSpudow'), originMode: 'zero'},
  {id: 'vfx_primal_potato_spudow', src: () => fromPlantDesc('PrimalPotatoMinePLANT', 'ExplosionSpudow'), originMode: 'zero'},
  {id: 'vfx_doom_explode', src: () => fromPlantDesc('DoomShroomPLANT', 'Particle'), originMode: 'zero'},
  {id: 'vfx_atombomb_explode', src: () => fromPlantDesc('AtomBombPLANT', 'Explode2'), originMode: 'zero'},
  {id: 'vfx_chilly_strong', src: () => fromPlantDesc('ChillyPepperPLANT', 'StrongPar'), originMode: 'zero'},
  {id: 'vfx_ice_glitter', src: () => fromPlantDesc('IcebergLettucePLANT', 'ParticleGlitter'), originMode: 'zero'},
  {id: 'vfx_icebloom_burst', src: () => fromPlantDesc('IceBloomPLANT', 'bursting_snow'), originMode: 'zero'},
  {id: 'vfx_glacier_splat', src: () => fromPlantDesc('GlacierShroomPLANT', 't_splat'), originMode: 'zero'},
  {id: 'vfx_stunion_gas', src: () => fromPlantDesc('StunionPLANT', 'GasExpl'), originMode: 'zero'},
  {id: 'vfx_stallia_slow', src: () => fromPlantDesc('StalliaPLANT', 'ZombieParticle'), originMode: 'zero'},
  {id: 'vfx_hurrikale_wind', src: () => fromPlantDesc('HurrikalePLANT', 'WindUpper'), originMode: 'zero'},
  {id: 'vfx_blover_wind', src: () => fromPlantDesc('BloverPLANT', 'wind'), originMode: 'zero'},
  {id: 'vfx_shrink_par', src: () => fromPlantDesc('ShrinkingVioletPLANT', 'Par'), originMode: 'zero'},
  {id: 'vfx_chilibean_fart', src: () => fromPlantDesc('ChiliBeanPLANT', 'FartParticle'), originMode: 'zero'},
  {id: 'vfx_shadowshroom_par', src: () => fromPlantDesc('ShadowShroomPLANT', 'particle'), originMode: 'zero'},
  {id: 'vfx_solartomato_splat', src: () => fromPlantDesc('SolarTomatoPLANT', 'splat'), originMode: 'zero'},
  {id: 'vfx_thymewarp_par', src: () => fromPlantDesc('ThymeWarpPLANT', 'Par'), originMode: 'zero'},
  {id: 'vfx_grimrose_beam', src: () => fromPlantDesc('GrimrosePLANT', 'BeamPar'), originMode: 'zero'},
  {id: 'vfx_witchhazel_hit', src: () => fromPlantDesc('WitchHazelPLANT', 'HitPar'), originMode: 'zero'},
  {id: 'vfx_aloe_heal', src: () => fromPlantDesc('AloePLANT', 'HealPar'), originMode: 'zero'},
  {id: 'vfx_iceweed_hit', src: () => fromPlantDesc('IceweedPLANT', 'Hit'), originMode: 'zero'},
  {id: 'vfx_iceweed_saw', src: () => fromPlantDesc('IceweedPLANT', 'Saw'), originMode: 'center'},
  {id: 'vfx_firegourd_fire', src: () => fromPlantDesc('FireGourdPLANT', 'Fire'), originMode: 'zero'},
  {id: 'vfx_jackolantern_fire', src: () => fromPlantDesc('JackOLanternPLANT', 'foodFire'), originMode: 'zero'},
  {id: 'vfx_ghostpepper_fog', src: () => fromPlantDesc('GhostPepperPLANT', 'Fog'), originMode: 'zero'},
  {id: 'vfx_vamporcini_bats', src: () => fromPlantDesc('VamporciniPLANT', 'bats'), originMode: 'zero'},
  {id: 'vfx_bambooshoot_prj', src: () => fromPlantDesc('BambooShootPLANT', 'Prj'), originMode: 'bottom'},
  {id: 'vfx_asparagus_hit', src: () => fromPlantDesc('AsparagusPLANT', 'HitY'), originMode: 'zero'},
  {id: 'vfx_buttercup_attack', src: () => fromPlantDesc('ButtercupPLANT', '_attackParticle'), originMode: 'zero'},
  {id: 'vfx_tanglekelp_hands', src: () => fromPlantDesc('TangleKelpPLANT', 'TanglingHands'), originMode: 'bottom'},
  {id: 'vfx_torchwood_yellow', src: () => fromPlantDesc('TorchwoodPLANT', 'YellowFire'), originMode: 'zero'},

  // --- Persistent Tile Liquids ---
  {id: 'tile_lava', src: () => fromVerified('tileliquids/LavaGuavaTILELIQUID', 'Lava'), originMode: 'center'},
  {id: 'tile_sap', src: () => fromVerified('tileliquids/SapflingTILELIQUID', 'sapflingTile'), originMode: 'center'},
  {id: 'tile_butter', src: () => fromVerified('tileliquids/ButterTILELIQUID', 'butterTile'), originMode: 'center'},
  {id: 'tile_goo', src: () => fromVerified('tileliquids/GooTILELIQUID', 'Tile'), originMode: 'center'},
  {id: 'tile_cranjelly', src: () => fromVerified('tileliquids/CranjellyTILELIQUID', 'JellyTile'), originMode: 'center'},
];

// Set up official DragonBones VM evaluator (same pattern as compile_death_effects.mjs)
const context = vm.createContext({console: {log() {}, info() {}, assert() {}, warn: console.warn, error: console.error}});
vm.runInContext(fs.readFileSync(path.join(root, 'reference/dragonbones-tooling/dragonBones-core.js'), 'utf8'), context);
const db = context.dragonBones;
const vmParse = vm.runInContext('JSON.parse', context);
const readVm = file => vmParse(fs.readFileSync(file, 'utf8'));

let eventSink = null;
const proxy = () => ({
  dbInit() {}, dbClear() {}, dbUpdate() {}, dispose() {},
  hasDBEventListener: () => true,
  dispatchDBEvent(type, event) {
    if (eventSink && (type === 'frameEvent' || type === 'soundEvent')) {
      eventSink.push({name: event.name, type, time: event.time});
    }
  }
});

class Texture extends db.TextureData { static toString() { return '[class PlantVfxTexture]'; } }
class Atlas extends db.TextureAtlasData {
  static toString() { return '[class PlantVfxAtlas]'; }
  createTexture() { return db.BaseObject.borrowObject(Texture); }
}
class Slot extends db.Slot {
  static toString() { return '[class PlantVfxSlot]'; }
  _initDisplay() {} _disposeDisplay() {} _onUpdateDisplay() {} _addDisplay() {}
  _replaceDisplay() {} _removeDisplay() {} _updateZOrder() {} _updateVisible() {}
  _updateBlendMode() {} _updateColor() {} _updateFrame() {} _updateMesh() {}
  _updateGlueMesh() {} _updateTransform() {} _identityTransform() {}
}
class Factory extends db.BaseFactory {
  constructor() { super(); this._dragonBones = new db.DragonBones(proxy()); }
  _buildTextureAtlasData(atlas) { return atlas ?? db.BaseObject.borrowObject(Atlas); }
  _buildArmature(data) {
    const armature = db.BaseObject.borrowObject(db.Armature);
    armature.init(data.armature, proxy(), {}, this._dragonBones);
    return armature;
  }
  _buildSlot(data, slotData, displays) {
    const slot = db.BaseObject.borrowObject(Slot);
    slot.init(slotData, displays, {}, {});
    return slot;
  }
}

const identity = [1, 0, 0, 1, 0, 0];
const rounded = v => Math.round(v * 100000) / 100000;
const matrixValues = m => [m.a, m.b, m.c, m.d, m.tx, m.ty];
const multiply = (a, b) => [
  a[0] * b[0] + a[2] * b[1], a[1] * b[0] + a[3] * b[1],
  a[0] * b[2] + a[2] * b[3], a[1] * b[2] + a[3] * b[3],
  a[0] * b[4] + a[2] * b[5] + a[4], a[1] * b[4] + a[3] * b[5] + a[5],
];
const point = (t, x, y) => [t[0] * x + t[2] * y + t[4], t[1] * x + t[3] * y + t[5]];

function computeBounds(parts) {
  const pts = parts.filter(p => p.color[3] > 0.001).flatMap(p => {
    const w = p.region[2], h = p.region[3];
    const t = p.rotated ? multiply(p.transform, [0, -1, 1, 0, 0, w]) : p.transform;
    return [[0, 0], [w, 0], [0, h], [w, h]].map(([x, y]) => point(t, x, y));
  });
  if (!pts.length) return [0, 0, 1, 1];
  const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]);
  const x = Math.min(...xs), y = Math.min(...ys);
  return [x, y, Math.max(...xs) - x, Math.max(...ys) - y].map(rounded);
}

function chooseDefaultClip(names) {
  for (const preferred of ['Idle', 'idle', 'i', 'Play', 'Play1', 'Play0', 'Explode', 'Hit', 'Pop', 'Spawn', 'Start', 'WalkR']) {
    if (names.includes(preferred)) return preferred;
  }
  return names[0] ?? '';
}

const manifest = {};
const compiledRecords = [];

for (const spec of SPECS) {
  const resolved = spec.src();
  const skeletonData = readVm(resolved.skeleton);
  const atlasData = readVm(resolved.atlas);
  const factory = new Factory();
  const key = spec.id;
  factory.parseDragonBonesData(skeletonData, key);
  factory.parseTextureAtlasData(atlasData, null, key);
  const armature = factory.buildArmature(resolved.armature, key, null, key);
  if (!armature) throw new Error(`Failed to build armature "${resolved.armature}" for ${spec.id}`);

  const slots = [];
  const slotIds = new Map();
  const sourceBase = path.relative(root, resolved.skeleton).replaceAll('\\', '/');
  const atlasBase = path.relative(root, resolved.atlas).replaceAll('\\', '/');
  const rigData = {
    format: 'sampled_rig_v1',
    fps: armature.armatureData.frameRate || 30,
    textures: [resolved.texture],
    slots,
    clips: {},
    source: {skeleton: sourceBase, atlas: atlasBase, armature: resolved.armature},
  };

  function snapshot(a, parent = identity, parentColor = [1, 1, 1, 1]) {
    const result = [];
    for (const slot of a.getSlots()) {
      if (slot.displayIndex < 0 || !slot.visible || !slot.parent.visible) continue;
      let collapsed = false;
      for (let bone = slot.parent; bone; bone = bone.parent) {
        const m = bone.globalTransformMatrix;
        if ([m.a, m.b, m.c, m.d].every(Number.isFinite) && Math.abs(m.a * m.d - m.b * m.c) < 1e-12) {
          collapsed = true;
          break;
        }
      }
      if (collapsed) continue;
      slot.updateTransformAndMatrix();
      const t = matrixValues(slot.globalTransformMatrix);
      const c = slot._colorTransform;
      const color = [c.redMultiplier, c.greenMultiplier, c.blueMultiplier, c.alphaMultiplier].map((v, i) => v * parentColor[i]);
      if (slot.childArmature) {
        result.push(...snapshot(slot.childArmature, multiply(parent, t), color));
        continue;
      }
      const tex = slot._textureData;
      if (!tex) continue;
      if (!slotIds.has(slot.name)) {
        slotIds.set(slot.name, slots.length);
        slots.push(slot.name);
      }
      t[4] -= t[0] * slot._pivotX + t[2] * slot._pivotY;
      t[5] -= t[1] * slot._pivotX + t[3] * slot._pivotY;
      const transform = multiply(parent, t).map(rounded);
      result.push({
        slot: slotIds.get(slot.name),
        texture: 0,
        region: [tex.region.x, tex.region.y, tex.region.width, tex.region.height],
        transform,
        color: color.map(rounded),
        rotated: !!tex.rotated,
        additive: slot._blendMode === 1,
      });
    }
    return result;
  }

  const clipNames = armature.animation.animationNames;
  for (const name of clipNames) {
    const clip = armature.armatureData.getAnimation(name);
    const count = Math.max(1, Math.min(180, Math.ceil((clip.duration || 1 / rigData.fps) * rigData.fps)));
    armature.animation.reset();
    const cfg = armature.animation.animationConfig;
    cfg.animation = name;
    cfg.actionEnabled = true;
    cfg.fadeInTime = 0;
    cfg.playTimes = 1;
    armature.animation.playConfig(cfg);
    const frames = [];
    const events = {};
    for (let index = 0; index < count; index++) {
      eventSink = [];
      armature.advanceTime(index === 0 ? 0 : 1 / rigData.fps);
      factory._dragonBones.advanceTime(0);
      frames.push(snapshot(armature));
      if (eventSink.length) events[index] = eventSink;
    }
    eventSink = [];
    armature.advanceTime(1 / rigData.fps + 1e-4);
    factory._dragonBones.advanceTime(0);
    if (eventSink.length) {
      const last = count - 1;
      events[last] = [...(events[last] ?? []), ...eventSink];
    }
    rigData.clips[name] = {duration: clip.duration, frames, events, bones: {}};
  }
  eventSink = null;
  armature.dispose();
  factory.clear();

  const defaultClip = chooseDefaultClip(clipNames);
  const refClip = rigData.clips[defaultClip];
  // Compute union bounds across first several non-empty frames for accurate sizing
  const sampleParts = [];
  for (let i = 0; i < refClip.frames.length; i += Math.max(1, Math.floor(refClip.frames.length / 6))) {
    sampleParts.push(...refClip.frames[i]);
  }
  const actorBounds = computeBounds(sampleParts.length ? sampleParts : (refClip.frames.find(f => f.length > 0) ?? []));
  let actorOrigin = [0, 0];
  if (spec.originMode === 'center' && !spec.id.startsWith('prj_')) {
    actorOrigin = [rounded(actorBounds[0] + actorBounds[2] / 2), rounded(actorBounds[1] + actorBounds[3] / 2)];
  } else if (spec.originMode === 'bottom') {
    actorOrigin = [rounded(actorBounds[0] + actorBounds[2] / 2), rounded(actorBounds[1] + actorBounds[3])];
  }

  const rigFile = path.join(rigsOut, `${spec.id}.rig.json.gz`);
  fs.writeFileSync(rigFile, gzipSync(JSON.stringify(rigData), {level: 9}));
  const actorFile = path.join(actorsOut, `${spec.id}.json`);
  const actorRes = res(actorFile);
  fs.writeFileSync(actorFile, JSON.stringify({
    format: 'sampled_actor_v1',
    default_clip: defaultClip,
    origin: actorOrigin,
    bounds: actorBounds,
    components: [{
      rig: res(rigFile),
      transform: identity,
      visible: true,
      default_clip: defaultClip,
      time_scale: 1.0,
      source_armature: resolved.armature,
    }],
    primary_component: 0,
    source: {skeleton: sourceBase, atlas: atlasBase, armature: resolved.armature},
  }) + '\n');

  const clipMeta = {};
  for (const [k, v] of Object.entries(rigData.clips)) {
    clipMeta[k] = {frames: v.frames.length, duration: rounded(v.duration)};
  }
  manifest[spec.id] = {
    actor: actorRes,
    default_clip: defaultClip,
    bounds: actorBounds,
    origin: actorOrigin,
    clips: clipMeta,
    armature: resolved.armature,
    texture: resolved.texture,
  };
  compiledRecords.push({
    id: spec.id,
    armature: resolved.armature,
    defaultClip,
    bounds: actorBounds,
    clips: Object.entries(clipMeta).map(([k, v]) => `${k}(${v.frames}f)`).join(', '),
  });
}

fs.writeFileSync(path.join(outRoot, 'manifest.json'), JSON.stringify(manifest, null, 2) + '\n', 'utf8');

const sourceLines = [
  '# 植物投射物与攻击特效资源来源',
  '',
  '由 `node Tools/compile_plant_vfx.mjs` 使用项目缓存的官方 `dragonBones-core.js` 离线编译生成，供 `CombatSystem` / `SampledActorPlayer` 复用。',
  '',
  '## 贴图复用与补充',
  '',
  `- 绝大多数特效直接复用已入库的 \`GodotPamDemo/assets/actor_library/textures/\` 共享图集（无重复贴图）。`,
  `- 补充复制未入库投射物图集（${copiedTextures.size} 张，均来自 \`verified-index.json\` 已校验资源）：`,
  ...[...copiedTextures.values()].map(t => `  - \`${t.name}\` <- \`${t.src}\`（SHA-256: \`${t.sha256}\`）`),
  '',
  `## 已编译投射物与攻击特效（${compiledRecords.length} 套）`,
  '',
  '| 特效 ID | Armature | 默认动作 | Bounds | 动作列表 |',
  '| --- | --- | --- | --- | --- |',
  ...compiledRecords.map(r => `| \`${r.id}\` | \`${r.armature}\` | \`${r.defaultClip}\` | \`${r.bounds.join(', ')}\` | ${r.clips} |`),
  '',
];
fs.writeFileSync(path.join(outRoot, 'SOURCE.md'), sourceLines.join('\n'), 'utf8');
console.log(`Compiled ${compiledRecords.length} plant VFX rigs (${copiedTextures.size} extra textures copied).`);
