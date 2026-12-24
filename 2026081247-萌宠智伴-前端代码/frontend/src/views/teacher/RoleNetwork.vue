<template>
  <div class="net-page">
    <header class="net-hero">
      <div class="hero-copy">
        <p class="eyebrow">真实数据 · 学习小组与共学记录</p>
        <h2>看见每个学生在小组里的位置</h2>
        <p class="hero-sub">
          球心是班级，枝干是学习小组，球面上每个点是真实学生：点越大积分越高，颜色是角色，连线代表同一小组或共同学过的知识点。拖动旋转、滚轮缩放，点一个节点看依据。
        </p>
      </div>
      <div class="hero-tools">
        <el-select v-model="classId" class="class-select" popper-class="role-class-popper" placeholder="选择班级" :disabled="!classList.length" @change="load">
          <el-option v-for="c in classList" :key="c.id" :label="c.name" :value="c.id" />
        </el-select>
        <el-button class="refresh-btn" :loading="loading" @click="load">
          <el-icon><Refresh /></el-icon>
          <span>刷新</span>
        </el-button>
      </div>
    </header>

    <div class="net-body">
      <aside class="side">
        <section class="panel">
          <p class="panel-title">班级概况</p>
          <div class="stat-grid">
            <div><b>{{ summary.studentCount ?? '—' }}</b><span>学生</span></div>
            <div><b>{{ summary.groupCount ?? '—' }}</b><span>学习小组</span></div>
            <div><b>{{ summary.linkCount ?? '—' }}</b><span>协作关系</span></div>
            <div><b>{{ summary.avgCompletion != null ? summary.avgCompletion + '%' : '—' }}</b><span>完成度</span></div>
          </div>
          <p v-if="summary.ungrouped" class="panel-tip">另有 {{ summary.ungrouped }} 位同学还没有加入学习小组，未画入网络。</p>
        </section>

        <section class="panel">
          <p class="panel-title">角色分布 <span>点一行高亮</span></p>
          <ul class="role-list">
            <li
              v-for="r in roleLegend"
              :key="r.key"
              :class="{ active: focusRole === r.key, muted: focusRole && focusRole !== r.key }"
              @click="toggleRole(r.key)"
            >
              <span class="swatch" :style="{ background: r.color }"></span>
              <span class="role-name">{{ r.label }}</span>
              <span class="role-count">{{ r.count }}</span>
              <i class="role-bar"><em :style="{ width: r.percent + '%', background: r.color }"></em></i>
            </li>
          </ul>
          <p class="panel-tip">领学者 = 组内积分第一；其余按性格档案归类，点开节点看依据。</p>
        </section>

        <section class="panel panel-source">
          <p class="panel-title">数据来源</p>
          <ul class="source-list">
            <li><span>分组</span>study_groups / group_members</li>
            <li><span>共学</span>learning_records 知识点重合</li>
            <li><span>画像</span>students 积分、完成度、性格档案</li>
            <li><span>画法</span>同组按「小组→组员」辐射枝展开</li>
          </ul>
        </section>
      </aside>

      <main class="stage">
        <div
          ref="canvasWrap"
          class="stage-canvas"
          :class="{ dragging, pointer: hoverId != null }"
          v-loading="loading"
        >
          <canvas
            ref="canvasEl"
            class="net-canvas"
            role="img"
            aria-label="班级三维球面协作网络"
            @pointerdown="onPointerDown"
            @pointermove="onPointerMove"
            @pointerup="onPointerUp"
            @pointercancel="onPointerUp"
            @pointerleave="onPointerLeave"
            @wheel.prevent="onWheel"
          ></canvas>

          <!-- 关系图例 -->
          <div class="canvas-legend">
            <span class="leg-item"><i class="rel-line group"></i>同一学习小组 <b>{{ summary.groupLinkCount ?? 0 }}</b></span>
            <span class="leg-item"><i class="rel-line colearn"></i>共同学过知识点 <b>{{ summary.coLearnLinkCount ?? 0 }}</b></span>
            <span v-if="focusRole" class="leg-focus">
              只看「{{ focusRoleLabel }}」
              <button type="button" @click="focusRole = null">清除</button>
            </span>
          </div>

          <div v-if="!loading && !agents.length" class="stage-empty">
            {{ summary.classStudentCount ? '这个班还没有建立学习小组，暂时没有可展示的协作网络。' : '这个班级还没有学生。' }}
          </div>
          <div v-else-if="!loading && agents.length && !links.length" class="stage-hint">该班还没有建学习小组，也没有共学记录，球面上暂时只有同学节点。</div>

          <div class="drag-hint">拖动旋转 · 滚轮缩放 · 点节点看详情</div>

          <div class="canvas-toolbar">
            <button
              type="button"
              class="tool-btn"
              :aria-label="spinning ? '暂停旋转' : '继续旋转'"
              :title="spinning ? '暂停旋转' : '继续旋转'"
              @click="toggleSpin"
            >
              <el-icon><component :is="spinning ? VideoPause : VideoPlay" /></el-icon>
            </button>
            <label class="speed-ctl" title="调节自动旋转速度">
              <span class="speed-label">转速</span>
              <input v-model.number="spinSpeed" class="speed-range" type="range" min="0.3" max="2.6" step="0.1" aria-label="旋转速度" />
              <span class="speed-val">{{ Number(spinSpeed).toFixed(1) }}×</span>
            </label>
            <span class="tool-divider"></span>
            <button type="button" class="tool-btn" aria-label="缩小" title="缩小" @click="zoomBy(1 / 1.18)"><el-icon><ZoomOut /></el-icon></button>
            <span class="zoom-pct">{{ zoomPct }}%</span>
            <button type="button" class="tool-btn" aria-label="放大" title="放大" @click="zoomBy(1.18)"><el-icon><ZoomIn /></el-icon></button>
            <button type="button" class="tool-btn" aria-label="复位视角" title="复位视角" @click="resetView"><el-icon><Aim /></el-icon></button>
          </div>

          <!-- 选中详情 -->
          <transition name="detail-fade">
            <aside v-if="selectedAgent" class="detail-card">
              <button type="button" class="detail-close" aria-label="关闭" @click="closeDetail">
                <el-icon><Close /></el-icon>
              </button>
              <div class="detail-head">
                <span class="detail-avatar" :style="{ background: selectedAgent.color }">{{ selectedAgent.name[0] }}</span>
                <div class="detail-id">
                  <strong>{{ selectedAgent.name }}</strong>
                  <div class="detail-tags">
                    <span class="chip" :style="{ color: selectedAgent.color, background: selectedAgent.soft }">{{ selectedAgent.roleLabel }}</span>
                    <span class="chip level">{{ selectedAgent.level }} 级</span>
                  </div>
                </div>
              </div>

              <p class="detail-reason">{{ selectedAgent.roleReason }}</p>

              <div class="detail-metrics">
                <div><span>积分</span><b>{{ selectedAgent.points }}</b></div>
                <div>
                  <span>组内排名</span>
                  <b>{{ selectedAgent.groupRank ? `${selectedAgent.groupRank} / ${selectedAgent.groupSize}` : '未分组' }}</b>
                </div>
                <div><span>协作连接</span><b>{{ selectedAgent.degree }} 人</b></div>
              </div>

              <div class="detail-row">
                <span class="row-label">任务完成度</span>
                <div class="row-bar"><em :style="{ width: selectedAgent.completion + '%', background: selectedAgent.color }"></em></div>
                <b class="row-num">{{ selectedAgent.completion }}%</b>
              </div>
              <div class="detail-row plain">
                <span class="row-label">所属小组</span>
                <span class="row-value">{{ selectedAgent.groupName }}</span>
              </div>
              <div class="detail-row plain">
                <span class="row-label">状态</span>
                <span class="row-value" :class="{ warn: selectedAgent.status === '关注' }">{{ selectedAgent.status || '未记录' }}</span>
              </div>
              <div v-if="selectedAgent.learnCount" class="detail-row plain">
                <span class="row-label">AI 研习记录</span>
                <span class="row-value">{{ selectedAgent.learnCount }} 条</span>
              </div>

              <div v-if="selectedAgent.personality" class="detail-quote">
                <span class="row-label">性格档案</span>
                <p>「{{ selectedAgent.personality }}」</p>
              </div>

              <div v-if="selectedNeighbors.length" class="detail-peers">
                <span class="row-label">协作连接的同学</span>
                <ul>
                  <li v-for="p in selectedNeighbors.slice(0, 8)" :key="p.id">
                    <i :style="{ background: p.color }"></i>
                    <span class="peer-name">{{ p.name }}</span>
                    <span class="peer-rel">{{ p.relation }}</span>
                  </li>
                </ul>
                <p v-if="selectedNeighbors.length > 8" class="peers-more">还有 {{ selectedNeighbors.length - 8 }} 位同学</p>
              </div>
              <p v-else class="detail-none">还没有和同学产生协作连接。</p>
            </aside>
          </transition>

          <!-- 悬浮提示 -->
          <transition name="tooltip-fade">
            <div v-if="showTip" class="node-tip" :style="tipStyle">
              <template v-if="hoveredAgent">
                <div class="tip-top">
                  <strong>{{ hoveredAgent.name }}</strong>
                  <span class="chip" :style="chipStyle(hoveredAgent.role)">{{ hoveredAgent.roleLabel }}</span>
                </div>
                <p class="tip-line">
                  {{ hoveredAgent.groupName }}<template v-if="hoveredAgent.groupRank"> · 组内第 {{ hoveredAgent.groupRank }}</template> · 积分 {{ hoveredAgent.points }}
                </p>
                <p class="tip-line">
                  完成度 {{ hoveredAgent.completion }}%<template v-if="hoveredAgent.status === '关注'"> · 状态需要关注</template>
                </p>
              </template>
              <template v-else-if="hoveredHub">
                <div class="tip-top">
                  <strong>{{ hoveredHub.name }}</strong>
                  <span class="chip hub-chip">学习小组</span>
                </div>
                <p class="tip-line">{{ hoveredHub.count }} 人 · 平均积分 {{ hoveredHub.avgPoints }}</p>
                <p class="tip-line">平均完成度 {{ hoveredHub.avgCompletion }}%</p>
              </template>
            </div>
          </transition>
        </div>
      </main>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, reactive, computed, onMounted, onBeforeUnmount } from 'vue'
