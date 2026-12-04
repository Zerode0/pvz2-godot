/** Refresh compiled DragonBones frame events in existing GodotPamDemo/assets/actor_library/rigs/*.json.gz
 * using the cached official dragonBones-core.js with VM-realm JSON parsing.
 * Run: node Tools/refresh_rig_events.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import {fileURLToPath} from 'node:url';
import {gunzipSync, gzipSync} from 'node:zlib';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const source = path.join(root, 'reference/pam-resources/pvzge-actors-462f116');
const rigsDir = path.join(root, 'GodotPamDemo/assets/actor_library/rigs');

const context = vm.createContext({console: {log() {}, info() {}, assert() {}, warn() {}, error() {}}});
vm.runInContext(fs.readFileSync(path.join(root, 'reference/dragonbones-tooling/dragonBones-core.js'), 'utf8'), context);
const db = context.dragonBones;
const vmParse = vm.runInContext('JSON.parse', context);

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

class Texture extends db.TextureData { static toString() { return '[class RefreshTexture]'; } }
class Atlas extends db.TextureAtlasData {
  static toString() { return '[class RefreshAtlas]'; }
  createTexture() { return db.BaseObject.borrowObject(Texture); }
}
class Slot extends db.Slot {
  static toString() { return '[class RefreshSlot]'; }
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

const skelCache = new Map();
function readSkel(rel) {
  if (!skelCache.has(rel)) {
    skelCache.set(rel, vmParse(fs.readFileSync(path.join(source, rel), 'utf8')));
  }
  return skelCache.get(rel);
}

const rigFiles = fs.readdirSync(rigsDir).filter(f => f.endsWith('.json.gz')).sort();
let updatedRigs = 0;
let totalEventsAdded = 0;

for (const fname of rigFiles) {
  const full = path.join(rigsDir, fname);
  const rig = JSON.parse(gunzipSync(fs.readFileSync(full)).toString('utf8'));
  const src = rig.source;
  if (!src?.skeleton || !src?.armature) continue;
  const skelPath = path.join(source, src.skeleton);
  if (!fs.existsSync(skelPath)) continue;

  const factory = new Factory();
  factory.parseDragonBonesData(readSkel(src.skeleton), src.skeleton);
  const armature = factory.buildArmature(src.armature, src.skeleton, null, src.skeleton);
  if (!armature) {
    factory.clear();
    continue;
  }

  let changed = false;
  for (const clipName of Object.keys(rig.clips)) {
    const clipData = rig.clips[clipName];
    const anim = armature.armatureData.getAnimation(clipName);
    if (!anim) continue;
    const count = clipData.frames.length;
    armature.animation.reset();
    const cfg = armature.animation.animationConfig;
    cfg.animation = clipName;
    cfg.actionEnabled = true;
    cfg.fadeInTime = 0;
    cfg.playTimes = 1;
    armature.animation.playConfig(cfg);

    const events = {};
    for (let index = 0; index < count; index++) {
      eventSink = [];
      armature.advanceTime(index === 0 ? 0 : 1 / rig.fps);
      factory._dragonBones.advanceTime(0);
      if (eventSink.length) events[index] = eventSink;
    }
    eventSink = [];
    armature.advanceTime(1 / rig.fps + 1e-4);
    factory._dragonBones.advanceTime(0);
    if (eventSink.length) {
      const last = count - 1;
      events[last] = [...(events[last] ?? []), ...eventSink];
    }

    const prevJson = JSON.stringify(clipData.events ?? {});
    const nextJson = JSON.stringify(events);
    if (prevJson !== nextJson) {
      clipData.events = events;
      changed = true;
      totalEventsAdded += Object.values(events).reduce((s, arr) => s + arr.length, 0);
    }
  }
  eventSink = null;
  armature.dispose();
  factory.clear();

  if (changed) {
    fs.writeFileSync(full, gzipSync(JSON.stringify(rig), {level: 9}));
    updatedRigs++;
  }
}

console.log(`Refreshed ${rigFiles.length} rigs: updated ${updatedRigs} rigs with ${totalEventsAdded} compiled events.`);
