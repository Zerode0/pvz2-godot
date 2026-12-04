/** Compile the local actor library with the official DragonBones evaluator.
 * The JSON emitted here is a project-owned renderer format, not a DragonBones parser.
 * Run: node Tools/compile_actor_library.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {parseArgs} from 'node:util';
import {gzipSync,gunzipSync} from 'node:zlib';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const project = path.join(root, 'GodotPamDemo');
const source = path.join(root, 'reference/pam-resources/pvzge-actors-462f116');
const output = path.join(project, 'assets/actor_library');
const {values: args} = parseArgs({options: {'reuse-rigs': {type: 'boolean', default: false}}});
const read = file => JSON.parse(fs.readFileSync(file, 'utf8'));
const write = (file, data) => fs.writeFileSync(file, JSON.stringify(data) + '\n');
const res = file => 'res://' + path.relative(project, file).replaceAll('\\', '/');
for (const name of ['rigs', 'actors', 'textures', 'icons']) fs.mkdirSync(path.join(output, name), {recursive: true});
const library = read(path.join(source, 'library.json'));
const warnings = new Set();
if(args['reuse-rigs'] && fs.existsSync(path.join(output,'manifest.json')))
  for(const warning of read(path.join(output,'manifest.json')).warnings??[])warnings.add(warning);
let currentRigWarnings=null;
const recordWarning=(...items)=>{const message=items.join(' ');warnings.add(message);currentRigWarnings?.add(message);};
const context = vm.createContext({console: {log() {}, info() {}, assert() {},
  warn: recordWarning, error: recordWarning}});
vm.runInContext(fs.readFileSync(path.join(root, 'reference/dragonbones-tooling/dragonBones-core.js'), 'utf8'), context);
const db = context.dragonBones;
const vmParse = vm.runInContext('JSON.parse', context);
const readVm = file => vmParse(fs.readFileSync(file, 'utf8'));
let eventSink = null;
const proxy = () => ({dbInit() {}, dbClear() {}, dbUpdate() {}, dispose() {},
  hasDBEventListener: () => true,
  dispatchDBEvent(type, event) {
    if (eventSink && (type === 'frameEvent' || type === 'soundEvent'))
      eventSink.push({name: event.name, type, time: event.time});
  }});
class Texture extends db.TextureData { static toString() { return '[class ActorTexture]'; } }
class Atlas extends db.TextureAtlasData {
  static toString() { return '[class ActorAtlas]'; }
  createTexture() { return db.BaseObject.borrowObject(Texture); }
}
class Slot extends db.Slot {
  static toString() { return '[class ActorSlot]'; }
  _initDisplay() {} _disposeDisplay() {} _onUpdateDisplay() {} _addDisplay() {}
  _replaceDisplay() {} _removeDisplay() {} _updateZOrder() {} _updateVisible() {}
  _updateBlendMode() {} _updateColor() {} _updateFrame() {} _updateMesh() {}
  _updateGlueMesh() {} _updateTransform() {} _identityTransform() {}
}
class Factory extends db.BaseFactory {
  constructor() { super(); this._dragonBones = new db.DragonBones(proxy()); }
  _buildChildArmature(data,slot,display) {
    const fallback=this.externalArmatures?.[display.path];
    if(fallback && !data.data.getArmature(display.path))
      return this.buildArmature(display.path,fallback.skeleton,null,fallback.skeleton);
    return super._buildChildArmature(data,slot,display);
  }
  _buildTextureAtlasData(atlas) { return atlas ?? db.BaseObject.borrowObject(Atlas); }
  _buildArmature(data) {
    const armature = db.BaseObject.borrowObject(db.Armature);
    armature.init(data.armature, proxy(), {}, this._dragonBones); return armature;
  }
  _buildSlot(data, slotData, displays) {
    const slot = db.BaseObject.borrowObject(Slot); slot.init(slotData, displays, {}, {}); return slot;
  }
}
const identity = [1, 0, 0, 1, 0, 0];
const rounded = value => Math.round(value * 100000) / 100000;
const matrixValues = m => [m.a, m.b, m.c, m.d, m.tx, m.ty];
const multiply = (a,b) => [a[0]*b[0]+a[2]*b[1], a[1]*b[0]+a[3]*b[1],
  a[0]*b[2]+a[2]*b[3], a[1]*b[2]+a[3]*b[3], a[0]*b[4]+a[2]*b[5]+a[4], a[1]*b[4]+a[3]*b[5]+a[5]];
const point = (t,x,y) => [t[0]*x+t[2]*y+t[4], t[1]*x+t[3]*y+t[5]];
function bounds(parts) {
  const points = parts.filter(p => p.color[3] > 0.001).flatMap(p =>
    [[0,0],[p.region[2],0],[0,p.region[3]],[p.region[2],p.region[3]]].map(([x,y]) => point(p.transform,x,y)));
  if (!points.length) return [0,0,1,1];
  const xs=points.map(p=>p[0]), ys=points.map(p=>p[1]);
  const x=Math.min(...xs), y=Math.min(...ys);
  return [x,y,Math.max(...xs)-x,Math.max(...ys)-y].map(rounded);
}
const rigCache = new Map();
const textureCopies = new Map();
const previewData = data => ({fps:data.fps,textures:data.textures,
  clips:Object.fromEntries(Object.entries(data.clips).map(([name,clip])=>[name,{duration:clip.duration,frames:[clip.frames[0]],
    bones:Object.fromEntries(Object.entries(clip.bones??{}).map(([bone,frames])=>[bone,[frames[0]]]))}]))});
const externalArmatures={
  'skeletons/c46acb7a-8724-425a-a66e-4f19098ec207.json':{wheelRolling:{skeleton:'skeletons/c3c9b932-ea24-4bf7-b650-d350c8dc3574.json',atlas:'atlases/1437a270-2aa3-40c8-a66e-f9ffefaaa475.json',texture_image:'assets/resources/native/e9/e9c40b75-69c2-4ef1-8b75-0d3f4c6dfc20.png'}},
  'skeletons/4bfab7c0-80c4-4667-9510-d2a9338af1d1.json':{backFire_blue:{skeleton:'skeletons/a8e1a224-cdc8-4f9b-b80b-7b9a454cd02e.json',atlas:'atlases/562ffcdd-fbc0-463b-980b-c9a536c20231.json',texture_image:'assets/resources/native/36/3669038e-7f9b-4da1-a025-bf0895463bbd.png'}}
};
function textureFor(rig) {
  const entry = library.textures[rig.texture_image];
  if (!entry) throw new Error('Missing texture mapping: ' + rig.texture_image);
  const target = path.join(output, 'textures', path.basename(entry.local_path));
  if (!textureCopies.has(entry.local_path)) {
    if (!fs.existsSync(target)) fs.copyFileSync(path.join(root, entry.local_path), target);
    textureCopies.set(entry.local_path, res(target));
  }
  return res(target);
}
function sampleRig(rig) {
  const texture = textureFor(rig);
  const key = [rig.skeleton,rig.atlas,rig.armature,texture].join('|');
  if (rigCache.has(key)) return rigCache.get(key);
  const file = path.join(output, 'rigs', createHash('sha256').update(key).digest('hex').slice(0,24)+'.json.gz');
  if (args['reuse-rigs'] && fs.existsSync(file)) {
    const full=JSON.parse(gunzipSync(fs.readFileSync(file)).toString('utf8'));
    for(const warning of full.warnings??[])warnings.add(warning);
    const data=previewData(full); const record={file:res(file),data}; rigCache.set(key,record); return record;
  }
  currentRigWarnings=new Set();
  const factory=new Factory();
  const atlasTextures=new Map();
  factory.parseDragonBonesData(readVm(path.join(source,rig.skeleton)),rig.skeleton);
  // The official factory's first image lookup uses the skeleton registration key.
  atlasTextures.set(factory.parseTextureAtlasData(readVm(path.join(source,rig.atlas)),null,rig.skeleton),texture);
  factory.externalArmatures=externalArmatures[rig.skeleton];
  for(const fallback of Object.values(factory.externalArmatures??{})) {
    factory.parseDragonBonesData(readVm(path.join(source,fallback.skeleton)),fallback.skeleton);
    atlasTextures.set(factory.parseTextureAtlasData(readVm(path.join(source,fallback.atlas)),null,fallback.skeleton),textureFor(fallback));
  }
  const armature=factory.buildArmature(rig.armature,rig.skeleton,null,rig.skeleton);
  if (!armature) throw new Error('Missing armature: '+rig.armature);
  const slots=[];
  const slotIds=new Map();
  let sampling='';
  function snapshot(a,parent=identity,prefix='',parentColor=[1,1,1,1]) {
    const result=[];
    for (const slot of a.getSlots()) {
      if(slot.displayIndex<0 || !slot.visible || !slot.parent.visible) continue;
      // DragonBones's inheritScale=false decomposition is undefined below scale zero.
      // Such a source pose has no area to render (e.g. Spider Zomboss's first Spawn frames).
      let collapsed=false;
      for(let bone=slot.parent;bone;bone=bone.parent) {
        const m=bone.globalTransformMatrix;
        if([m.a,m.b,m.c,m.d].every(Number.isFinite) && Math.abs(m.a*m.d-m.b*m.c)<1e-12) {collapsed=true;break;}
      }
      if(collapsed)continue;
      slot.updateTransformAndMatrix();
      const t=matrixValues(slot.globalTransformMatrix), c=slot._colorTransform;
      const color=[c.redMultiplier,c.greenMultiplier,c.blueMultiplier,c.alphaMultiplier].map((v,i)=>v*parentColor[i]);
      const name=prefix+slot.name;
      if(!t.every(Number.isFinite)) throw new Error('Invalid slot '+rig.skeleton+' '+rig.armature+'/'+name+' '+sampling+' color='+JSON.stringify(color)+' bone='+JSON.stringify(matrixValues(slot.parent.globalTransformMatrix))+' global='+JSON.stringify(slot.global));
      if(slot.childArmature) {result.push(...snapshot(slot.childArmature,multiply(parent,t),name+'/',color));continue;}
      const tex=slot._textureData;
      if(!tex) continue;
      if(slot._meshData) throw new Error('Mesh unsupported by sampled image format: '+rig.armature+'/'+name);
      if(!slotIds.has(name)) {slotIds.set(name,slots.length);slots.push(name);}
      t[4]-=t[0]*slot._pivotX+t[2]*slot._pivotY;
      t[5]-=t[1]*slot._pivotX+t[3]*slot._pivotY;
      const transform=multiply(parent,t).map(rounded);
      if(!transform.every(Number.isFinite)) throw new Error('Nonfinite transform: '+rig.armature+'/'+name+' '+sampling+' parent='+JSON.stringify(parent)+' local='+JSON.stringify(t));
      const texturePath=atlasTextures.get(tex.parent);
      if(!texturePath)throw new Error('Unmapped evaluated atlas '+tex.name);
      if(!data.textures.includes(texturePath))data.textures.push(texturePath);
      result.push({slot:slotIds.get(name),texture:data.textures.indexOf(texturePath),region:[tex.region.x,tex.region.y,tex.region.width,tex.region.height],
        transform,color:color.map(rounded),rotated:!!tex.rotated,additive:slot._blendMode===1});
    }
    return result;
  }
  const data={format:'sampled_rig_v1',fps:armature.armatureData.frameRate,textures:[texture],slots,clips:{},
    source:{skeleton:rig.skeleton,atlas:rig.atlas,armature:rig.armature}};
  for(const name of armature.animation.animationNames) {
    const clip=armature.armatureData.getAnimation(name),count=Math.max(1,Math.ceil(clip.duration*data.fps));
    armature.animation.reset();
    const config=armature.animation.animationConfig;
    config.animation=name;config.actionEnabled=true;config.fadeInTime=0;config.playTimes=1;
    armature.animation.playConfig(config);
    const frames=[],events={},bones=Object.fromEntries(armature.getBones().filter(b=>/socket/i.test(b.name)).map(b=>[b.name,[]]));
    for(let index=0;index<count;index++) {
      sampling=name+' frame '+index;
      eventSink=[];
      armature.advanceTime(index===0?0:1/data.fps);
      factory._dragonBones.advanceTime(0);
      frames.push(snapshot(armature));
      for(const bone of Object.keys(bones)) {
        const transform=matrixValues(armature.getBone(bone).globalTransformMatrix).map(rounded);
        bones[bone].push(transform.every(Number.isFinite)?transform:[0,0,0,0,0,0]);
      }
      if(eventSink.length) events[index]=eventSink;
    }
    eventSink=[];
    armature.advanceTime(1/data.fps+1e-4);
    factory._dragonBones.advanceTime(0);
    if(eventSink.length) {
      const last=count-1;
      events[last]=[...(events[last]??[]),...eventSink];
    }
    data.clips[name]={duration:clip.duration,frames,events,bones};
  }
  eventSink=null;
  armature.dispose();factory.clear();factory._dragonBones.advanceTime(0);
  data.warnings=[...currentRigWarnings];currentRigWarnings=null;
  fs.writeFileSync(file,gzipSync(JSON.stringify(data),{level:9}));
  const record={file:res(file),data:previewData(data)};rigCache.set(key,record);
  if(rigCache.size%25===0) console.log('Sampled '+rigCache.size+' shared rigs');
  return record;
}
const descriptors=new Map();
const rigByPath=new Map();
function chooseClip(clips,group,fallback='') {
  const names=Object.keys(clips);
  const desired=group==='zombies'?['walk','walk1','idle','idle1']:['idle','idle1','idle2','broken0'];
  for(const candidate of desired) {
    const found=names.find(name=>name.toLowerCase()===candidate);if(found)return found;
  }
  if(names.includes(fallback))return fallback;
  return names.find(name=>/^(idle|walk|broken)/i.test(name)) ?? names[0] ?? '';
}
for(const item of library.entries) {
  const descriptor=read(path.join(source,item.descriptor)),components=[],nodes=new Map();
  for(const node of descriptor.nodes) {
    const r=node.angle*Math.PI/180,c=Math.cos(r),s=Math.sin(r);
    const local=[c*node.scale[0],-s*node.scale[0],s*node.scale[1],c*node.scale[1],node.position[0],-node.position[1]];
    const parent=nodes.get(node.path.slice(0,node.path.lastIndexOf('/')));
    const transform=multiply(parent?.transform??identity,local);
    const visible=(parent?.visible??true)&&node.active;
    nodes.set(node.path,{transform,visible});
    for(const rig of node.armatures) {
      const sampled=sampleRig(rig);rigByPath.set(sampled.file,sampled.data);
      components.push({rig:sampled.file,transform:transform.map(rounded),visible,
        default_clip:chooseClip(sampled.data.clips,item.group,rig.animation),time_scale:rig.time_scale,
        source_node:node.path,source_armature:rig.armature});
    }
  }
  const primary=components.find(c=>c.visible)??components[0];
  if(!primary) throw new Error('Descriptor has no rig: '+item.path);
  const actor={format:'sampled_actor_v1',default_clip:primary.default_clip,origin:[0,0],bounds:[0,0,1,1],components,
    primary_component:components.indexOf(primary),
    source:{descriptor:item.descriptor,path:item.path},sockets:Object.fromEntries([...nodes].filter(([key])=>/socket/i.test(key)).map(([key,n])=>[key,n.transform.map(rounded)]))};
  descriptors.set(item.path.toLowerCase(),{item,actor});
}
function firstParts(actor) {
  const parts=[];
  for(const component of actor.components) {
    if(!component.visible)continue;
    const rig=rigByPath.get(component.rig),clip=rig.clips[component.default_clip];
    if(!clip)continue;
    let transform=component.transform;
    if(component.attach) {
      const parent=actor.components[component.attach.component];
      const parentRig=rigByPath.get(parent.rig),bones=parentRig.clips[parent.default_clip].bones;
      transform=multiply(multiply(parent.transform,bones[component.attach.bone][0]),transform);
    }
    for(const p of clip.frames[0]) parts.push({...p,texture:rig.textures[p.texture],transform:multiply(transform,p.transform).map(rounded)});
  }
  return parts;
}
const base=read(path.join(project,'data/actors.json'));
const catalog={schema_version:1,includes:['res://data/pam_library.json'],reaction_catalog:'res://data/actor_reactions.json',visual_catalog:'res://data/actor_visuals.json',combat_catalog:'res://data/actor_combat.json',death_catalog:'res://data/actor_death_responses.json',plants:{...base.plants},zombies:{...base.zombies},source:{revision:library.revision,format:library.format},statistics:{}};
if(catalog.zombies.snowpea_test)catalog.zombies.snowpea_test={...catalog.zombies.snowpea_test,icon:'res://assets/pam_library/icons/snowpea_test.png'};
const usedDescriptors=new Set();
const previews={};
const mappings=[];
const armorFeatures=read(path.join(source,library.features.ArmorFeatures)).ARMORS;
const armorsById=new Map(armorFeatures.map(f=>[f.CODENAME,f]));
const zombieProps=new Map(read(path.join(source,'features/ZombieProps.json')).objects.flatMap(obj=>obj.aliases.map(alias=>[alias,obj.objdata])));
const armorBindings=[];
const unresolvedArmors=[];
function attachArmors(actor,feature) {
  if(!feature)return;
  const propId=feature.PROPS?.match(/^RTID\(([^@]+)@ZombieProps\)$/)?.[1]??feature.CODENAME;
  const props=zombieProps.get(propId);
  for(const armorId of props?.StartingArmors??[]) {
    const armorFeature=armorsById.get(armorId),armorEntry=descriptors.get(('armors/'+armorFeature?.RES+'ARMOR').toLowerCase());
    if(!armorEntry){unresolvedArmors.push({id:feature.CODENAME,armor:armorId,reason:'Missing armor descriptor'});continue;}
    const primaryIndex=actor.primary_component,primary=actor.components[primaryIndex];
    const bones=Object.keys(rigByPath.get(primary.rig).clips[primary.default_clip].bones);
    // BeachBasicZombie.armorParent uses coneSocket for cones/buckets, armorSocket for large helmets.
    const socketKind=feature.RES==='BeachBasic' && /^beach_armor[12]$/.test(armorId)?'cone':'armor';
    const bone=bones.find(name=>name.toLowerCase()===socketKind+'socket')??bones.find(name=>/armorsocket/i.test(name));
    if(!bone){unresolvedArmors.push({id:feature.CODENAME,armor:armorId,reason:'Missing sampled socket bone',bones});continue;}
    for(const component of armorEntry.actor.components)actor.components.push({...structuredClone(component),attach:{component:primaryIndex,bone}});
    armorBindings.push({id:feature.CODENAME,props:propId,armor:armorId,descriptor:armorEntry.item.descriptor,bone});
    usedDescriptors.add(armorEntry.item.path.toLowerCase());
  }
}
function addActor(id,title,group,entry,feature=null,category='character') {
  if(!entry) return false;
  if(catalog[group][id]) id='library_'+id;
  const actor=structuredClone(entry.actor);
  if(group==='zombies')attachArmors(actor,feature);
  const parts=firstParts(actor);
  actor.bounds=bounds(parts);
  actor.origin=[rounded(actor.bounds[0]+actor.bounds[2]/2),rounded(actor.bounds[1]+actor.bounds[3])];
  const file=path.join(output,'actors',id+'.json');
  write(file,actor);
  const height=group==='plants'?85:120;
  const definition={title,animation:res(file),display_scale:rounded(height/Math.max(1,actor.bounds[3])),height,
    health:group==='plants'?160:360,icon:res(path.join(output,'icons',id+'.png')),animation_test:true,
    category,source_descriptor:entry.item.descriptor,source_codename:feature?.CODENAME??'',
    source_world:feature?.OBTAINWORLD??'',idle_clip:actor.default_clip};
  if(group==='plants')Object.assign(definition,{cost:0,recharge:0.1,behavior:'display'});
  else {
    const primary=actor.components.find(c=>c.visible)??actor.components[0];
    const names=Object.keys(rigByPath.get(primary.rig).clips);
    Object.assign(definition,{speed:category==='armor'?0:20,bite_damage:30,bite_interval:0.8,
      walk_clip:actor.default_clip,bite_clip:names.find(n=>/^(eat|smash|attack|stab|punch|push|stomp|bite)$/i.test(n))??actor.default_clip});
  }
  catalog[group][id]=definition;
  previews[id]={icon:definition.icon,bounds:actor.bounds,parts};
  usedDescriptors.add(entry.item.path.toLowerCase());
  mappings.push({id,group,title,descriptor:entry.item.descriptor,category});
  return true;
}
const missing=[];
for(const group of ['plants','zombies']) {
  const featureName=group==='plants'?'PlantFeatures':'ZombieFeatures';
  const features=read(path.join(source,library.features[featureName]))[group.toUpperCase()];
  for(const feature of features) {
    const resource=group==='plants'?feature.RES?.Plant:feature.RES;
    const key=group+'/'+resource+(group==='plants'?'PLANT':'ZOMBIE');
    const entry=descriptors.get(key.toLowerCase());
    if(!addActor(feature.CODENAME,feature.NAME?.zh??feature.NAME?.en??feature.CODENAME,group,entry,feature)) missing.push({group,codename:feature.CODENAME,descriptor:key});
  }
}
for(const {item,actor} of descriptors.values()) {
  if(usedDescriptors.has(item.path.toLowerCase()))continue;
  const group=item.group==='plants'?'plants':'zombies';
  const name=item.path.split('/').at(-1),id='animation_'+name.toLowerCase();
  const armor=armorFeatures.find(a=>a.RES+'ARMOR'===name);
  const title=armor?armor.RES+'（护甲部件）':name.replace(/PLANT$/,'').replace(/ZOMBIE$/,'').replace(/DIS$/,'（展示变体）');
  addActor(id,title,group,{item,actor},null,item.group==='armors'?'armor':'variant');
}
catalog.statistics={plants:Object.keys(catalog.plants).length,zombies:Object.keys(catalog.zombies).length,
  descriptors:descriptors.size,rigs:rigCache.size,textures:textureCopies.size,
  clips:[...rigCache.values()].reduce((sum,r)=>sum+Object.keys(r.data.clips).length,0),armor_bindings:armorBindings.length,unresolved_features:missing,unresolved_armors:unresolvedArmors};
write(path.join(project,'data/actor_library.json'),catalog);
write(path.join(output,'previews.json'),previews);
write(path.join(output,'manifest.json'),{schema_version:1,source:library.source_repository,revision:library.revision,
  evaluator:'Official DragonBones core 5.6.200',statistics:catalog.statistics,mappings,armor_bindings:armorBindings,external_armatures:externalArmatures,
  omitted_ui_sprites:['zombies/KongfuBronzeStatueZOMBIE/health_shower (uses the game health bar)'],
  source_gaps:['EgyptZombossMech storm_here references snowyBase, absent from the source library'],warnings:[...warnings]});
console.log(JSON.stringify(catalog.statistics));