import { Refresh, ZoomIn, ZoomOut, Aim, Close, VideoPlay, VideoPause } from '@element-plus/icons-vue'
import { teacherApi } from '../../api/teacher'

type RoleKey = 'leader' | 'helper' | 'explorer' | 'listener' | 'learner'

interface Agent {
  id: number
  name: string
  groupId: number | null
  groupName: string
  role: RoleKey
  roleLabel: string
  roleReason: string
  level: string
  influence: number
  points: number
  completion: number
  status: string
  personality: string
  groupRank: number
  groupSize: number
  learnCount: number
  degree: number
}

interface NetLink {
  source: number
  target: number
  strength: number
  sameGroup: boolean
  similarity: number
  relations: string[]
}

interface Cluster {
  id: number
  name: string
  memberIds: number[]
  memberCount: number
  avgPoints: number
  avgCompletion: number
}

interface Vec3 { x: number; y: number; z: number }
interface Proj { x: number; y: number; persp: number; depth: number }
interface Leaf3D { id: number; agent: Agent; pos: Vec3; base: number; hubKey: number }
interface Hub3D { key: number; name: string; pos: Vec3; count: number; avgPoints: number; avgCompletion: number }
interface HitItem { kind: 'leaf' | 'hub'; id: number; x: number; y: number; r: number; depth: number }

// 角色配色（为深色球面画布调亮，侧栏色点仍清晰可辨）
const ROLES: Record<RoleKey, { label: string; color: string; light: string; soft: string }> = {
  leader: { label: '领学者', color: '#9184ff', light: '#d6d0ff', soft: 'rgba(145,132,255,.2)' },
  helper: { label: '助人者', color: '#ff9a66', light: '#ffd7c2', soft: 'rgba(255,154,102,.18)' },
  explorer: { label: '探索者', color: '#4db8e3', light: '#bde8f8', soft: 'rgba(77,184,227,.18)' },
  listener: { label: '倾听者', color: '#9ccc7c', light: '#dbefc8', soft: 'rgba(156,204,124,.18)' },
  learner: { label: '学习者', color: '#a9afd8', light: '#e2e5f4', soft: 'rgba(169,175,216,.2)' },
}
const roleMeta = ROLES

const classList = ref<{ id: number; name: string }[]>([])
const classId = ref<number | null>(null)
const className = ref('')
const agents = ref<Agent[]>([])
const links = ref<NetLink[]>([])
const clusters = ref<Cluster[]>([])
const summary = ref<any>({})
const loading = ref(false)

const selectedId = ref<number | null>(null)
const hoverId = ref<number | null>(null)
const hoverHubKey = ref<number | null>(null)
const focusRole = ref<RoleKey | null>(null)
const dragging = ref(false)

const canvasWrap = ref<HTMLElement | null>(null)
const canvasEl = ref<HTMLCanvasElement | null>(null)
const pointer = reactive({ x: 0, y: 0 })
const zoomPct = ref(100)
// 旋转控制：每次进入页面默认开启，教师可暂停与调转速
const spinning = ref(true)
const spinSpeed = ref(1)

const TAU = Math.PI * 2

// ---------- 3D 基础运算 ----------
const mul = (a: Vec3, s: number): Vec3 => ({ x: a.x * s, y: a.y * s, z: a.z * s })
const add = (a: Vec3, b: Vec3): Vec3 => ({ x: a.x + b.x, y: a.y + b.y, z: a.z + b.z })
const cross = (a: Vec3, b: Vec3): Vec3 => ({ x: a.y * b.z - a.z * b.y, y: a.z * b.x - a.x * b.z, z: a.x * b.y - a.y * b.x })
const norm = (a: Vec3): Vec3 => {
  const l = Math.hypot(a.x, a.y, a.z) || 1
  return { x: a.x / l, y: a.y / l, z: a.z / l }
}
function fibDir(i: number, k: number): Vec3 {
  const y = 1 - (2 * (i + 0.5)) / k
  const r = Math.sqrt(Math.max(0, 1 - y * y))
  const phi = i * 2.399963229728653
  return { x: Math.cos(phi) * r, y, z: Math.sin(phi) * r }
}
function basis(d: Vec3) {
  const up: Vec3 = Math.abs(d.y) > 0.92 ? { x: 1, y: 0, z: 0 } : { x: 0, y: 1, z: 0 }
  const u = norm(cross(up, d))
  const v = norm(cross(d, u))
  return { u, v }
}
const CAM = 3.4
function project(p: Vec3, cx: number, cy: number, R: number, yawA: number, pitchA: number): Proj {
  const cosY = Math.cos(yawA), sinY = Math.sin(yawA)
  const x1 = p.x * cosY + p.z * sinY
  const z1 = -p.x * sinY + p.z * cosY
  const cosP = Math.cos(pitchA), sinP = Math.sin(pitchA)
  const y1 = p.y * cosP - z1 * sinP
  const z2 = p.y * sinP + z1 * cosP
  const persp = CAM / (CAM + z2)
  return { x: cx + x1 * R * persp, y: cy + y1 * R * persp, persp, depth: z2 }
}
const frontness = (persp: number) => Math.max(0, Math.min(1, (persp - 0.773) / 0.644))

function hexA(hex: string, a: number) {
  const v = hex.replace('#', '')
  const n = parseInt(v.length === 3 ? v.split('').map(c => c + c).join('') : v, 16)
  const r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255
  return `rgba(${r},${g},${b},${Math.max(0, Math.min(1, a)).toFixed(3)})`
}

// ---------- 相机状态（普通变量，逐帧绘制，不触发响应式重渲染） ----------
let yaw = 0.55
let pitch = -0.2
let zoom = 1
let zoomGoal = 1
let cxShift = 0
let raf = 0
let lastTs = 0
let lastDraw = 0
let dirty = true
let resizeObserver: ResizeObserver | null = null
let bgCanvas: HTMLCanvasElement | null = null
let bgCacheSig = ''
let hitList: HitItem[] = []
let dragState: { sx: number; sy: number; yaw0: number; pitch0: number; moved: number } | null = null

const prefersReduced = typeof window !== 'undefined' && typeof window.matchMedia === 'function'
  && window.matchMedia('(prefers-reduced-motion: reduce)').matches

// ---------- 数据加载 ----------
const load = async () => {
  loading.value = true
  try {
    const data: any = await teacherApi.getRoleNetwork(classId.value || undefined)
    if (!data) return
    if (data.classId) classId.value = data.classId
    className.value = data.className || ''
    agents.value = (data.agents || []).map((a: any) => ({
      id: a.id,
      name: a.name || '同学',
      groupId: a.groupId ?? null,
      groupName: a.groupName || '未分组',
      role: (a.role in ROLES ? a.role : 'learner') as RoleKey,
      roleLabel: a.roleLabel || ROLES.learner.label,
      roleReason: a.roleReason || '',
      level: a.level || 'C',
      influence: Number(a.influence) || 1,
      points: Number(a.points) || 0,
      completion: Number(a.completion) || 0,
      status: a.status || '',
      personality: a.personality || '',
      groupRank: Number(a.groupRank) || 0,
      groupSize: Number(a.groupSize) || 0,
      learnCount: Number(a.learnCount) || 0,
      degree: Number(a.degree) || 0,
    }))
    links.value = data.links || []
    clusters.value = data.clusters || []
    summary.value = data.summary || {}
    selectedId.value = null
    hoverId.value = null
    hoverHubKey.value = null
    focusRole.value = null
    yaw = 0.55
    pitch = -0.2
    zoom = 1
    zoomGoal = 1
    zoomPct.value = 100
    cxShift = 0
    buildScene()
    dirty = true
  } catch {
    // 接口失败保持页面可用
  } finally {
    loading.value = false
  }
}

const loadClasses = async () => {
  try {
    const data: any = await teacherApi.getClasses()
    classList.value = (data || []).map((c: any) => ({ id: c.id, name: c.name }))
  } catch {
    // 保留空列表
  }
}

// ---------- 把真实数据装成三维球面树：球心=班级 → 枝干=学习小组 → 球面叶节点=学生 ----------
const scene = ref<{ leaves: Leaf3D[]; hubs: Hub3D[]; cross: Array<{ a: number; b: number; sim: number }> }>({
  leaves: [], hubs: [], cross: [],
})

