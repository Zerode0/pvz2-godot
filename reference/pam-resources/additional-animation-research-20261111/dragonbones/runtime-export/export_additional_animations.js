async () => {
  const cc = window.__additionalCC;
  const bundle = cc.assetManager.getBundle("resources");
  const groups = new Set([
    "projectiles", "lawns", "worldmaps", "tombstones", "tiles", "tileliquids",
    "resouce_prefabs", "dinosaurs", "vases", "pinatas", "note", "cursor",
    "cursor_soft", "cursor_void",
  ]);
  const result = {entries: [], failures: [], assets: {}, scanned_prefabs: 0, categories: {}};
  const saved = new Set();
  const load = (name, type = cc.Prefab) => new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("Timed out loading " + name)), 25000);
    bundle.load(name, type, (error, value) => {
      clearTimeout(timer);
      error ? reject(error) : resolve(value);
    });
  });
  const saveAsset = async (asset, data, category) => {
    if (!asset || !data) return null;
    const name = category + "/" + asset.uuid + ".json";
    if (!saved.has(name)) {
      await window.saveAdditionalAnimation(name, typeof data === "string" ? data : JSON.stringify(data));
      saved.add(name);
    }
    return name;
  };
  const prefabs = bundle.getDirWithPath("", cc.Prefab)
    .map(info => ({path: info.path, group: info.path.split("/")[0]}))
    .filter(info => groups.has(info.group));
  result.scanned_prefabs = prefabs.length;
  for (const info of prefabs) result.categories[info.group] = (result.categories[info.group] || 0) + 1;
  for (const info of prefabs) {
    let root;
    try {
      const prefab = await load(info.path);
      root = cc.instantiate(prefab);
      const entry = {group: info.group, path: info.path, prefab_uuid: prefab.uuid, nodes: []};
      const walk = async (node, parent) => {
        const nodePath = parent ? parent + "/" + node.name : node.name;
        const data = {path: nodePath, active: node.active,
          position: [node.position.x, node.position.y], scale: [node.scale.x, node.scale.y],
          angle: node.angle, armatures: [], sprites: [], animations: []};
        for (const component of node.components) {
          if (component instanceof cc.dragonBones.ArmatureDisplay) {
            const dragon = component.dragonAsset;
            const atlas = component.dragonAtlasAsset;
            data.armatures.push({armature: component.armatureName, animation: component.animationName,
              time_scale: component.timeScale,
              skeleton: await saveAsset(dragon, dragon?.dragonBonesJson || dragon?._dragonBonesJson, "skeletons"),
              atlas: await saveAsset(atlas, atlas?.atlasJson || atlas?._atlasJson, "atlases"),
              texture_uuid: atlas?.texture?.uuid, texture_image: atlas?.texture?.image?.nativeUrl});
          } else if (component && Array.isArray(component.clips) && component.clips.length) {
            data.animations.push({component: component.constructor?.name || "Animation",
              default_clip: component.defaultClip?.name || null,
              clips: component.clips.map(clip => clip?.name).filter(Boolean)});
          }
          if (component instanceof cc.Sprite && component.spriteFrame) {
            const frame = component.spriteFrame;
            data.sprites.push({uuid: frame.uuid, name: frame.name, rect: frame.rect,
              rotated: frame.rotated, original_size: frame.originalSize, offset: frame.offset,
              texture_image: frame.texture?.image?.nativeUrl});
          }
        }
        entry.nodes.push(data);
        for (const child of node.children) await walk(child, nodePath);
      };
      await walk(root, "");
      const armatures = entry.nodes.reduce((sum, node) => sum + node.armatures.length, 0);
      const animations = entry.nodes.reduce((sum, node) => sum + node.animations.length, 0);
      if (armatures || animations) {
        const descriptor = "actors/" + info.path + ".json";
        await window.saveAdditionalAnimation(descriptor, JSON.stringify(entry));
        result.entries.push({group: info.group, path: info.path, prefab_uuid: prefab.uuid,
          descriptor, armatures, animations,
          armature_names: entry.nodes.flatMap(node => node.armatures.map(item => item.armature).filter(Boolean)),
          selected_animations: entry.nodes.flatMap(node => node.armatures.map(item => item.animation).filter(Boolean))});
      }
    } catch (error) {
      result.failures.push({path: info.path, error: String(error)});
    } finally {
      if (root) root.destroy();
    }
    if (result.entries.length && result.entries.length % 25 === 0) {
      console.info("Additional animation scan saved: " + result.entries.length);
    }
  }
  return result;
}
