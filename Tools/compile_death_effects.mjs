/** Compile official ZombieAsh / Shock replacement death armatures with the cached official DragonBones evaluator.
 * Emits project-owned sampled_rig_v1 (.json.gz) and sampled_actor_v1 (.json) files for Godot SampledActorPlayer.
 * Run: node Tools/compile_death_effects.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {gzipSync} from 'node:zlib';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const project = path.join(root, 'GodotPamDemo');
const addDb = path.join(root, 'reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art');
const pvzgeActors = path.join(root, 'reference/pam-resources/pvzge-actors-462f116');
const pvzgeNative = path.join(root, 'reference/research/pvzge_web-readonly/docs/assets/resources/native');

const outRoot = path.join(project, 'assets/death_effects');
const rigsOut = path.join(outRoot, 'rigs');
const actorsOut = path.join(outRoot, 'actors');
const texOut = path.join(outRoot, 'textures');
for (const d of [rigsOut, actorsOut, texOut]) fs.mkdirSync(d, {recursive: true});

const res = file => 'res://' + path.relative(project, file).replaceAll('\\', '/');
const sha256 = file => createHash('sha256').update(fs.readFileSync(file)).digest('hex');

const context = vm.createContext({console: {log() {}, info() {}, assert() {}, warn: console.warn, error: console.error}});
vm.runInContext(fs.readFileSync(path.join(root, 'reference/dragonbones-tooling/dragonBones-core.js'), 'utf8'), context);
const db = context.dragonBones;
// Parse inside the VM realm so DragonBones's `rawData instanceof Array` checks succeed for frame `events`.
const vmParse = vm.runInContext('JSON.parse', context);
const readVm = file => vmParse(fs.readFileSync(file, 'utf8'));
const write = (file, data) => fs.writeFileSync(file, JSON.stringify(data) + '\n');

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

class Texture extends db.TextureData { static toString() { return '[class DeathEffectTexture]'; } }
class Atlas extends db.TextureAtlasData {
  static toString() { return '[class DeathEffectAtlas]'; }
  createTexture() { return db.BaseObject.borrowObject(Texture); }
}
class Slot extends db.Slot {
  static toString() { return '[class DeathEffectSlot]'; }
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

// Copy the two Cocos-verified generic zombieAsh textures into assets/death_effects/textures/
const COPIED_TEXTURES = [
  {
    name: 'zombie_ash_tough_tex.png',
    src: path.join(pvzgeNative, '4f/4f288b06-0427-484d-91e5-712bf41b1b19.png'),
    cocBundle: 'import/06/06b8259f5.json (uuid 4f288b06-0427-484d-91e5-712bf41b1b19@6c48a)',
  },
  {
    name: 'zombie_ash_gargantuar_tex.png',
    src: path.join(pvzgeNative, 'f8/f861ec89-2ec5-45f6-9c33-14676edf2dba.png'),
    cocBundle: 'import/05/0506b3b5c.json (uuid f861ec89-2ec5-45f6-9c33-14676edf2dba@6c48a)',
  },
];

const textureRecords = [];
for (const item of COPIED_TEXTURES) {
  const dst = path.join(texOut, item.name);
  if (fs.existsSync(item.src)) {
    fs.copyFileSync(item.src, dst);
  } else if (!fs.existsSync(dst)) {
    throw new Error('Missing source texture: ' + item.src);
  }
  textureRecords.push({
    name: item.name,
    res: res(dst),
    src: path.relative(root, item.src).replaceAll('\\', '/'),
    cocBundle: item.cocBundle,
    sha256: sha256(dst),
  });
}

const toughSkel = path.join(addDb, 'rigs_zombieAsh_Tough/skeleton.json');
const toughAtlas = path.join(addDb, 'rigs_zombieAsh_Tough/atlas.json');
const toughTex = res(path.join(texOut, 'zombie_ash_tough_tex.png'));

const gargSkel = path.join(addDb, 'rigs_zombieAsh_GargantuarAsh/skeleton.json');
const gargAtlas = path.join(addDb, 'rigs_zombieAsh_GargantuarAsh/atlas.json');
const gargTex = res(path.join(texOut, 'zombie_ash_gargantuar_tex.png'));

const actorTex = name => `res://assets/actor_library/textures/${name}`;

const SPECS = [
  {id: 'ash_normal', armature: 'Normal', default_clip: 'PlayFloor', skeleton: toughSkel, atlas: toughAtlas, texture: toughTex},
  {id: 'ash_tough', armature: 'Tough', default_clip: 'PlayFloor', skeleton: toughSkel, atlas: toughAtlas, texture: toughTex},
  {id: 'ash_imp', armature: 'Imp', default_clip: 'PlayFloor', skeleton: toughSkel, atlas: toughAtlas, texture: toughTex},
  {id: 'ash_gargantuar', armature: 'GargantuarAsh', default_clip: 'PlayFloor', skeleton: gargSkel, atlas: gargAtlas, texture: gargTex},
  {
    id: 'ash_allstar', armature: 'ash', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/ea00e30f-9dc8-4a6f-84e2-446f414675a3.json'),
    atlas: path.join(pvzgeActors, 'atlases/aa7df780-174d-4012-95f3-7aea4ec312b1.json'),
    texture: actorTex('c6c290a7612123d5060c1ed84d7adab4e2fdd699e92f99c0a4da7034a5cf1f9d.png'),
  },
  {
    id: 'ash_balloon', armature: 'Ash', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/899c8078-80c8-4c64-b9a1-d0e8dfd471bf.json'),
    atlas: path.join(pvzgeActors, 'atlases/b45dea63-3bc6-4a19-97ec-f5ad492daba2.json'),
    texture: actorTex('2b374e9538c27d046442cca05667588e6b01fa1cd1a07b3bdbecf55e9dea558f.png'),
  },
  {
    id: 'ash_sportz_balloon', armature: 'Ash', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/9bcf0b48-d76e-4916-873a-a307a1220a94.json'),
    atlas: path.join(pvzgeActors, 'atlases/016fed3d-7b1a-4264-9f61-e7c2ef11fb36.json'),
    texture: actorTex('571e7a687dee16c169028cfad32294e2f86a41c57d94c89a47025bbdff9afe44.png'),
  },
  {
    id: 'ash_bug', armature: 'BugAsh', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/5098a7dd-8cd5-4a6c-9ddb-5ba6f3a9cc30.json'),
    atlas: path.join(pvzgeActors, 'atlases/84bc10a0-3573-4f3d-9637-fc6843b6a1a3.json'),
    texture: actorTex('84b363c6d4e599cb48a637e7561ba245bddb9274926695081916e85c82e57e2e.png'),
  },
  {
    id: 'ash_chicken', armature: 'ChickenAsh', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/3296e039-a321-458f-9057-f88cc3a59d93.json'),
    atlas: path.join(pvzgeActors, 'atlases/e880329c-c9ec-4c5d-a523-815be8a9cb2d.json'),
    texture: actorTex('8dafccad50ea4f908e3f865260bebb1e46183b64fb9dcb6bbda192023fec6072.png'),
  },
  {
    id: 'ash_chicken_pumpkin', armature: 'ChickenAshPumpkin', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/3296e039-a321-458f-9057-f88cc3a59d93.json'),
    atlas: path.join(pvzgeActors, 'atlases/e880329c-c9ec-4c5d-a523-815be8a9cb2d.json'),
    texture: actorTex('8dafccad50ea4f908e3f865260bebb1e46183b64fb9dcb6bbda192023fec6072.png'),
  },
  {
    id: 'ash_turkey', armature: 'ChickenAsh', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/df0c239f-829a-4b6f-b707-041522dd0ae4.json'),
    atlas: path.join(pvzgeActors, 'atlases/11e70d2f-fdc3-48ae-87d0-6d39bc431085.json'),
    texture: actorTex('1a2177f12c3631ce71ebc23933065c7497c5ac059fc4b9a26e2121ec567d6a7d.png'),
  },
  {
    id: 'ash_jane', armature: 'Ash', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/f45acdda-601b-4b98-8088-6e2d6cee6abf.json'),
    atlas: path.join(pvzgeActors, 'atlases/9ec5bd97-7901-48e8-b100-2bc701a67f94.json'),
    texture: actorTex('1253a6283e7385a4eb55b1c3842ca88af2f3fa43f5337c3f86bf2fd38f081c2a.png'),
  },
  {
    id: 'ash_parrot', armature: 'ParrotAsh', default_clip: 'PlaySky',
    skeleton: path.join(pvzgeActors, 'skeletons/38e3080b-6f84-4119-bafe-e06481344094.json'),
    atlas: path.join(pvzgeActors, 'atlases/930cc299-3efd-435a-984a-9c83498aade6.json'),
    texture: actorTex('bce8b5654b8d958a5b2993a2c771e0a7000fa5ca2962bc0037c1fa2e3b9cd93b.png'),
  },
  {
    id: 'ash_pelican', armature: 'AshPelican', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/739cd6f3-c8df-4f77-9d5d-fbe3aadfd232.json'),
    atlas: path.join(pvzgeActors, 'atlases/66d9fdd6-13cc-49d3-92d1-4f61afc766db.json'),
    texture: actorTex('1f1e43276ead0c7f6bf3460c15a6848e916d53f10ccdcbb25efdffa69c4604bd.png'),
  },
  {
    id: 'ash_seagull', armature: 'AshSeagull', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/739cd6f3-c8df-4f77-9d5d-fbe3aadfd232.json'),
    atlas: path.join(pvzgeActors, 'atlases/66d9fdd6-13cc-49d3-92d1-4f61afc766db.json'),
    texture: actorTex('1f1e43276ead0c7f6bf3460c15a6848e916d53f10ccdcbb25efdffa69c4604bd.png'),
  },
  {
    id: 'ash_weasel', armature: 'WeaselAsh', default_clip: 'PlayFloor',
    skeleton: path.join(pvzgeActors, 'skeletons/cc5814bb-917a-4bee-84e9-9b21e052ff5d.json'),
    atlas: path.join(pvzgeActors, 'atlases/fbccd3d8-f6c4-4ba0-9706-ed6e078baf11.json'),
    texture: actorTex('a9c37e8b729a8cdedaa0a7ee318d37ab4ca456e191875c49607b94f57fb1ca99.png'),
  },
];

const compiledRecords = [];

for (const spec of SPECS) {
  const skeletonData = readVm(spec.skeleton);
  const atlasData = readVm(spec.atlas);
  const factory = new Factory();
  const key = spec.id;
  factory.parseDragonBonesData(skeletonData, key);
  factory.parseTextureAtlasData(atlasData, null, key);
  const armature = factory.buildArmature(spec.armature, key, null, key);
  if (!armature) throw new Error('Missing armature: ' + spec.armature + ' in ' + spec.skeleton);

  const slots = [];
  const slotIds = new Map();
  const sourceBase = path.relative(root, spec.skeleton).replaceAll('\\', '/');
  const atlasBase = path.relative(root, spec.atlas).replaceAll('\\', '/');
  const rigData = {
    format: 'sampled_rig_v1',
    fps: armature.armatureData.frameRate,
    textures: [spec.texture],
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
        additive: slot._blendMode === 1,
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
      frames.push(snapshot(armature));
      if (eventSink.length) events[index] = eventSink;
    }
    // Flush boundary events scheduled at frame `count` onto the final frame `count - 1`.
    // Add a small epsilon so IEEE-754 drift (e.g. 30 * (1/30) < 1.0) still crosses the end frame.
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

  // Compute foot-aligned origin from PlayFloor, and use max(PlayFloor, Shock) height for scale bounds
  // so glowing Shock silhouettes (e.g. ChickenAsh, BalloonAsh) never scale taller than the unit height.
  const refClip = rigData.clips.PlayFloor ?? rigData.clips[spec.default_clip] ?? rigData.clips.Shock;
  const refParts = refClip.frames.find(f => f.length > 0) ?? [];
  const floorBounds = computeBounds(refParts);
  const shockClip = rigData.clips.Shock;
  const shockParts = shockClip ? (shockClip.frames.find(f => f.length > 0) ?? []) : [];
  const shockBounds = shockParts.length ? computeBounds(shockParts) : floorBounds;
  const actorBounds = [
    floorBounds[0],
    Math.min(floorBounds[1], shockBounds[1]),
    Math.max(floorBounds[2], shockBounds[2]),
    Math.max(floorBounds[3], shockBounds[3]),
  ].map(rounded);
  const actorOrigin = [rounded(floorBounds[0] + floorBounds[2] / 2), rounded(floorBounds[1] + floorBounds[3])];

  const rigFile = path.join(rigsOut, `${spec.id}.rig.json.gz`);
  fs.writeFileSync(rigFile, gzipSync(JSON.stringify(rigData), {level: 9}));
  const actorFile = path.join(actorsOut, `${spec.id}.json`);
  write(actorFile, {
    format: 'sampled_actor_v1',
    default_clip: spec.default_clip,
    origin: actorOrigin,
    bounds: actorBounds,
    components: [{
      rig: res(rigFile),
      transform: identity,
      visible: true,
      default_clip: spec.default_clip,
      time_scale: 1.0,
      source_armature: spec.armature,
    }],
    primary_component: 0,
    source: {skeleton: sourceBase, atlas: atlasBase, armature: spec.armature},
  });

  const clipSummary = Object.entries(rigData.clips).map(([k, v]) => {
    const evNames = Object.entries(v.events).map(([fi, list]) => `${list.map(e => e.name).join('+')}@${fi}`);
    return `${k}(${v.frames.length}f${evNames.length ? ':' + evNames.join(',') : ''})`;
  }).join(', ');
  compiledRecords.push({id: spec.id, armature: spec.armature, bounds: actorBounds, origin: actorOrigin, clips: clipSummary, skeleton: sourceBase, texture: spec.texture});
  console.log(`Compiled ${spec.id.padEnd(20)} bounds=[${actorBounds.join(', ')}] clips: ${clipSummary}`);
}

const sourceLines = [
  '# 僵尸化灰／电击死亡替代资源来源',
  '',
  '由 `node Tools/compile_death_effects.mjs` 使用项目缓存的官方 `dragonBones-core.js` 离线编译生成，供 `SampledActorPlayer` 通过 `death_responses` (`mode: "replace"`) 调用。',
  '',
  '## 通用僵尸灰烬贴图（从固定 PVZGE Cocos 资源链核对并复制）',
  '',
  '来源构建：`Gzh0821/pvzge_web@462f1161d5a29423409002936f2e05f1c24ac630`（本地镜像 `reference/research/pvzge_web-readonly/`）。',
  '',
  ...textureRecords.map(t => `- \`${t.name}\` <- \`${t.src}\`（Cocos 映射：${t.cocBundle}；SHA-256: \`${t.sha256}\`）`),
  '',
  '其余 12 套角色专属灰烬（Allstar、Balloon、SportzBalloon、Bug、Chicken、ChickenPumpkin、Turkey、Jane、Parrot、Pelican、Seagull、Weasel）直接复用已入库的 `GodotPamDemo/assets/actor_library/textures/` 共享图集，无重复图片。',
  '',
  '## 已编译替代效果（16 套）',
  '',
  '| 效果 ID | 骨架 Armature | 尺寸 Bounds | 动作与源帧事件 |',
  '| --- | --- | --- | --- |',
  ...compiledRecords.map(r => `| \`${r.id}\` | \`${r.armature}\` | \`${r.bounds.join(', ')}\` | ${r.clips} |`),
  '',
];
fs.writeFileSync(path.join(outRoot, 'SOURCE.md'), sourceLines.join('\n'), 'utf8');
console.log(`Done: compiled ${compiledRecords.length} death replacement effects.`);