function buildScene() {
  const list = agents.value
  const cl = clusters.value.filter(c => c.memberIds.length > 0)
  if (!list.length) {
    scene.value = { leaves: [], hubs: [], cross: [] }
    return
  }
  const byId = new Map<number, Agent>()
  for (const a of list) byId.set(a.id, a)
  const pts = list.map(a => a.points)
  const pMin = Math.min(...pts)
  const pMax = Math.max(...pts)
  const span = Math.max(1, pMax - pMin)

  const K = Math.max(1, cl.length)
  // 每组在球面上占一个球冠：组越多，球冠张角越小
  const capAngle = Math.max(0.36, Math.min(0.72, 0.62 * Math.sqrt(3 / K)))
  const hubs: Hub3D[] = []
  const leaves: Leaf3D[] = []

  cl.forEach((c, ci) => {
    const dir = fibDir(ci, K)
    hubs.push({
      key: c.id, name: c.name, pos: mul(dir, 0.46),
      count: c.memberCount, avgPoints: c.avgPoints, avgCompletion: c.avgCompletion,
    })
    const { u, v } = basis(dir)
    const n = c.memberIds.length
    c.memberIds.forEach((sid, k) => {
      const a = byId.get(sid)
      if (!a) return
      // 球冠内按黄金角螺旋铺开：叶节点落在球面上，枝干从组节点向球面辐射
      const ang = capAngle * Math.sqrt((k + 0.5) / n)
      const beta = k * 2.399963229728653 + ci * 0.9
      const ring = add(mul(u, Math.cos(beta)), mul(v, Math.sin(beta)))
      const d2 = add(mul(dir, Math.cos(ang)), mul(ring, Math.sin(ang)))
      const t = (a.points - pMin) / span
      leaves.push({ id: sid, agent: a, pos: d2, base: 8.2 + t * 5.2, hubKey: c.id })
    })
  })

  // 兜底：任何不归属小组的学生也挂到球面上
  const placed = new Set(leaves.map(l => l.id))
  list.forEach((a, i) => {
    if (placed.has(a.id)) return
    const dir = fibDir(i + K, K + list.length)
    const t = (a.points - pMin) / span
    leaves.push({ id: a.id, agent: a, pos: dir, base: 8.2 + t * 5.2, hubKey: -1 })
  })

  // 真实共学关系：画成球内弦线（不是同组也保留）
  const leafSet = new Set(leaves.map(l => l.id))
  const cross: Array<{ a: number; b: number; sim: number }> = []
  for (const l of links.value) {
    if (l.similarity > 0 && leafSet.has(l.source) && leafSet.has(l.target)) {
      cross.push({ a: l.source, b: l.target, sim: l.similarity })
    }
  }

  scene.value = { leaves, hubs, cross }
}

// ---------- 静态几何：球面经纬线、星点（确定性，无随机变化） ----------
const wire: Vec3[][] = (() => {
  const out: Vec3[][] = []
  for (const lat of [-0.62, -0.31, 0, 0.31, 0.62]) {
    const y = Math.sin(lat), rr = Math.cos(lat)
    const ring: Vec3[] = []
    for (let i = 0; i <= 54; i++) {
      const t = (i / 54) * TAU
      ring.push({ x: Math.cos(t) * rr, y, z: Math.sin(t) * rr })
    }
    out.push(ring)
  }
  for (let m = 0; m < 6; m++) {
    const phi = (m / 6) * Math.PI
    const ring: Vec3[] = []
    for (let i = 0; i <= 36; i++) {
      const t = -Math.PI / 2 + (i / 36) * Math.PI
      ring.push({ x: Math.cos(t) * Math.cos(phi), y: Math.sin(t), z: Math.cos(t) * Math.sin(phi) })
    }
    out.push(ring)
  }
  return out
})()

const stars: Array<{ x: number; y: number; r: number; p: number }> = (() => {
  let s = 20260317
  const rnd = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296 }
  return Array.from({ length: 150 }, () => ({ x: rnd(), y: rnd(), r: 0.5 + rnd() * 1.1, p: rnd() * 6.28 }))
})()

// ---------- 计算属性：角色图例、选中详情 ----------
const agentById = computed(() => {
  const map = new Map<number, Agent>()
  for (const a of agents.value) map.set(a.id, a)
  return map
})

const roleLegend = computed(() => {
  const count = Number(summary.value?.studentCount || agents.value.length || 0)
  const roles: Array<{ key: RoleKey; label: string; count: number }> = summary.value?.roles?.length
    ? summary.value.roles
    : Object.keys(ROLES).map(k => ({
        key: k as RoleKey,
        label: ROLES[k as RoleKey].label,
        count: agents.value.filter(a => a.role === k).length,
      })).filter(r => r.count > 0)
  return roles.map(r => {
    const meta = ROLES[r.key] || ROLES.learner
    return {
      ...r,
      color: meta.color,
      percent: count ? Math.round((r.count / count) * 100) : 0,
    }
  })
})

const focusRoleLabel = computed(() => {
  const key = focusRole.value
  if (!key) return ''
  const row = roleLegend.value.find(r => r.key === key)
  return row?.label || ROLES[key].label
})

const selectedAgent = computed(() => {
  const id = selectedId.value
  if (id == null) return null
  const a = agentById.value.get(id)
  if (!a) return null
  const meta = ROLES[a.role] || ROLES.learner
  return { ...a, color: meta.color, soft: meta.soft }
})

const hoveredAgent = computed(() => {
  const id = hoverId.value
  if (id == null) return null
  return agentById.value.get(id) || null
})

const hoveredHub = computed(() => {
  const key = hoverHubKey.value
  if (key == null) return null
  return scene.value.hubs.find(h => h.key === key) || null
})

const showTip = computed(() => {
  if (hoveredAgent.value) return hoveredAgent.value.id !== selectedId.value
  return !!hoveredHub.value
})

const selectedNeighbors = computed(() => {
  const sid = selectedId.value
  if (sid == null) return []
  const byId = agentById.value
  const out: Array<{ id: number; name: string; color: string; relation: string; strength: number }> = []
  for (const l of links.value) {
    const other = l.source === sid ? l.target : l.target === sid ? l.source : null
    if (other == null) continue
    const a = byId.get(other)
    if (!a) continue
    const parts: string[] = []
    if (l.sameGroup) parts.push('同组')
    if (l.similarity > 0) parts.push(`共学 ${Math.round(l.similarity * 100)}%`)
    out.push({
      id: a.id,
      name: a.name,
      color: (ROLES[a.role] || ROLES.learner).color,
      relation: parts.join(' · ') || '同学',
      strength: l.strength,
    })
  }
  return out.sort((x, y) => y.strength - x.strength)
})

const chipStyle = (role: RoleKey) => {
  const meta = ROLES[role] || ROLES.learner
  return { color: meta.color, background: meta.soft }
}

const tipStyle = computed(() => {
  const width = canvasWrap.value?.clientWidth || 800
  const height = canvasWrap.value?.clientHeight || 500
  const x = Math.min(Math.max(pointer.x + 18, 12), Math.max(12, width - 236))
  const y = Math.max(12, Math.min(pointer.y - 84, height - 116))
  return { left: x + 'px', top: y + 'px' }
})

// ---------- 逐帧绘制 ----------
const FONT_SANS = '"Noto Sans SC","Source Han Sans SC","PingFang SC","Microsoft YaHei",system-ui,sans-serif'
const FONT_SERIF = '"Noto Serif SC","Source Han Serif SC","Songti SC","STSong",serif'
const FONT_LEAF = `500 12.5px ${FONT_SANS}`
const FONT_HUB = `600 12px ${FONT_SANS}`
const FONT_ROOT = `600 14px ${FONT_SERIF}`

