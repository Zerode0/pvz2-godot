/** Compile rigs_fingersPowerUp armatures with the cached official DragonBones evaluator.
 * Emits project-owned sampled_rig_v1 & sampled_actor_v1 JSON files for Godot SampledActorPlayer.
 * Run: node Tools/compile_powerup_rigs.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import {fileURLToPath} from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const project = path.join(root, 'GodotPamDemo');
const rigDir = path.join(root, 'reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_fingersPowerUp');
const mintFxDir = path.join(root, 'reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_ParticleAnimate_MintFX');
const explosionSkeleton = path.join(root, 'reference/pam-resources/pvzge-actors-462f116/skeletons/c0be64d4-65a8-4732-8f07-a7dfc6aa1033.json');
const explosionAtlas = path.join(root, 'reference/pam-resources/pvzge-actors-462f116/atlases/f1a0a2e3-fda1-4121-9bc6-e9bddb2f30b9.json');
const outRoot = path.join(project, 'assets/powerups');
const rigsOut = path.join(outRoot, 'rigs');
const actorsOut = path.join(outRoot, 'actors');
fs.mkdirSync(rigsOut, {recursive: true});
fs.mkdirSync(actorsOut, {recursive: true});

const read = file => JSON.parse(fs.readFileSync(file, 'utf8'));
const write = (file, data) => fs.writeFileSync(file, JSON.stringify(data) + '\n');
const res = file => 'res://' + path.relative(project, file).replaceAll('\\', '/');

const context = vm.createContext({console: {log() {}, info() {}, assert() {}, warn: console.warn, error: console.error}});
vm.runInContext(fs.readFileSync(path.join(root, 'reference/dragonbones-tooling/dragonBones-core.js'), 'utf8'), context);
const db = context.dragonBones;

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

class Texture extends db.TextureData { static toString() { return '[class PowerupTexture]'; } }
class Atlas extends db.TextureAtlasData {
  static toString() { return '[class PowerupAtlas]'; }
  createTexture() { return db.BaseObject.borrowObject(Texture); }
}
class Slot extends db.Slot {
  static toString() { return '[class PowerupSlot]'; }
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
  a[0] * b[4] + a[2] * b[5] + a[4], a[1] * b[4] + a[3] * b[5] + a[5]
];

const powerupSkeletonPath = path.join(rigDir, 'skeleton.json');
const powerupAtlasPath = path.join(rigDir, 'atlas.json');
const mintFxSkeletonPath = path.join(mintFxDir, 'skeleton.json');
const mintFxAtlasPath = path.join(mintFxDir, 'atlas.json');
const pvzgeRoot = path.join(root, 'reference/pam-resources/pvzge-actors-462f116');
const runtimeExportRoot = path.join(root, 'reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export');
const pvzgeSkel = id => path.join(pvzgeRoot, 'skeletons', `${id}.json`);
const pvzgeAtlas = id => path.join(pvzgeRoot, 'atlases', `${id}.json`);
const rtSkel = id => path.join(runtimeExportRoot, 'skeletons', `${id}.json`);
const rtAtlas = id => path.join(runtimeExportRoot, 'atlases', `${id}.json`);
const actorLibTex = file => `res://assets/actor_library/textures/${file}`;

// Optional additive blend overrides for light/arc glow slots where appropriate.
const ADDITIVE_SLOTS = new Set([
  'power_zap_fingerLight',
  'power_zap_fingerArc',
  'power_fire_finger_par1Light',
  'power_fire_finger_par1Light1',
  'power_fire_finger_par1Light2',
  'power_fire_finger_par1Light3',
  'power_fire_finger_par1Light4',
  'power_fire_finger_par1Light41',
  'power_fire_finger_par1Light42',
  'power_fire_finger_par1Light43',
  'base',
  'ray',
  'fog',
  'fog1',
  'fog2',
  'fog21',
  'fog3',
  'fog31',
  'icon',
  'icon1',
  'icon2',
  'icon3',
  'icon4',
  'icon5',
]);

const SPECS = [
  {armature: 'PowerZapFinger', id: 'power_zap_finger', default_clip: 'Idle', time_scale: 1.0, key: 'rigs_fingersPowerUp', skeleton: powerupSkeletonPath, atlas: powerupAtlasPath},
  {armature: 'PowerZapPoint', id: 'power_zap_point', default_clip: 'Idle', time_scale: 1.0, key: 'rigs_fingersPowerUp', skeleton: powerupSkeletonPath, atlas: powerupAtlasPath},
  {armature: 'PowerFireFinger', id: 'power_fire_finger', default_clip: 'Idle', time_scale: 2.0, key: 'rigs_fingersPowerUp', skeleton: powerupSkeletonPath, atlas: powerupAtlasPath},
  {armature: 'PowerFireTile', id: 'power_fire_tile', default_clip: 'Play', time_scale: 1.0, key: 'rigs_fingersPowerUp', skeleton: powerupSkeletonPath, atlas: powerupAtlasPath},
  {armature: 'PowerTossWind', id: 'power_toss_wind', default_clip: 'Play', time_scale: 2.0, key: 'rigs_fingersPowerUp', skeleton: powerupSkeletonPath, atlas: powerupAtlasPath},
  {armature: 'MintFX', id: 'power_mint_fx', default_clip: 'Die', time_scale: 0.945, key: 'rigs_ParticleAnimate_MintFX', skeleton: mintFxSkeletonPath, atlas: mintFxAtlasPath, textureFile: 'ParticleAnimate_tex.png'},
  {armature: 'Explosion', id: 'power_mint_explosion', default_clip: 'Play', time_scale: 0.805, tailFadeFrames: 4, key: 'CherryBombExplosion', skeleton: explosionSkeleton, atlas: explosionAtlas, textureFile: 'mint_explosion_tex.png'},
  {armature: 'particle', id: 'power_mint_ail', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 5, key: 'AilMintVFX', skeleton: pvzgeSkel('c9e6905c-9209-476a-8c81-e1ab821f99dd'), atlas: pvzgeAtlas('2e7c10f7-1f83-466d-bc43-6f05346546c0'), textureRes: actorLibTex('9b6d453daff93efb0c4e79b9993a1261d2fd9c8e765d094451e300071a1a8480.png')},
  {armature: '_splat', id: 'power_mint_appease', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 3, key: 'AppeaseMintVFX', skeleton: pvzgeSkel('862deeb7-1494-443e-971c-285465122f4e'), atlas: pvzgeAtlas('b6a9d711-b7c9-4473-95bf-2927a109fe5a'), textureRes: actorLibTex('f2d31f95af7a30d7b9ee5f6940fd69ccca3959be01a51970862ec3bfdd501eee.png')},
  {armature: 'Prj', id: 'power_mint_arma_prj', default_clip: 'i', time_scale: 0.7, key: 'ArmaMintPrjVFX', skeleton: pvzgeSkel('b9d562fe-fe5e-4720-bd8b-8588b593c0de'), atlas: pvzgeAtlas('870fdd67-2e76-4b48-8329-c3574d4d5f26'), textureRes: actorLibTex('c1de9c1bf33cee589dae83cb350c026d4a6291be8c5e4dc1a9df2a861ec5e293.png')},
  {armature: 'Par', id: 'power_mint_arma_par', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 4, key: 'ArmaMintParVFX', skeleton: pvzgeSkel('b9d562fe-fe5e-4720-bd8b-8588b593c0de'), atlas: pvzgeAtlas('870fdd67-2e76-4b48-8329-c3574d4d5f26'), textureRes: actorLibTex('c1de9c1bf33cee589dae83cb350c026d4a6291be8c5e4dc1a9df2a861ec5e293.png')},
  {armature: 'DragPar', id: 'power_mint_conceal', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 5, key: 'ConcealMintVFX', skeleton: pvzgeSkel('5101a1d7-48ae-40ad-b4dc-5994ee25fbd9'), atlas: pvzgeAtlas('cfb3778d-990c-4ddc-9ba4-ecaaefc4a532'), textureRes: actorLibTex('4eb513adb004373565dea52a49c043a3eee956cbb311c7607f2d9ace3b6ce679.png')},
  {armature: 'GasExpl', id: 'power_mint_contain', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 6, key: 'ContainMintVFX', skeleton: pvzgeSkel('bc5c2eaa-6f11-4816-a17a-728548dc14ee'), atlas: pvzgeAtlas('e622e7ec-56f1-4342-bbf9-26578ec07dc5'), textureRes: actorLibTex('5bb72343411122f3f2ae55a757c67df661f8dad027eedc0a1dcfa9016238078f.png')},
  {armature: 'TransPar', id: 'power_mint_enchant', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 5, key: 'EnchantMintVFX', skeleton: pvzgeSkel('ee264bb3-9984-4c1a-be32-7f53013ae303'), atlas: pvzgeAtlas('c7f59398-a8a9-4ab3-a3b1-03c2be667ae8'), textureRes: actorLibTex('94d700bdaee0c13ce63f12490cca326d492c4e4f427b5099dfe05b05e82cc26d.png')},
  {armature: 'Par', id: 'power_mint_enforce', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 6, key: 'EnforceMintVFX', skeleton: pvzgeSkel('8cebc838-0da5-4bb5-a0d4-f63834fe51ef'), atlas: pvzgeAtlas('31e2e22a-105d-4584-bc60-2a37cdd00cdd'), textureRes: actorLibTex('3e2ac9736bcb3aaf3bbf7bfad460ba73ed78d2208c5ca433ad1c8650abeb3d1b.png')},
  {armature: 'splat', id: 'power_mint_enlighten', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 4, key: 'EnlightenMintVFX', skeleton: pvzgeSkel('79d27113-238f-4f1f-a645-c62e21e38669'), atlas: pvzgeAtlas('d3c469b4-641f-4fcb-87de-3445e34e46a7'), textureRes: actorLibTex('9813a2e5f1922b63a3de226baca108dedd45a9b91a9c4e809b8091bd9fc7d885.png')},
  {armature: '_ele', id: 'power_mint_fila', default_clip: 'i', time_scale: 0.9, tailFadeFrames: 6, key: 'FilaMintVFX', skeleton: pvzgeSkel('d7bdd4da-2fdd-4e84-a256-ee74d6fa3b8f'), atlas: pvzgeAtlas('b24fb767-a6a8-4319-b8cd-8bdcd3f6cace'), textureRes: actorLibTex('1500dc8f6af3f0c5f645820fad2e823f7679155c9d08610a82d374d3f13f2342.png')},
  {armature: 'AttackFire', id: 'power_mint_pepper', default_clip: 'Play1', time_scale: 0.7, tailFadeFrames: 4, key: 'PepperMintVFX', skeleton: pvzgeSkel('e2ef7232-ed91-4769-9a15-dac4e7bfe4fe'), atlas: pvzgeAtlas('56bd7416-c6c7-4820-9bc6-30e39c6ce362'), textureRes: actorLibTex('95a23ebcf04d60fa58a900a32bf64f38dbbb5c91b3c5c175b55b064256d96bc2.png')},
  {armature: 'WindUpper', id: 'power_mint_reinforce', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 5, key: 'ReinforceMintVFX', skeleton: pvzgeSkel('4076af18-7721-451f-8bb8-4bad57efd7c9'), atlas: pvzgeAtlas('7165c673-ab3b-4c07-b160-502b4aa8d4ac'), textureRes: actorLibTex('337ab87f382f42a1093659548cbd0eb46bf125df17d5cba3fed5c4af7d58f38d.png')},
  {armature: 'Saw', id: 'power_mint_spear_saw', default_clip: 'Idle', time_scale: 0.7, key: 'SpearMintSawVFX', skeleton: pvzgeSkel('92b5261d-1467-4ca2-bb6c-51dab19df49f'), atlas: pvzgeAtlas('6133c784-f1be-4647-bb3d-0b8df7129bd9'), textureRes: actorLibTex('5cfe6fc2768f381e04c28301eea44e656e76035c745c148a1d95692de287413e.png')},
  {armature: '_hit', id: 'power_mint_spear_hit', default_clip: 'Idle', time_scale: 0.7, tailFadeFrames: 4, key: 'SpearMintHitVFX', skeleton: pvzgeSkel('92b5261d-1467-4ca2-bb6c-51dab19df49f'), atlas: pvzgeAtlas('6133c784-f1be-4647-bb3d-0b8df7129bd9'), textureRes: actorLibTex('5cfe6fc2768f381e04c28301eea44e656e76035c745c148a1d95692de287413e.png')},
  {armature: 'AttackPar', id: 'power_mint_winter', default_clip: 'Play1', time_scale: 0.7, tailFadeFrames: 5, key: 'WinterMintVFX', skeleton: pvzgeSkel('deb74949-08f6-4a43-89eb-e3b3181797c5'), atlas: pvzgeAtlas('e385b002-08e6-4c7d-96b2-26e311b6433c'), textureRes: actorLibTex('e02bf6d2c11b397641e87551429355bf13b2cce357cc466a72788b7a12e902e0.png')},
  {armature: 'pea_g', id: 'power_mint_appease_pea', default_clip: 'Idle', time_scale: 0.7, key: 'PeaMegaVFX', skeleton: rtSkel('ff4ea709-95f2-4f10-a8f9-52e256f1795d'), atlas: rtAtlas('95ec2a8a-dace-42de-a76b-3d056c5adeee'), textureFile: 'pea_mega_tex.png'},
  {armature: 'par_g', id: 'power_mint_appease_par', default_clip: 'Play', time_scale: 0.7, tailFadeFrames: 4, key: 'PeaMegaParVFX', skeleton: rtSkel('ff4ea709-95f2-4f10-a8f9-52e256f1795d'), atlas: rtAtlas('95ec2a8a-dace-42de-a76b-3d056c5adeee'), textureFile: 'pea_mega_tex.png'},
  {armature: 'pea2', id: 'power_mint_appease_pea2', default_clip: 'Idle', time_scale: 0.7, key: 'PeaMegaChildVFX', skeleton: rtSkel('ff4ea709-95f2-4f10-a8f9-52e256f1795d'), atlas: rtAtlas('95ec2a8a-dace-42de-a76b-3d056c5adeee'), textureFile: 'pea_mega_tex.png'},
  {armature: '_groundFire', id: 'power_mint_pepper_ground', default_clip: 'Idle', time_scale: 0.7, tailFadeFrames: 4, key: 'PepperMintGroundVFX', skeleton: pvzgeSkel('e1c3664a-50bd-4c46-bc4a-26e96339984b'), atlas: pvzgeAtlas('85765288-a9aa-4a2a-9268-a39a8d28c8a5'), textureRes: actorLibTex('5bde0851f872f518887ba2bd5d7f8e99ba84493087c1146de407830758b714c6.png')},
  {armature: '_fogs', id: 'power_mint_winter_fog', default_clip: 'Idle', time_scale: 0.7, tailFadeFrames: 8, key: 'WinterMintFogVFX', skeleton: pvzgeSkel('82289366-5f79-41d9-8029-ee4208c1b2db'), atlas: pvzgeAtlas('dca13382-aaa1-47b4-ae1c-71c38868e001'), textureRes: actorLibTex('f35e566c4ca9f12510e514b5cd16e6e7e85c831de2fcd4aa5d650351150c38cf.png')},
  {armature: '_smk', id: 'power_mint_enchant_smk', default_clip: 'Spawn', time_scale: 0.7, tailFadeFrames: 6, key: 'EnchantMintSmkVFX', skeleton: pvzgeSkel('3857f482-4250-472c-98f1-c32ee0d99e48'), atlas: pvzgeAtlas('08685c00-8d49-4b71-964f-b1721313cd34'), textureRes: actorLibTex('407a90a40ce61b3bcf73ace49f2b69e3dec906585444fd13785e02b8614b270b.png')},
  {armature: '_light', id: 'power_mint_enlighten_light', default_clip: 'idle', time_scale: 0.7, tailFadeFrames: 8, key: 'EnlightenMintLightVFX', skeleton: pvzgeSkel('6b20711f-1e8c-44f5-925c-1e177f6582cd'), atlas: pvzgeAtlas('757a3281-212f-4515-8001-d947c3a314bb'), textureRes: actorLibTex('ad7de399fbc979ed4f1242f1316731fd118fab674cb3f4a2f70e65322606a173.png')},
];

for (const spec of SPECS) {
  const skeletonData = read(spec.skeleton);
  const atlasData = read(spec.atlas);
  const textureRes = spec.textureRes ?? res(path.join(outRoot, spec.textureFile ?? atlasData.imagePath));
  const factory = new Factory();
  const key = spec.key;
  factory.parseDragonBonesData(skeletonData, key);
  factory.parseTextureAtlasData(atlasData, null, key);
  const armature = factory.buildArmature(spec.armature, key, null, key);
  if (!armature) throw new Error('Missing armature: ' + spec.armature);

  const slots = [];
  const slotIds = new Map();
  const sourceBase = path.relative(root, spec.skeleton).replaceAll('\\', '/');
  const atlasBase = path.relative(root, spec.atlas).replaceAll('\\', '/');
  const rigData = {
    format: 'sampled_rig_v1',
    fps: armature.armatureData.frameRate,
    textures: [textureRes],
    slots,
    clips: {},
    source: {skeleton: sourceBase, atlas: atlasBase, armature: spec.armature},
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
        additive: slot._blendMode === 1 || ADDITIVE_SLOTS.has(slot.name),
      });
    }
    return result;
  }

  for (const name of armature.animation.animationNames) {
    const clip = armature.armatureData.getAnimation(name);
    const count = Math.max(1, Math.ceil(clip.duration * rigData.fps));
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
      const frameParts = snapshot(armature);
      if (spec.tailFadeFrames && index >= count - spec.tailFadeFrames) {
        const fade = (count - index) / (spec.tailFadeFrames + 1);
        for (const part of frameParts) {
          part.color[3] = rounded(part.color[3] * fade);
        }
      }
      frames.push(frameParts);
      if (eventSink.length) events[index] = eventSink;
    }
    rigData.clips[name] = {duration: clip.duration, frames, events, bones: {}};
  }
  eventSink = null;
  armature.dispose();
  factory.clear();

  const rigFile = path.join(rigsOut, `${spec.id}.rig.json`);
  write(rigFile, rigData);
  const actorFile = path.join(actorsOut, `${spec.id}.json`);
  write(actorFile, {
    format: 'sampled_actor_v1',
    default_clip: spec.default_clip,
    origin: [0, 0],
    components: [{
      rig: res(rigFile),
      transform: identity,
      visible: true,
      default_clip: spec.default_clip,
      time_scale: spec.time_scale,
      source_armature: spec.armature,
    }],
    primary_component: 0,
    source: {skeleton: sourceBase, armature: spec.armature},
  });
  console.log(`Compiled ${spec.id}: clips=${Object.keys(rigData.clips).join(',')}`);
}
