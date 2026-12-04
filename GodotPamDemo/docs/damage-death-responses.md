# 按伤害来源选择死亡表现

## 伤害调用

实际伤害仍走 `LawnUnit.take_damage(amount, context)`，第二个参数可省略，旧调用保持普通死亡。

```gdscript
# 持续燃烧、范围爆炸、近战等伤害来源均可复用。
target.take_damage(25.0, DamageContext.create(DamageContext.FIRE, &"firepeashooter"))
target.take_damage(500.0, DamageContext.create(DamageContext.EXPLOSION, &"cherrybomb", &"ash"))
```

`DamageContext` 位于 `scripts/runtime/damage_context.gd`，保存 `damage_type`、`source_id` 和可选 `death_style`，不持有攻击者节点。内置类型为 `normal/fire/explosion/electric/ice/crush/swallow`，也可使用项目自己的 StringName。类型是死亡表现的选择依据，**不自动实现燃烧持续伤害、冰冻、护甲、范围或吞食玩法**。

- `death_style` 非空时先查该样式，再查伤害类型；显式 `normal` 强制走普通死亡。不存在或资源/动作不可用时继续回退到普通死亡。
- 只有生命归零的那次有效伤害被保存。`get_death_context()` 返回快照；非致死命中、调用方后来改写上下文、死后重复命中都不改变已选死亡。`died(unit)` 信号参数保持不变，监听者可以在信号内读取快照。
- `get_death_response()` 返回实际选中的表现配置副本，可用于诊断回退。
- 弹体从 `plant.definition.projectile.damage_type/death_style` 创建上下文，发射时固定 `source_id = plant.kind`；飞行期间攻击者消失仍可正确归因。已有豌豆默认 normal。
- 僵尸啃咬从 `bite_context` 读取同名字段，默认 normal；割草机传 `crush/lawn_mower`。没有已核实碾压映射的角色继续播放普通死亡。

## 角色配置与选择

角色定义中的 `death_responses` 按样式名或伤害类型查表。目录可通过 `death_catalog` 引用独立 schema v1 覆盖文件；它在 `reaction_catalog` 和 `visual_catalog` 后合入，普通反应映射重新生成时不会覆盖专用配置。现有入口为 `data/actor_death_responses.json`，由 `data/actor_library.json` 引用；目录生成器也保留该引用。

```json
{
  "death_responses": {
    "fire": {"mode": "actor", "clips": ["weasel_burn"]},
    "electric": {"mode": "actor", "clips": ["weasel_shock"]}
  }
}
```

这是已接入小冰鼬的真实动作配置。每个角色必须按自己的资源配置，不共用其他角色的身体片段。所有 `clips` 均按顺序单次播放，不继承原数据的无限循环；没有事件也能依据片段结束前进。最后一个片段结束后按 `fade_duration` 淡出，省略时使用角色 `death_fade_duration`（默认 0.3 秒）。

| mode | 行为 | 需要的配置 |
| --- | --- | --- |
| `actor` | 在原身体播放器上播放死亡序列 | `clips: Array[String]` |
| `replace` | 在原实体脚底创建独立效果播放器，加载及整条动作链核验成功后隐藏原身体 | `animation`、`clips`，可选 `display_scale`、`scale_to_unit_height`、`scale_multiplier`、`visual_offset`、`shadow_visible` |
| `disappear` | 生命归零时立即隐藏并释放，不留下尸体 | `mode`；由角色显式决定采用，未全局绑定吞食/碾压 |

`replace.animation` 复用 `ActorAnimationFactory`，接受工程内 PAM `.tres` 或已编译的 `sampled_actor_v1` JSON；骨架、图集、armature 的选择和脚底原点保存在该资源中，运行时不直接读取原始 DragonBones。`scale_to_unit_height: true` 时按单位 `height` 与替身 `bounds` 高度自动换算缩放并保留脚底原点对齐；未开启时沿用 `display_scale`（默认 1）。`visual_offset` 是实体局部坐标的像素偏移 `[x,y]`。原阴影默认隐藏，可用 `shadow_visible: true` 保留。

`advance_commands` 可选，按片段名指定提前推进事件，如 `{"Shock":"ash", "PlayFloor":"die"}` 配合 `clips: ["Shock", "PlayFloor"]`。当前帧命令派发完成后推进；未收到事件则在片段结束时推进。命中显式 `death_responses` 时，金手指通用染色/短时长回退（`POWERUP_DEATH_EFFECTS`）不会截断或覆盖该真实死亡动画。效果命令仅驱动本效果序列，不重发射弹、扣血或产生其它攻击逻辑。

## 生命周期与回退

普通配置 `death_clips_by_idle` → `death_clip` → 当前姿态淡出继续作为回退；特定死亡不会覆盖存活时的受击动作。独立效果仍是原实体的子节点，加入现有 `dying_plants/dying_zombies`，随关卡时钟暂停、倍速、重开及场景退出清理；胜利等待所有死亡表现结束。死亡立即释放植物格子或僵尸索敌资格，只统计一次。

启动配置检查验证模式、片段列表、事件映射和淡出时间，以及伤害类型/样式字段。可选独立效果文件不存在或片段缺失时，实际加载路径回退普通死亡；已经存在但内容损坏的动画仍由原资源加载器报告错误。

## 已核实资源

| 角色／资源 | 当前接入 | 状态 |
| --- | --- | --- |
| 小冰鼬 `pam_iceage_weasel` | fire/explosion/ash → `weasel_burn`，electric → `weasel_shock` | 完整 PAM 与贴图，96/39 帧 |
| 钢琴僵尸 `piano/feastivus_piano` | fire/explosion/ash → `Death_Ash`（`die`） | 75 帧，已有 sampled 数据与源事件 |
| 渡渡鸟 `iceage_dodo/stpatrick_dodo` | electric → `Shock`（`die`） | 115 帧，已有 sampled 数据与源事件 |
| 公牛 `west_bull/west_bull_veteran` | electric → `Shock`（`playDeath`）→ `Death` | 30 + 50 帧，已有 sampled 数据与源事件 |
| 16 套官方独立灰烬替身 `assets/death_effects/actors/ash_*.json` | fire/explosion/ash → `PlayFloor`/`PlaySky`（`die`）；electric → `Shock`（`ash`）→ `PlayFloor`/`PlaySky`（`die`） | 覆盖 305 个僵尸及第一关 `snowpea_test`，由 `node Tools/compile_death_effects.mjs` 编译，来源见 `assets/death_effects/SOURCE.md` |
| 通用冻碎／碾压／吞食 | 保留类型与表现入口，使用普通回退或金手指回退 | 未找到通用冻碎／碾压替身动画 |

## 验证

`Tools/project.ps1 Verify -Suite damage-deaths -Headless`、`Tools/project.ps1 Verify -Suite zombie-actions`（支持 `-Headless`）与 `Tools/project.ps1 Verify -Suite actor-reactions -Headless` 使用真实开发关卡和第一关核对上下文快照、砸击与专属近战、官方化灰/电击替身序列、暂停与清理。