function draw(now: number) {
  const canvas = canvasEl.value
  const wrap = canvasWrap.value
  if (!canvas || !wrap) return
  const ctx = canvas.getContext('2d')
  if (!ctx) return
  const w = wrap.clientWidth
  const h = wrap.clientHeight
  if (!w || !h) return

  // 控制画布像素量，避免高分屏上每帧重绘过重
  let dpr = Math.min(window.devicePixelRatio || 1, 2)
  while (dpr > 1 && w * h * dpr * dpr > 2300000) dpr -= 0.25
  const bw = Math.round(w * dpr)
  const bh = Math.round(h * dpr)
  if (canvas.width !== bw || canvas.height !== bh) {
    canvas.width = bw
    canvas.height = bh
  }

  const sc = scene.value
  const focus = focusRole.value
  const activeId = selectedId.value ?? hoverId.value
  const neighbors = new Set<number>()
  if (activeId != null) {
    for (const l of links.value) {
      if (l.source === activeId) neighbors.add(l.target)
      if (l.target === activeId) neighbors.add(l.source)
    }
  }

  // 相机：选中后球体略向左移，给右侧详情卡让位；缩放平滑过渡
  cxShift += ((selectedId.value != null ? -Math.min(128, w * 0.1) : 0) - cxShift) * 0.08
  zoom += (zoomGoal - zoom) * 0.16
  const pct = Math.round(zoom * 100)
  if (pct !== zoomPct.value) zoomPct.value = pct

  const cx = w / 2 + cxShift
  const cy = h * 0.5
  const u = Math.min(w, h) / 640
  const R = Math.min(Math.min(w, h) * 0.395, w * 0.35) * zoom

  // ---- 背景：深空渐变 + 球体氛围光 + 两侧星云；只在尺寸或球心变化时重画 ----
  const bgSig = `${w}|${h}|${dpr}|${Math.round(cx / 4)}|${Math.round(cy)}`
  if (!bgCanvas || bgSig !== bgCacheSig) {
    const bc = bgCanvas || document.createElement('canvas')
    bc.width = bw
    bc.height = bh
    const bctx = bc.getContext('2d')
    if (bctx) {
      bctx.setTransform(dpr, 0, 0, dpr, 0, 0)
      const bg = bctx.createLinearGradient(0, 0, w, h)
      bg.addColorStop(0, '#171334')
      bg.addColorStop(0.55, '#14112d')
      bg.addColorStop(1, '#1b1a44')
      bctx.fillStyle = bg
      bctx.fillRect(0, 0, w, h)

      const amb = bctx.createRadialGradient(cx, cy, 0, cx, cy, Math.min(w, h) * 0.62)
      amb.addColorStop(0, 'rgba(120,104,240,0.34)')
      amb.addColorStop(0.45, 'rgba(96,84,214,0.14)')
      amb.addColorStop(1, 'rgba(20,17,45,0)')
      bctx.fillStyle = amb
      bctx.fillRect(0, 0, w, h)

      const nebA = bctx.createRadialGradient(cx - w * 0.3, cy + h * 0.24, 0, cx - w * 0.3, cy + h * 0.24, w * 0.42)
      nebA.addColorStop(0, 'rgba(58,132,196,0.13)')
      nebA.addColorStop(1, 'rgba(58,132,196,0)')
      bctx.fillStyle = nebA
      bctx.fillRect(0, 0, w, h)

      const nebB = bctx.createRadialGradient(cx + w * 0.32, cy - h * 0.22, 0, cx + w * 0.32, cy - h * 0.22, w * 0.4)
      nebB.addColorStop(0, 'rgba(170,86,196,0.11)')
      nebB.addColorStop(1, 'rgba(170,86,196,0)')
      bctx.fillStyle = nebB
      bctx.fillRect(0, 0, w, h)
    }
    bgCanvas = bc
    bgCacheSig = bgSig
  }

  ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
  if (bgCanvas) ctx.drawImage(bgCanvas, 0, 0, w, h)
  else ctx.clearRect(0, 0, w, h)

  // ---- 星点：缓慢闪烁，逐帧绘制 ----
  for (const s of stars) {
    const a = 0.22 + 0.3 * (0.5 + 0.5 * Math.sin(now * 0.0007 + s.p))
    ctx.fillStyle = `rgba(205,200,255,${a.toFixed(3)})`
    ctx.beginPath()
    ctx.arc(s.x * w, s.y * h, s.r, 0, TAU)
    ctx.fill()
  }

  // ---- 外圈轨道装饰与球面经纬线 ----
  ctx.strokeStyle = 'rgba(170,158,255,0.09)'
  ctx.lineWidth = 1.2
  ctx.beginPath()
  ctx.ellipse(cx, cy, R * 1.34, R * 0.42, -0.3, 0, TAU)
  ctx.stroke()

  ctx.lineWidth = 1
  ctx.strokeStyle = 'rgba(158,148,250,0.12)'
  for (const ring of wire) {
    ctx.beginPath()
    for (let i = 0; i < ring.length; i++) {
      const q = project(ring[i], cx, cy, R, yaw, pitch)
      if (i === 0) ctx.moveTo(q.x, q.y)
      else ctx.lineTo(q.x, q.y)
    }
    ctx.stroke()
  }

  const rootP = project({ x: 0, y: 0, z: 0 }, cx, cy, R, yaw, pitch)
  const hubProj = new Map<number, Proj>()
  for (const hb of sc.hubs) hubProj.set(hb.key, project(hb.pos, cx, cy, R, yaw, pitch))
  const leafProj = new Map<number, Proj>()
  for (const lf of sc.leaves) leafProj.set(lf.id, project(lf.pos, cx, cy, R, yaw, pitch))

  // ---- 内枝：班级 → 学习小组 ----
  for (const hb of sc.hubs) {
    const hp = hubProj.get(hb.key)
    if (!hp) continue
    const fr = frontness(hp.persp)
    const selGroup = selectedId.value != null ? agentById.value.get(selectedId.value)?.groupId : null
    const activeHub = selGroup != null && selGroup === hb.key
    const a = 0.26 + 0.34 * fr + (activeHub ? 0.2 : 0)
    const grad = ctx.createLinearGradient(rootP.x, rootP.y, hp.x, hp.y)
    grad.addColorStop(0, `rgba(236,229,255,${Math.min(1, a * 1.15).toFixed(3)})`)
    grad.addColorStop(0.55, `rgba(168,152,255,${a.toFixed(3)})`)
    grad.addColorStop(1, `rgba(150,134,250,${(a * 0.9).toFixed(3)})`)
    ctx.strokeStyle = grad
    ctx.lineWidth = 1.3 + fr * 0.9 + (activeHub ? 0.8 : 0)
    ctx.shadowColor = 'rgba(150,132,255,0.8)'
    ctx.shadowBlur = activeHub ? 14 : 6
    ctx.beginPath()
    ctx.moveTo(rootP.x, rootP.y)
    ctx.lineTo(hp.x, hp.y)
    ctx.stroke()
  }
  ctx.shadowBlur = 0

  // ---- 真实共学弦线（跨组、组内皆可） ----
  if (sc.cross.length) {
    const leafOf = new Map<number, Leaf3D>()
    for (const lf of sc.leaves) leafOf.set(lf.id, lf)
    ctx.setLineDash([4, 5])
    for (const c of sc.cross) {
      const pa = leafProj.get(c.a)
      const pb = leafProj.get(c.b)
      const la = leafOf.get(c.a)
      const lb = leafOf.get(c.b)
      if (!pa || !pb || !la || !lb) continue
      const mid = project(mul(add(la.pos, lb.pos), 0.46), cx, cy, R, yaw, pitch)
      const a = 0.2 + 0.3 * frontness((pa.persp + pb.persp) / 2) + c.sim * 0.3
      ctx.strokeStyle = `rgba(102,205,232,${a.toFixed(3)})`
      ctx.lineWidth = 1.1 + c.sim * 1.4
      ctx.beginPath()
      ctx.moveTo(pa.x, pa.y)
      ctx.quadraticCurveTo(mid.x, mid.y, pb.x, pb.y)
      ctx.stroke()
    }
    ctx.setLineDash([])
  }

  // ---- 球心：班级本体 ----
  const rr = 10.5 * u * zoom
  const pulse = 0.5 + 0.5 * Math.sin(now * 0.0018)
  const haloR = rr * (4.6 + pulse * 0.6)
  const rg = ctx.createRadialGradient(rootP.x, rootP.y, 0, rootP.x, rootP.y, haloR)
  rg.addColorStop(0, 'rgba(214,204,255,0.32)')
  rg.addColorStop(0.4, 'rgba(140,122,255,0.12)')
  rg.addColorStop(1, 'rgba(140,122,255,0)')
  ctx.fillStyle = rg
  ctx.beginPath()
  ctx.arc(rootP.x, rootP.y, haloR, 0, TAU)
  ctx.fill()

  ctx.strokeStyle = `rgba(206,196,255,${(0.28 + 0.22 * (1 - pulse)).toFixed(3)})`
  ctx.lineWidth = 1.2
  ctx.beginPath()
  ctx.arc(rootP.x, rootP.y, rr + 8 + pulse * 4, 0, TAU)
  ctx.stroke()
  ctx.strokeStyle = 'rgba(206,196,255,0.16)'
  ctx.beginPath()
  ctx.arc(rootP.x, rootP.y, rr + 16 + pulse * 6, 0, TAU)
  ctx.stroke()

  // 球心也做成通透的玻璃球，而不是实心色块
  const cg = ctx.createRadialGradient(rootP.x - rr * 0.32, rootP.y - rr * 0.36, rr * 0.05, rootP.x, rootP.y, rr * 1.02)
  cg.addColorStop(0, 'rgba(255,255,255,0.86)')
  cg.addColorStop(0.3, 'rgba(226,218,255,0.56)')
  cg.addColorStop(0.66, 'rgba(162,146,255,0.32)')
  cg.addColorStop(1, 'rgba(128,112,236,0.12)')
  ctx.fillStyle = cg
  ctx.beginPath()
  ctx.arc(rootP.x, rootP.y, rr, 0, TAU)
  ctx.fill()
  // 右下内侧漫反射
  const rglow = ctx.createRadialGradient(rootP.x + rr * 0.25, rootP.y + rr * 0.3, rr * 0.05, rootP.x + rr * 0.25, rootP.y + rr * 0.3, rr * 0.8)
  rglow.addColorStop(0, 'rgba(206,194,255,0.24)')
  rglow.addColorStop(1, 'rgba(206,194,255,0)')
  ctx.fillStyle = rglow
  ctx.beginPath()
  ctx.arc(rootP.x, rootP.y, rr, 0, TAU)
  ctx.fill()
  // 边缘光：左上亮、右下淡
  const rrim = ctx.createLinearGradient(rootP.x - rr * 0.7, rootP.y - rr * 0.8, rootP.x + rr * 0.7, rootP.y + rr * 0.8)
  rrim.addColorStop(0, 'rgba(255,255,255,0.85)')
  rrim.addColorStop(0.5, 'rgba(255,255,255,0.24)')
  rrim.addColorStop(1, 'rgba(255,255,255,0.06)')
  ctx.lineWidth = 1.2
  ctx.strokeStyle = rrim
  ctx.beginPath()
  ctx.arc(rootP.x, rootP.y, rr, 0, TAU)
  ctx.stroke()
  ctx.fillStyle = 'rgba(255,255,255,0.6)'
  ctx.beginPath()
  ctx.ellipse(rootP.x - rr * 0.3, rootP.y - rr * 0.34, rr * 0.26, rr * 0.17, -0.6, 0, TAU)
  ctx.fill()

  // ---- 外枝：学习小组 → 球面学生（按角色上色，透明度随深度衰减） ----
  for (const lf of sc.leaves) {
    const hp = hubProj.get(lf.hubKey)
    const lp = leafProj.get(lf.id)
    if (!hp || !lp) continue
    const meta = ROLES[lf.agent.role] || ROLES.learner
    const fr = frontness(lp.persp)
    const isActive = activeId === lf.id
    const isNeighbor = neighbors.has(lf.id)
    const roleDim = focus != null && lf.agent.role !== focus
    let a = 0.15 + 0.4 * fr
    if (activeId != null && !isActive && !isNeighbor) a *= 0.16
    else if (isNeighbor) a = Math.max(a, 0.5)
    if (roleDim) a *= 0.14
    if (isActive) a = 0.95

    const mx = (hp.x + lp.x) / 2 - cx
    const my = (hp.y + lp.y) / 2 - cy
    const ml = Math.hypot(mx, my) || 1
    const dist = Math.hypot(lp.x - hp.x, lp.y - hp.y)
    const bend = dist * 0.07
    const qx = (hp.x + lp.x) / 2 + (mx / ml) * bend
    const qy = (hp.y + lp.y) / 2 + (my / ml) * bend

    ctx.beginPath()
    ctx.moveTo(hp.x, hp.y)
    ctx.quadraticCurveTo(qx, qy, lp.x, lp.y)
    if (isActive) {
      ctx.strokeStyle = 'rgba(255,255,255,0.95)'
      ctx.lineWidth = 2.4
      ctx.shadowColor = meta.color
      ctx.shadowBlur = 14
    } else if (isNeighbor) {
      ctx.strokeStyle = hexA(meta.color, Math.min(0.9, a))
      ctx.lineWidth = 1.6
      ctx.shadowBlur = 0
    } else {
      ctx.strokeStyle = hexA(meta.color, a)
      ctx.lineWidth = 0.8 + 0.9 * fr
      ctx.shadowBlur = 0
    }
    ctx.stroke()
  }
  ctx.shadowBlur = 0

  // ---- 节点：按深度从远到近叠放 ----
  type DrawItem = { depth: number; kind: 'hub' | 'leaf'; hp?: Proj; lp?: Proj; hb?: Hub3D; lf?: Leaf3D }
  const items: DrawItem[] = []
  for (const hb of sc.hubs) {
    const hp = hubProj.get(hb.key)
    if (hp) items.push({ depth: hp.depth, kind: 'hub', hp, hb })
  }
  for (const lf of sc.leaves) {
    const lp = leafProj.get(lf.id)
    if (lp) items.push({ depth: lp.depth, kind: 'leaf', lp, lf })
  }
  items.sort((a, b) => b.depth - a.depth)

  const obstacles: Array<{ x: number; y: number; r: number }> = []
  hitList = []
  ctx.textAlign = 'center'
  ctx.textBaseline = 'middle'

  for (const it of items) {
    if (it.kind === 'hub') {
      const hp = it.hp as Proj
      const hb = it.hb as Hub3D
      const fr = frontness(hp.persp)
      const hr = 6.6 * u * hp.persp * zoom
      const selGroup = selectedId.value != null ? agentById.value.get(selectedId.value)?.groupId : null
      const hubAlpha = (0.62 + 0.38 * fr) * (focus != null ? 0.55 : 1) * (selGroup != null && selGroup !== hb.key ? 0.55 : 1)

      const hg = ctx.createRadialGradient(hp.x, hp.y, hr * 0.3, hp.x, hp.y, hr * 3.4)
      hg.addColorStop(0, `rgba(176,160,255,${(0.24 * hubAlpha).toFixed(3)})`)
      hg.addColorStop(0.5, `rgba(150,132,255,${(0.08 * hubAlpha).toFixed(3)})`)
      hg.addColorStop(1, 'rgba(150,132,255,0)')
      ctx.fillStyle = hg
      ctx.beginPath()
      ctx.arc(hp.x, hp.y, hr * 3.4, 0, TAU)
      ctx.fill()

      const hcore = ctx.createRadialGradient(hp.x - hr * 0.3, hp.y - hr * 0.32, hr * 0.08, hp.x, hp.y, hr)
      hcore.addColorStop(0, `rgba(255,255,255,${(0.78 * hubAlpha).toFixed(3)})`)
      hcore.addColorStop(0.4, `rgba(176,158,255,${(0.44 * hubAlpha).toFixed(3)})`)
      hcore.addColorStop(1, `rgba(84,68,190,${(0.18 * hubAlpha).toFixed(3)})`)
      ctx.fillStyle = hcore
      ctx.beginPath()
      ctx.arc(hp.x, hp.y, hr, 0, TAU)
      ctx.fill()
      const hrim = ctx.createLinearGradient(hp.x - hr * 0.7, hp.y - hr * 0.8, hp.x + hr * 0.7, hp.y + hr * 0.8)
      hrim.addColorStop(0, `rgba(255,255,255,${(0.8 * hubAlpha).toFixed(3)})`)
      hrim.addColorStop(0.5, `rgba(255,255,255,${(0.24 * hubAlpha).toFixed(3)})`)
      hrim.addColorStop(1, `rgba(255,255,255,${(0.06 * hubAlpha).toFixed(3)})`)
      ctx.strokeStyle = hrim
      ctx.lineWidth = 1.2
      ctx.beginPath()
      ctx.arc(hp.x, hp.y, hr, 0, TAU)
      ctx.stroke()
      ctx.fillStyle = `rgba(244,240,255,${(0.72 * hubAlpha).toFixed(3)})`
      ctx.beginPath()
      ctx.arc(hp.x, hp.y, hr * 0.22, 0, TAU)
      ctx.fill()

      obstacles.push({ x: hp.x, y: hp.y, r: hr })
      hitList.push({ kind: 'hub', id: hb.key, x: hp.x, y: hp.y, r: hr + 8, depth: hp.depth })
      continue
    }

    const lp = it.lp as Proj
    const lf = it.lf as Leaf3D
    const ag = lf.agent
    const meta = ROLES[ag.role] || ROLES.learner
    const fr = frontness(lp.persp)
    const isActive = activeId === ag.id
    const isNeighbor = neighbors.has(ag.id)
    const roleDim = focus != null && ag.role !== focus
    let alpha = 0.36 + 0.64 * fr
    if (activeId != null && !isActive && !isNeighbor) alpha *= 0.18
    else if (isNeighbor) alpha = Math.max(alpha, 0.85)
    if (roleDim) alpha *= 0.16
    if (selectedId.value === ag.id) alpha = 1

    const r = lf.base * u * lp.persp * zoom
    const px = lp.x
    const py = lp.y

    // 光晕：清淡的一层
    const layerHalo = r * (isActive ? 4.2 : 3.5)
    const hg = ctx.createRadialGradient(px, py, r * 0.3, px, py, layerHalo)
    hg.addColorStop(0, hexA(meta.color, 0.26 * alpha))
    hg.addColorStop(0.5, hexA(meta.color, 0.09 * alpha))
    hg.addColorStop(1, hexA(meta.color, 0))
    ctx.fillStyle = hg
    ctx.beginPath()
    ctx.arc(px, py, layerHalo, 0, TAU)
    ctx.fill()

    // 等级 S 的轨道环
    if (ag.level === 'S' && alpha > 0.2) {
      ctx.save()
      ctx.strokeStyle = hexA('#ffffff', 0.34 * alpha)
      ctx.lineWidth = 1.05
      ctx.setLineDash([2, 5])
      ctx.lineDashOffset = -now * 0.012
      ctx.beginPath()
      ctx.arc(px, py, r + 5.5, 0, TAU)
      ctx.stroke()
      ctx.restore()
    }

    // 玻璃珠：中心通透高光，中段角色色带一点厚度，边缘透明，背景能透过来
    const body = ctx.createRadialGradient(px - r * 0.32, py - r * 0.34, r * 0.04, px, py, r * 1.02)
    body.addColorStop(0, `rgba(255,255,255,${(0.78 * alpha).toFixed(3)})`)
    body.addColorStop(0.26, hexA(meta.light, 0.6 * alpha))
    body.addColorStop(0.64, hexA(meta.color, 0.56 * alpha))
    body.addColorStop(1, hexA(meta.color, 0.24 * alpha))
    ctx.fillStyle = body
    ctx.beginPath()
    ctx.arc(px, py, r, 0, TAU)
    ctx.fill()

    // 右下内侧的彩色漫反射：让球体像中空玻璃，同时保住角色色
    const inner = ctx.createRadialGradient(px + r * 0.22, py + r * 0.3, r * 0.05, px + r * 0.22, py + r * 0.3, r * 0.85)
    inner.addColorStop(0, hexA(meta.light, 0.26 * alpha))
    inner.addColorStop(1, hexA(meta.light, 0))
    ctx.fillStyle = inner
    ctx.beginPath()
    ctx.arc(px, py, r, 0, TAU)
    ctx.fill()

    // 角色色细光环：让颜色在通透的球体上仍然一眼可辨
    ctx.lineWidth = 2
    ctx.strokeStyle = hexA(meta.color, 0.3 * alpha)
    ctx.beginPath()
    ctx.arc(px, py, r, 0, TAU)
    ctx.stroke()

    // 边缘光：左上亮、右下淡，模拟玻璃折射
    const rim = ctx.createLinearGradient(px - r * 0.7, py - r * 0.8, px + r * 0.7, py + r * 0.8)
    rim.addColorStop(0, `rgba(255,255,255,${(0.82 * alpha).toFixed(3)})`)
    rim.addColorStop(0.45, `rgba(255,255,255,${(0.26 * alpha).toFixed(3)})`)
    rim.addColorStop(1, `rgba(255,255,255,${(0.07 * alpha).toFixed(3)})`)
    ctx.lineWidth = 1.15
    ctx.strokeStyle = rim
    ctx.beginPath()
    ctx.arc(px, py, r, 0, TAU)
    ctx.stroke()

    // 顶部小高光
    ctx.fillStyle = `rgba(255,255,255,${(0.66 * alpha).toFixed(3)})`
    ctx.beginPath()
    ctx.ellipse(px - r * 0.3, py - r * 0.34, r * 0.24, r * 0.14, -0.6, 0, TAU)
    ctx.fill()

    if (isActive) {
      const pulseR = r + 7 + 2.2 * Math.sin(now * 0.004)
      ctx.strokeStyle = hexA(meta.color, 0.9)
      ctx.lineWidth = 1.8
      ctx.shadowColor = meta.color
      ctx.shadowBlur = 16
      ctx.beginPath()
      ctx.arc(px, py, pulseR, 0, TAU)
      ctx.stroke()
      ctx.shadowBlur = 0
    }

    obstacles.push({ x: px, y: py, r })
    hitList.push({ kind: 'leaf', id: ag.id, x: px, y: py, r: r + 7, depth: lp.depth })
  }

  hitList.sort((a, b) => a.depth - b.depth)

  // ---- 文字标签：只给正面节点，带描边，碰撞则让位 ----
  const placed: Array<{ x1: number; y1: number; x2: number; y2: number }> = []
  const cardLeft = selectedId.value != null ? w - 16 - 274 - 10 : w
  const placeLabel = (text: string, x: number, y: number, font: string, fill: string, force: boolean, spacing: string) => {
    ctx.font = font
    const canSpace = 'letterSpacing' in ctx
    if (canSpace) (ctx as any).letterSpacing = spacing
    const tw = ctx.measureText(text).width
    const rect = { x1: x - tw / 2 - 3, y1: y - 9, x2: x + tw / 2 + 3, y2: y + 9 }
    if (rect.x1 < 4 || rect.x2 > w - 4 || rect.y1 < 4 || rect.y2 > h - 4) return false
    if (selectedId.value != null && rect.x2 > cardLeft && rect.y1 < h - 24) return false
    if (!force) {
      for (const pr of placed) {
        if (rect.x1 < pr.x2 && rect.x2 > pr.x1 && rect.y1 < pr.y2 && rect.y2 > pr.y1) return false
      }
      for (const ob of obstacles) {
        const nx = Math.max(rect.x1, Math.min(ob.x, rect.x2))
        const ny = Math.max(rect.y1, Math.min(ob.y, rect.y2))
        if (Math.hypot(ob.x - nx, ob.y - ny) < ob.r + 1.5) return false
      }
    }
    placed.push(rect)
    ctx.textAlign = 'center'
    ctx.textBaseline = 'middle'
    ctx.lineJoin = 'round'
    ctx.lineWidth = 3
    ctx.strokeStyle = 'rgba(12,10,32,0.86)'
    ctx.strokeText(text, x, y)
    ctx.fillStyle = fill
    ctx.fillText(text, x, y)
    if (canSpace) (ctx as any).letterSpacing = '0px'
    return true
  }

  // 班级名（球心下方，衬线体更稳重）
  placeLabel(className.value || '班级', rootP.x, rootP.y + rr + 26, FONT_ROOT, 'rgba(246,243,255,0.96)', true, '0.14em')

  // 小组名（组节点上方）
  for (const hb of sc.hubs) {
    const hp = hubProj.get(hb.key)
    if (!hp) continue
    const hr = 6.6 * u * hp.persp * zoom
    const selGroup = selectedId.value != null ? agentById.value.get(selectedId.value)?.groupId : null
    const hubAlpha = (0.62 + 0.38 * frontness(hp.persp)) * (focus != null ? 0.55 : 1) * (selGroup != null && selGroup !== hb.key ? 0.55 : 1)
    placeLabel(hb.name, hp.x, hp.y - hr - 14, FONT_HUB, `rgba(220,213,255,${(0.94 * hubAlpha).toFixed(3)})`, true, '0.08em')
  }

  // 学生姓名：正面优先，碰撞让位
  const labelOrder = sc.leaves.slice().sort((a, b) => (leafProj.get(b.id)?.persp || 0) - (leafProj.get(a.id)?.persp || 0))
  for (const lf of labelOrder) {
    const lp = leafProj.get(lf.id)
    if (!lp) continue
    const ag = lf.agent
    const isActive = activeId === ag.id
    const isNeighbor = neighbors.has(ag.id)
    const roleDim = focus != null && ag.role !== focus
    const frontShow = lp.persp >= 1.0 && !(activeId != null && !isActive && !isNeighbor) && !roleDim
    if (!isActive && !isNeighbor && !frontShow) continue
    const r = lf.base * u * lp.persp * zoom
    const fill = isActive ? '#ffffff' : hexA('#f2eeff', 0.7 + 0.3 * frontness(lp.persp))
    placeLabel(ag.name, lp.x, lp.y + r + 14, FONT_LEAF, fill, isActive, '0.03em')
  }
}

