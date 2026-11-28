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

const skeletonData = read(path.join(rigDir, 'skeleton.json'));
const atlasData = read(path.join(rigDir, 'atlas.json'));
const textureRes = res(path.join(outRoot, atlasData.imagePath));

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
]);

const SPECS = [
  {armature: 'PowerZapFinger', id: 'power_zap_finger', default_clip: 'Idle', time_scale: 1.0},
  {armature: 'PowerZapPoint', id: 'power_zap_point', default_clip: 'Idle', time_scale: 1.0},
  {armature: 'PowerFireFinger', id: 'power_fire_finger', default_clip: 'Idle', time_scale: 2.0},
  {armature: 'PowerFireTile', id: 'power_fire_tile', default_clip: 'Play', time_scale: 1.0},
  {armature: 'PowerTossWind', id: 'power_toss_wind', default_clip: 'Play', time_scale: 2.0},
];

for (const spec of SPECS) {
  const factory = new Factory();
  const key = 'rigs_fingersPowerUp';
  factory.parseDragonBonesData(skeletonData, key);
  factory.parseTextureAtlasData(atlasData, null, key);
  const armature = factory.buildArmature(spec.armature, key, null, key);
  if (!armature) throw new Error('Missing armature: ' + spec.armature);

  const slots = [];
  const slotIds = new Map();
  const rigData = {
    format: 'sampled_rig_v1',
    fps: armature.armatureData.frameRate,
    textures: [textureRes],
    slots,
    clips: {},
    source: {skeleton: 'rigs_fingersPowerUp/skeleton.json', atlas: 'rigs_fingersPowerUp/atlas.json', armature: spec.armature},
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
      frames.push(snapshot(armature));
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
    source: {skeleton: 'rigs_fingersPowerUp/skeleton.json', armature: spec.armature},
  });
  console.log(`Compiled ${spec.id}: clips=${Object.keys(rigData.clips).join(',')}`);
}