function loop(ts: number) {
  raf = requestAnimationFrame(loop)
  // 约 30fps 足够支撑缓慢旋转与交互，显著降低重绘开销
  if (ts - lastDraw < 30) return
  const dt = lastTs ? Math.min(80, ts - lastTs) : 16
  lastTs = ts
  lastDraw = ts
  const walking = spinning.value && !dragging.value && hoverId.value == null && hoverHubKey.value == null && !prefersReduced
  if (walking) yaw += dt * 0.00012 * Number(spinSpeed.value || 1)
  const width = canvasWrap.value?.clientWidth || 800
  const targetShift = selectedId.value != null ? -Math.min(128, width * 0.1) : 0
  const animating = Math.abs(zoomGoal - zoom) > 0.002 || Math.abs(targetShift - cxShift) > 0.5
  const interacting = dragging.value || hoverId.value != null || hoverHubKey.value != null
  // 暂停且无任何交互/动画时不再重绘，省电
  if (!dirty && !walking && !animating && !interacting) return
  draw(ts)
  dirty = false
}

// ---------- 交互 ----------
const toggleSpin = () => {
  spinning.value = !spinning.value
  dirty = true
}
const closeDetail = () => {
  selectedId.value = null
  dirty = true
}
const zoomBy = (factor: number) => {
  zoomGoal = Math.max(0.68, Math.min(1.9, zoomGoal * factor))
  dirty = true
}
const resetView = () => {
  zoomGoal = 1
  yaw = 0.55
  pitch = -0.2
  dirty = true
}
const onWheel = (e: WheelEvent) => zoomBy(e.deltaY < 0 ? 1.1 : 1 / 1.1)

const toggleRole = (key: RoleKey) => {
  focusRole.value = focusRole.value === key ? null : key
  dirty = true
}

function hitTest(x: number, y: number): HitItem | null {
  for (const h of hitList) {
    if (Math.hypot(x - h.x, y - h.y) <= h.r) return h
  }
  return null
}

const onPointerDown = (e: PointerEvent) => {
  if (e.button !== 0) return
  dragging.value = true
  dragState = { sx: e.clientX, sy: e.clientY, yaw0: yaw, pitch0: pitch, moved: 0 }
  hoverId.value = null
  hoverHubKey.value = null
  dirty = true
  try { canvasEl.value?.setPointerCapture(e.pointerId) } catch { /* 忽略 */ }
}

const onPointerMove = (e: PointerEvent) => {
  const wrap = canvasWrap.value
  if (!wrap) return
  const rect = wrap.getBoundingClientRect()
  const px = e.clientX - rect.left
  const py = e.clientY - rect.top
  pointer.x = px
  pointer.y = py

  if (dragging.value && dragState) {
    const dx = e.clientX - dragState.sx
    const dy = e.clientY - dragState.sy
    dragState.moved = Math.max(dragState.moved, Math.hypot(dx, dy))
    yaw = dragState.yaw0 + dx * 0.0062
    pitch = Math.max(-0.8, Math.min(0.8, dragState.pitch0 + dy * 0.0042))
    dirty = true
    return
  }

  const hit = hitTest(px, py)
  if (hit?.kind === 'leaf') {
    hoverId.value = hit.id
    hoverHubKey.value = null
  } else if (hit?.kind === 'hub') {
    hoverId.value = null
    hoverHubKey.value = hit.id
  } else {
    hoverId.value = null
    hoverHubKey.value = null
  }
  dirty = true
}

const onPointerUp = (e: PointerEvent) => {
  try { canvasEl.value?.releasePointerCapture(e.pointerId) } catch { /* 忽略 */ }
  const wasClick = dragging.value && !!dragState && dragState.moved < 5
  dragging.value = false
  dragState = null
  dirty = true
  if (wasClick) {
    const wrap = canvasWrap.value
    if (wrap) {
      const rect = wrap.getBoundingClientRect()
      const hit = hitTest(e.clientX - rect.left, e.clientY - rect.top)
      if (hit?.kind === 'leaf') selectedId.value = selectedId.value === hit.id ? null : hit.id
    }
  }
}

const onPointerLeave = () => {
  hoverId.value = null
  hoverHubKey.value = null
  dirty = true
}

onMounted(async () => {
  raf = requestAnimationFrame(loop)
  await loadClasses()
  await load()
  if (canvasWrap.value && typeof ResizeObserver !== 'undefined') {
    resizeObserver = new ResizeObserver(() => { dirty = true })
    resizeObserver.observe(canvasWrap.value)
  }
})

onBeforeUnmount(() => {
  cancelAnimationFrame(raf)
  resizeObserver?.disconnect()
  resizeObserver = null
})
</script>

<style scoped>
/* 与教师端主题统一的紫色变量（主色沿用 Layout 的 #8985cf） */
.net-page {
  --tn-purple: #8985cf;
  --tn-purple-deep: #6c66b8;
  --tn-purple-ink: #4c4780;
  --tn-line: #e8e0f0;
  --tn-line-soft: #ece7f6;
  --tn-ink: #3f3a6b;
  --tn-ink-soft: #66628c;
  --tn-ink-mute: #6f6b93;
  --tn-panel: #ffffff;
  --tn-shadow: 0 8px 24px -18px rgba(137, 133, 207, 0.55);
  --tn-shadow-soft: 0 8px 24px -20px rgba(137, 133, 207, 0.6);
  /* Element Plus 控件跟随教师端紫色主题 */
  --el-color-primary: #7f7ac4;
  --el-color-primary-light-3: #a7a3e0;
  --el-color-primary-light-5: #c2bff0;
  --el-color-primary-light-7: #dedbf8;
  --el-color-primary-light-8: #ebe9fb;
  --el-color-primary-light-9: #f5f4fd;
  --el-color-primary-dark-2: #6964b3;
  display: flex;
  flex-direction: column;
  gap: 16px;
  color: var(--tn-ink);
}

/* ---------- 页头 ---------- */
.net-hero {
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
  gap: 24px;
  padding: 20px 24px;
  background:
    radial-gradient(120% 140% at 100% 0%, rgba(137, 133, 207, 0.14), transparent 55%),
    linear-gradient(135deg, #ffffff 0%, #f9f8ff 60%, #f3f1fb 100%);
  border: 1px solid var(--tn-line);
  border-radius: 18px;
  box-shadow: var(--tn-shadow);
}
.eyebrow { margin: 0 0 6px; font-size: 11.5px; font-weight: 700; letter-spacing: .12em; color: #6c63b8; }
.hero-copy h2 {
  margin: 0;
  font-size: 23px;
  font-weight: 700;
  letter-spacing: -0.01em;
  background: linear-gradient(120deg, #5b55b5, #8985cf);
  -webkit-background-clip: text;
  background-clip: text;
  -webkit-text-fill-color: transparent;
}
.hero-sub { margin: 8px 0 0; max-width: 46em; font-size: 13px; line-height: 1.75; color: var(--tn-ink-soft); }
.hero-tools { display: flex; align-items: center; gap: 10px; flex: none; }
.class-select { width: 180px; }
.class-select :deep(.el-select__wrapper) {
  border-radius: 10px;
  box-shadow: 0 0 0 1px var(--tn-line) inset;
  background: var(--tn-panel);
}
.class-select :deep(.el-select__wrapper.is-focused) {
  box-shadow: 0 0 0 1px var(--tn-purple) inset, 0 0 0 3px rgba(137, 133, 207, 0.16);
}
.refresh-btn {
  border-radius: 10px;
  --el-button-text-color: var(--tn-purple-ink);
  --el-button-border-color: #d9d3ee;
  --el-button-bg-color: #fff;
  --el-button-hover-text-color: var(--tn-purple-deep);
  --el-button-hover-border-color: var(--tn-purple);
  --el-button-hover-bg-color: #f5f3ff;
}
.refresh-btn :deep(.el-icon) { color: var(--tn-purple); }

/* ---------- 主体栅格 ---------- */
.net-body { display: grid; grid-template-columns: 244px minmax(0, 1fr); gap: 16px; align-items: start; }
.side { display: flex; flex-direction: column; gap: 8px; }

.panel {
  background: var(--tn-panel);
  border: 1px solid var(--tn-line-soft);
  border-radius: 16px;
  padding: 11px 15px;
  box-shadow: var(--tn-shadow-soft);
}
.panel-title {
  position: relative;
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  margin: 0 0 8px;
  padding-left: 9px;
  font-size: 12.5px;
  font-weight: 700;
  letter-spacing: .04em;
  color: var(--tn-purple-ink);
}
.panel-title::before {
  content: '';
  position: absolute;
  left: 0;
  top: 3px;
  width: 3px;
  height: 11px;
  border-radius: 2px;
  background: linear-gradient(180deg, var(--tn-purple), #c3bdf3);
}
.panel-title span { font-size: 11px; font-weight: 500; letter-spacing: 0; color: var(--tn-ink-mute); }
.panel-tip { margin: 7px 0 0; font-size: 11px; line-height: 1.55; color: var(--tn-ink-mute); }

.source-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 2px; }
.source-list li { font-size: 10.5px; line-height: 1.5; color: var(--tn-ink-mute); word-break: break-all; }
.source-list span { display: inline-block; min-width: 28px; margin-right: 6px; font-weight: 700; color: #5d588f; }

.stat-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 4px; }
.stat-grid div { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
.stat-grid b { font-size: 19px; font-weight: 700; line-height: 1.1; color: var(--tn-ink); font-variant-numeric: tabular-nums; letter-spacing: -0.02em; }
.stat-grid span { font-size: 11px; color: var(--tn-ink-mute); white-space: nowrap; }

.role-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 1px; }
.role-list li {
  display: grid;
  grid-template-columns: 9px 1fr auto;
  align-items: center;
  gap: 8px;
  padding: 3px 8px 4px;
  border-radius: 10px;
  cursor: pointer;
  transition: background .16s ease, opacity .16s ease;
}
.role-list li:hover { background: #f7f5ff; }
.role-list li.active { background: #f0edff; box-shadow: inset 0 0 0 1px rgba(137, 133, 207, 0.35); }
.role-list li.muted { opacity: .45; }
.swatch { width: 9px; height: 9px; border-radius: 50%; box-shadow: 0 0 0 1px rgba(90, 80, 150, 0.22); }
.role-name { font-size: 12.5px; font-weight: 600; color: #3f3a6b; }
.role-count { font-size: 12.5px; color: #6f6b93; font-variant-numeric: tabular-nums; }
.role-bar { grid-column: 1 / -1; display: block; height: 3px; margin-top: 1px; border-radius: 2px; background: rgba(137, 133, 207, 0.12); overflow: hidden; }
.role-bar em { display: block; height: 100%; border-radius: 2px; }

/* ---------- 深空球面画布 ---------- */
.stage { position: relative; }
.stage-canvas {
  --el-mask-color: rgba(16, 13, 40, 0.5);
  --el-color-primary: #b6abff;
  position: relative;
  height: calc(100vh - 340px);
  min-height: 520px;
  max-height: 920px;
  border-radius: 22px;
  border: 1px solid #2a2350;
  overflow: hidden;
  background: #14112d;
  box-shadow: 0 26px 60px -34px rgba(30, 22, 96, 0.8), 0 0 0 1px rgba(137, 133, 207, 0.08);
}
.net-canvas { display: block; width: 100%; height: 100%; cursor: grab; touch-action: none; }
.stage-canvas.dragging .net-canvas { cursor: grabbing; }
.stage-canvas.pointer .net-canvas { cursor: pointer; }

/* 画布内浮层：深色玻璃 */
.canvas-legend {
  position: absolute;
  top: 16px;
  left: 16px;
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 7px 14px;
  border-radius: 999px;
  background: rgba(20, 17, 46, 0.62);
  border: 1px solid rgba(160, 150, 255, 0.24);
  backdrop-filter: blur(12px);
  font-size: 11.5px;
  color: #c9c3f0;
  white-space: nowrap;
  pointer-events: none;
}
.leg-item { display: inline-flex; align-items: center; gap: 6px; }
.leg-item b { color: #f0edff; font-variant-numeric: tabular-nums; }
.rel-line { display: inline-block; width: 24px; height: 0; flex: none; }
.rel-line.group { border-top: 2px solid #9d8fff; border-radius: 2px; }
.rel-line.colearn { border-top: 2px dashed #61c3e0; }
.leg-focus {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding-left: 12px;
  border-left: 1px solid rgba(160, 150, 255, 0.24);
  color: #e4dcff;
  font-weight: 600;
  pointer-events: auto;
}
.leg-focus button {
  border: 0;
  padding: 2px 8px;
  border-radius: 999px;
  background: rgba(160, 150, 255, 0.22);
  color: #ece8ff;
  font-size: 10.5px;
  cursor: pointer;
}

.canvas-toolbar {
  position: absolute;
  right: 16px;
  bottom: 16px;
  display: flex;
  align-items: center;
  gap: 3px;
  padding: 5px 9px;
  border-radius: 999px;
  background: rgba(20, 17, 46, 0.66);
  border: 1px solid rgba(160, 150, 255, 0.24);
  backdrop-filter: blur(12px);
  font-size: 12px;
  color: #cfc9f2;
}
.tool-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 28px;
  height: 28px;
  border: 0;
  border-radius: 50%;
  background: transparent;
  color: #cfc9f2;
  font-size: 15px;
  cursor: pointer;
  transition: background .16s ease, color .16s ease;
}
.tool-btn:hover { background: rgba(160, 150, 255, 0.24); color: #ffffff; }
.tool-divider { width: 1px; height: 16px; margin: 0 4px; background: rgba(160, 150, 255, 0.22); }
.speed-ctl { display: inline-flex; align-items: center; gap: 6px; padding: 0 4px 0 2px; cursor: pointer; }
.speed-label { font-size: 11.5px; color: #b9b3df; }
.speed-val { min-width: 32px; font-size: 11.5px; font-variant-numeric: tabular-nums; color: #e4dcff; }
.speed-range { width: 78px; height: 4px; accent-color: #9d8fff; cursor: pointer; }
.zoom-pct { min-width: 38px; text-align: center; font-variant-numeric: tabular-nums; }

.drag-hint {
  position: absolute;
  left: 16px;
  bottom: 18px;
  padding: 6px 13px;
  border-radius: 999px;
  background: rgba(20, 17, 46, 0.5);
  border: 1px solid rgba(160, 150, 255, 0.16);
  backdrop-filter: blur(10px);
  font-size: 11px;
  color: #a9a3d2;
  letter-spacing: .02em;
  pointer-events: none;
}

.stage-empty, .stage-hint {
  position: absolute;
  left: 50%;
  bottom: 18px;
  transform: translateX(-50%);
  max-width: 76%;
  padding: 8px 16px;
  border-radius: 999px;
  background: rgba(20, 17, 46, 0.72);
  border: 1px solid rgba(160, 150, 255, 0.24);
  font-size: 12px;
  color: #c9c3f0;
  white-space: nowrap;
  pointer-events: none;
}
.stage-empty { top: 50%; bottom: auto; transform: translate(-50%, -50%); font-size: 13px; }

/* 悬浮提示：深色玻璃 */
.node-tip {
  position: absolute;
  z-index: 6;
  width: 214px;
  padding: 10px 13px 11px;
  border-radius: 14px;
  background: rgba(18, 15, 42, 0.92);
  border: 1px solid rgba(160, 150, 255, 0.28);
  box-shadow: 0 20px 44px -24px rgba(0, 0, 0, 0.8);
  backdrop-filter: blur(14px);
  pointer-events: none;
}
.tip-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.tip-top strong { font-size: 13.5px; color: #f3f0ff; }
.tip-line { margin: 6px 0 0; font-size: 11.5px; line-height: 1.55; color: #b9b3df; font-variant-numeric: tabular-nums; }

.chip { display: inline-block; padding: 1px 8px; border-radius: 999px; font-size: 11px; font-weight: 600; white-space: nowrap; }
.chip.level { color: #d8d2f8; background: rgba(160, 150, 255, 0.2); }
.chip.hub-chip { color: #d8d2ff; background: rgba(160, 150, 255, 0.22); }

/* 选中详情：深色玻璃 */
.detail-card {
  position: absolute;
  top: 16px;
  right: 16px;
  width: 274px;
  max-height: calc(100% - 32px);
  overflow-y: auto;
  padding: 16px 16px 14px;
  border-radius: 18px;
  background: rgba(18, 15, 42, 0.9);
  border: 1px solid rgba(160, 150, 255, 0.28);
  box-shadow: 0 26px 60px -30px rgba(0, 0, 0, 0.85);
  backdrop-filter: blur(18px) saturate(140%);
  z-index: 5;
}
.detail-card::-webkit-scrollbar { width: 6px; }
.detail-card::-webkit-scrollbar-thumb { background: rgba(160, 150, 255, 0.28); border-radius: 3px; }
.detail-close {
  position: absolute;
  top: 10px;
  right: 10px;
  width: 24px;
  height: 24px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border: 0;
  border-radius: 50%;
  background: transparent;
  color: #a9a3d2;
  cursor: pointer;
  transition: background .16s ease, color .16s ease;
}
.detail-close:hover { background: rgba(160, 150, 255, 0.2); color: #ffffff; }
.detail-head { display: flex; align-items: center; gap: 11px; padding-right: 22px; }
.detail-avatar {
  width: 40px;
  height: 40px;
  flex: none;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  color: #16122f;
  font-size: 17px;
  font-weight: 700;
  box-shadow: 0 8px 18px -8px rgba(0, 0, 0, 0.7);
}
.detail-id { display: flex; flex-direction: column; gap: 4px; min-width: 0; }
.detail-id strong { font-size: 15px; font-weight: 700; color: #f5f2ff; }
.detail-tags { display: flex; gap: 6px; flex-wrap: wrap; }
.detail-reason {
  margin: 11px 0 0;
  padding: 8px 10px;
  border-radius: 10px;
  background: rgba(160, 150, 255, 0.12);
  font-size: 11.5px;
  line-height: 1.6;
  color: #cdc7ee;
}
.detail-metrics { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; margin: 12px 0 10px; }
.detail-metrics div { display: flex; flex-direction: column; gap: 2px; }
.detail-metrics span { font-size: 11px; color: #a9a3d2; }
.detail-metrics b { font-size: 13.5px; font-weight: 700; color: #f0edff; font-variant-numeric: tabular-nums; }
.detail-row { display: flex; align-items: center; gap: 8px; margin-top: 7px; }
.detail-row.plain { justify-content: space-between; }
.row-label { font-size: 12px; color: #a9a3d2; flex: none; }
.row-value { font-size: 12.5px; font-weight: 600; color: #efebff; }
.row-value.warn { color: #ff9f7d; }
.row-bar { flex: 1; height: 5px; border-radius: 3px; background: rgba(160, 150, 255, 0.18); overflow: hidden; }
.row-bar em { display: block; height: 100%; border-radius: 3px; }
.row-num { font-size: 11.5px; color: #e7e2ff; font-variant-numeric: tabular-nums; }
.detail-quote { margin-top: 12px; }
.detail-quote p { margin: 5px 0 0; font-size: 12px; line-height: 1.65; color: #d3cdf2; }
.detail-peers { margin-top: 12px; padding-top: 11px; border-top: 1px solid rgba(160, 150, 255, 0.16); }
.detail-peers ul { list-style: none; margin: 8px 0 0; padding: 0; display: flex; flex-direction: column; gap: 6px; }
.detail-peers li { display: flex; align-items: center; gap: 7px; font-size: 12px; }
.detail-peers i { width: 7px; height: 7px; border-radius: 50%; flex: none; }
.peer-name { color: #efebff; font-weight: 600; }
.peer-rel { margin-left: auto; font-size: 11px; color: #a9a3d2; }
.peers-more { margin: 7px 0 0; font-size: 11px; color: #a9a3d2; }
.detail-none { margin: 12px 0 0; padding-top: 11px; border-top: 1px solid rgba(160, 150, 255, 0.16); font-size: 11.5px; color: #a9a3d2; }

.detail-fade-enter-active, .detail-fade-leave-active { transition: opacity .18s ease, transform .18s ease; }
.detail-fade-enter-from, .detail-fade-leave-to { opacity: 0; transform: translateX(8px); }
.tooltip-fade-enter-active, .tooltip-fade-leave-active { transition: opacity .14s ease; }
.tooltip-fade-enter-from, .tooltip-fade-leave-to { opacity: 0; }

@media (max-width: 1180px) {
  .net-body { grid-template-columns: 1fr; }
  .side { flex-direction: row; flex-wrap: wrap; }
  .side .panel { flex: 1 1 220px; }
  .stage-canvas { height: 560px; }
}
@media (prefers-reduced-motion: reduce) {
  .role-list li, .tool-btn, .detail-close { transition: none; }
  .detail-fade-enter-active, .detail-fade-leave-active, .tooltip-fade-enter-active, .tooltip-fade-leave-active { transition: none; }
}
</style>

<style>
/* 班级下拉挂载在 body 下，需要全局样式跟随教师端紫色主题 */
.role-class-popper.el-popper {
  border-radius: 12px;
  border-color: #e8e0f0;
  box-shadow: 0 16px 36px -22px rgba(80, 70, 150, 0.5);
}
.role-class-popper .el-select-dropdown__item {
  color: #4c4780;
  border-radius: 8px;
  margin: 2px 6px;
  padding: 0 12px;
}
.role-class-popper .el-select-dropdown__item.is-hovering,
.role-class-popper .el-select-dropdown__item:hover {
  background: #f5f3ff;
}
.role-class-popper .el-select-dropdown__item.is-selected {
  color: #6c66b8;
  font-weight: 600;
  background: #efedff;
}
</style>
