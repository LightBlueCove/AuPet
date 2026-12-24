<template>
  <div class="poster" :style="themeStyle" @mousemove="trackPointer">
    <!-- 柔和背景：雾面光斑 + 极淡点阵 -->
    <div ref="backdropRef" class="deco">
      <div class="blob blob-a"></div>
      <div class="blob blob-b"></div>
      <div class="blob blob-c"></div>
      <div class="grain"></div>
      <div class="cursor-glow"></div>
    </div>

    <!-- 开场动画 -->
    <transition name="loader">
      <div v-if="showLoader" class="loader">
        <div class="loader-top">PET COMPANION</div>
        <div class="loader-center">
          <span :key="wordIndex" class="loader-word">{{ words[wordIndex] }}</span>
        </div>
        <div class="loader-bottom">{{ counter }}</div>
        <div class="loader-bar">
          <div class="loader-bar-fill" :style="{ transform: `scaleX(${progress})` }"></div>
        </div>
      </div>
    </transition>

    <!-- 顶栏：毛玻璃胶囊 -->
    <AuthTopbar active="login" @logo="focusUsername" />

    <main class="stage">
      <section class="copy">
        <transition name="copy" mode="out-in">
          <div :key="selectedRole || 'pick'" class="copy-inner">
            <p class="kicker">{{ currentCopy.kicker }}</p>

            <h1 class="title">萌宠<span>智伴</span></h1>

            <p class="tagline">{{ currentCopy.tagline }}</p>

            <p class="lead">{{ currentCopy.lead }}</p>

            <ul class="points">
              <li v-for="item in currentCopy.points" :key="item.no" class="point">
                <span class="point-no">{{ item.no }}</span>
                {{ item.label }}
              </li>
            </ul>
          </div>
        </transition>
      </section>

      <div class="card-slot rise" :class="{ 'card-slot--wide': !selectedRole }" style="--d: 0.22s">
        <section class="panel">
          <transition name="swap" mode="out-in">
            <!-- 第一步：选择身份 -->
            <div v-if="!selectedRole" key="pick" class="step">
              <img class="panel-mark" src="/images/brand/logo-mark-512.webp" alt="萌宠智伴" />
              <p class="panel-eyebrow">WELCOME</p>
              <h2 class="panel-title">你是哪一种身份？</h2>
              <p class="panel-sub">选择身份后，进入对应的登录入口</p>

              <div class="role-list">
                <button
                  v-for="item in roles"
                  :key="item.key"
                  type="button"
                  class="role-card"
                  :style="roleCardStyle(item)"
                  @click="chooseRole(item.key)"
                >
                  <span class="role-icon" aria-hidden="true">
                    <svg v-if="item.key === 'student'" viewBox="0 0 24 24">
                      <path d="M3 9l9-4 9 4-9 4-9-4Z" />
                      <path d="M7 11.5V16c0 1.2 2.2 2.5 5 2.5s5-1.3 5-2.5v-4.5" />
                    </svg>
                    <svg v-else-if="item.key === 'teacher'" viewBox="0 0 24 24">
                      <path d="M4 5h7a2 2 0 0 1 2 2v12a2 2 0 0 0-2-2H4V5Z" />
                      <path d="M20 5h-7a2 2 0 0 0-2 2v12a2 2 0 0 1 2-2h7V5Z" />
                    </svg>
                    <svg v-else viewBox="0 0 24 24">
                      <path d="M12 3l7 3v5c0 4.4-3 7.6-7 9-4-1.4-7-4.6-7-9V6l7-3Z" />
                      <path d="M9 12l2 2 4-4" />
                    </svg>
                  </span>
                  <span class="role-body">
                    <span class="role-name">
                      {{ item.label }}
                      <span class="role-en">{{ item.en }}</span>
                    </span>
                  </span>
                  <svg class="role-arrow" viewBox="0 0 24 24" aria-hidden="true">
                    <path d="M5 12h14M13 6l6 6-6 6" />
                  </svg>
                </button>
              </div>

              <p class="legal">
                继续即表示你同意 <a href="#">《使用条款》</a> 与 <a href="#">《隐私政策》</a>
              </p>
            </div>

            <!-- 第二步：对应身份的登录表单 -->
            <div v-else :key="selectedRole" class="step">
              <button class="back-btn" type="button" @click="backToRoles">
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M19 12H5M11 6l-6 6 6 6" />
                </svg>
                更换身份
              </button>

              <img class="panel-mark" src="/images/brand/logo-mark-512.webp" alt="萌宠智伴" />
              <p class="panel-eyebrow">{{ currentRole.eyebrow }}</p>
              <h2 class="panel-title">{{ currentRole.title }}</h2>
              <p class="panel-sub">{{ currentRole.sub }}</p>

              <form class="form" @submit.prevent="handleLogin">
                <div class="field">
                  <label for="username">{{ currentRole.accountLabel }}</label>
                  <input
                    id="username"
                    ref="usernameRef"
                    v-model="form.username"
                    type="text"
                    autocomplete="username"
                    :placeholder="currentRole.accountPlaceholder"
                  />
                </div>

                <div class="field">
                  <label for="password">密码</label>
                  <input
                    id="password"
                    v-model="form.password"
                    type="password"
                    autocomplete="current-password"
                    placeholder="请输入密码"
                  />
                </div>

                <label v-if="selectedRole === 'student'" class="consent">
                  <input v-model="parentConsent" type="checkbox" />
                  <span>我已阅读并同意《心理健康小调查说明》，相关作业已征得家长知情同意</span>
                </label>

                <button class="btn-solid" type="submit" :disabled="loading">
                  {{ loading ? '正在进入...' : currentRole.submitText }}
                </button>

                <button
                  v-if="selectedRole === 'student'"
                  class="btn-ghost"
                  type="button"
                  @click="goToRegister"
                >
                  还没有账号，去注册
                </button>
                <p v-else class="hint">{{ currentRole.hint }}</p>
              </form>

              <p class="legal">
                继续即表示你同意 <a href="#">《使用条款》</a> 与 <a href="#">《隐私政策》</a>
              </p>
            </div>
          </transition>
        </section>
      </div>
    </main>
  </div>
</template>

<script lang="ts">
/* 开场 loader 只在本次会话第一次进入登录页时播放，
   从注册页切回来时直接进入，避免遮住页面切换过渡。 */
let introPlayed = false
</script>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import type { CSSProperties } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { authApi } from '../../api/auth'
import { useAppStore } from '../../stores/app'
import AuthTopbar from '../../components/AuthTopbar.vue'

type RoleKey = 'student' | 'teacher' | 'admin'

interface CopyBlock {
  kicker: string
  tagline: string
  lead: string
  points: { no: string; label: string }[]
}

interface RoleConfig {
  key: RoleKey
  label: string
  en: string
  accent: string
  soft: string
  eyebrow: string
  title: string
  sub: string
  accountLabel: string
  accountPlaceholder: string
  submitText: string
  hint: string
  copy: CopyBlock
}

const router = useRouter()
const store = useAppStore()

/* ---------- 身份配置：每种身份的文案、配色、表单提示各不相同 ---------- */
const roles: RoleConfig[] = [
  {
    key: 'student',
    label: '学生',
    en: 'STUDENT',
    accent: '#b86f5c',
    soft: 'rgba(184, 111, 92, 0.14)',
    eyebrow: 'STUDENT LOGIN',
    title: '同学，欢迎回来！',
    sub: '登录之后，它已经在这里等你了',
    accountLabel: '学号',
    accountPlaceholder: '请输入学号',
    submitText: '登录，去见我的小伙伴',
    hint: '',
    copy: {
      kicker: 'STUDENT / 学生入口',
      tagline: '它不只是宠物，还是你的学习搭子。',
      lead: '每天十分钟，答几道小题、读一小段课文，就能把它喂饱、陪它长大。遇到不会的别急，它会和你一起想办法。',
      points: [
        { no: '01', label: '只属于你的宠物' },
        { no: '02', label: '每天一点点小任务' },
        { no: '03', label: '想聊天就找它' },
      ],
    },
  },
  {
    key: 'teacher',
    label: '教师',
    en: 'TEACHER',
    accent: '#3f708f',
    soft: 'rgba(63, 112, 143, 0.14)',
    eyebrow: 'TEACHER LOGIN',
    title: '老师，您好！',
    sub: '登录教师工作台，查看班级与学生的学习情况',
    accountLabel: '工号',
    accountPlaceholder: '请输入教师工号',
    submitText: '登录，进入教师工作台',
    hint: '教师账号由学校统一开通，忘记密码请联系管理员。',
    copy: {
      kicker: 'TEACHER / 教师入口',
      tagline: '看见每个孩子的成长，也看见自己的教学。',
      lead: '登录教师工作台，管理班级与学习计划，查看学生研习数据、AI 对话记录与需要关注的孩子。',
      points: [
        { no: '01', label: '班级与学习计划' },
        { no: '02', label: '学习数据看板' },
        { no: '03', label: 'AI 对话与干预' },
      ],
    },
  },
  {
    key: 'admin',
    label: '管理员',
    en: 'ADMIN',
    accent: '#a67c2e',
    soft: 'rgba(191, 151, 70, 0.18)',
    eyebrow: 'ADMIN LOGIN',
    title: '管理员登录',
    sub: '仅限系统管理员进入，请使用管理员账号',
    accountLabel: '管理员账号',
    accountPlaceholder: '请输入管理员账号',
    submitText: '登录，进入管理后台',
    hint: '仅限授权管理员使用，请妥善保管账号与密码。',
    copy: {
      kicker: 'ADMIN / 管理员入口',
      tagline: '让系统稳定运转，让内容更安心。',
      lead: '登录管理后台，维护学生与教师账号、管理论坛与 AI 课程库，审核 AI 内容并查看使用总览。',
      points: [
        { no: '01', label: '账号与权限管理' },
        { no: '02', label: '论坛与课程内容' },
        { no: '03', label: 'AI 使用与内容审核' },
      ],
    },
  },
]

const roleMap: Record<RoleKey, RoleConfig> = {
  student: roles[0],
  teacher: roles[1],
  admin: roles[2],
}

const pickCopy: CopyBlock = {
  kicker: 'PET COMPANION / 2026',
  tagline: '先选一个身份，再进入属于你的入口。',
  lead: '学生、教师、管理员三个入口，对应不同的界面与功能。选好身份后，再输入你的账号和密码。',
  points: [
    { no: '01', label: '学生：领养宠物，边玩边学' },
    { no: '02', label: '教师：管理班级，关注成长' },
    { no: '03', label: '管理员：维护系统，审核内容' },
  ],
}

/* ---------- 当前步骤 ---------- */
const selectedRole = ref<RoleKey | null>(null)

const currentRole = computed(() => roleMap[selectedRole.value ?? 'student'])
const currentCopy = computed(() => (selectedRole.value ? currentRole.value.copy : pickCopy))

const themeStyle = computed<CSSProperties>(() => {
  if (!selectedRole.value) return {}
  const role = currentRole.value
  return { '--accent': role.accent, '--accent-soft': role.soft } as CSSProperties
})

function roleCardStyle(role: RoleConfig): CSSProperties {
  return { '--role-accent': role.accent, '--role-soft': role.soft } as CSSProperties
}

/* ---------- 表单 ---------- */
const form = reactive({ username: '', password: '' })
const parentConsent = ref(false)
const loading = ref(false)

const usernameRef = ref<HTMLInputElement | null>(null)
const backdropRef = ref<HTMLElement | null>(null)

function chooseRole(key: RoleKey) {
  selectedRole.value = key
  form.username = ''
  form.password = ''
  loading.value = false
  nextTick(() => usernameRef.value?.focus())
}

function backToRoles() {
  selectedRole.value = null
  form.username = ''
  form.password = ''
  parentConsent.value = false
  loading.value = false
}

const prefersReduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches
const showLoader = ref(!prefersReduced && !introPlayed)
const progress = ref(0)
const counter = computed(() => String(Math.round(progress.value * 100)).padStart(3, '0'))

const words = ['养成', '闯关', '成长']
const wordIndex = ref(0)

let wordTimer: number | undefined
let loadTimer: number | undefined
let loadDone: number | undefined
let pointerFrame = 0

function focusUsername() {
  usernameRef.value?.focus()
}

function startLoader() {
  const duration = 1400
  const start = performance.now()

  const tick = (now: number) => {
    const ratio = Math.min(1, (now - start) / duration)
    progress.value = ratio
    if (ratio < 1) {
      loadTimer = requestAnimationFrame(tick)
    } else {
      loadDone = window.setTimeout(() => (showLoader.value = false), 320)
    }
  }
  loadTimer = requestAnimationFrame(tick)
}

function trackPointer(event: MouseEvent) {
  if (prefersReduced || !backdropRef.value) return
  const x = event.clientX
  const y = event.clientY
  if (pointerFrame) return
  pointerFrame = requestAnimationFrame(() => {
    backdropRef.value?.style.setProperty('--mx', `${x}px`)
    backdropRef.value?.style.setProperty('--my', `${y}px`)
    pointerFrame = 0
  })
}

const roleLabels: Record<string, string> = {
  student: '学生',
  teacher: '教师',
  headteacher: '教师',
  admin: '管理员',
}

async function handleLogin() {
  const role = selectedRole.value
  if (!role) return
  const config = currentRole.value
  if (!form.username || !form.password) {
    ElMessage.warning(`请输入${config.accountLabel}和密码`)
    return
  }
  if (role === 'student' && !parentConsent.value) {
    ElMessage.warning('请先勾选同意《心理健康小调查说明》')
    return
  }
  loading.value = true
  try {
    const res: any = await authApi.login(form)
    const actualRole: string = res.user?.role || 'student'
    const allowed = role === 'teacher' ? ['teacher', 'headteacher'] : [role]
    if (!allowed.includes(actualRole)) {
      ElMessage.warning(
        `该账号是${roleLabels[actualRole] || actualRole}身份，请返回选择对应身份登录`,
      )
      return
    }
    store.setToken(res.token)
    store.setUser(res.user)
    store.persist()
    ElMessage.success('登录成功')
    const target = actualRole === 'headteacher' ? 'teacher' : actualRole
    router.push(`/${target}`)
  } catch {
    // 错误提示由请求拦截器统一处理
  } finally {
    loading.value = false
  }
}

function goToRegister() {
  router.push('/register')
}

onMounted(() => {
  if (showLoader.value) {
    introPlayed = true
    startLoader()
  }
  wordTimer = window.setInterval(() => {
    if (wordIndex.value < words.length - 1) wordIndex.value += 1
  }, 480)
})

onBeforeUnmount(() => {
  window.clearInterval(wordTimer)
  window.clearTimeout(loadDone)
  if (loadTimer) cancelAnimationFrame(loadTimer)
  if (pointerFrame) cancelAnimationFrame(pointerFrame)
})
</script>

<style scoped>
/* ========== 主题变量 ========== */
.poster {
  --font-body: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', 'PingFang SC',
    'Microsoft YaHei', sans-serif;
  color-scheme: light;
  --bg: #f1eadf;
  --text: #1c2a22;
  --text-soft: rgba(28, 42, 34, 0.66);
  --rule: rgba(28, 42, 34, 0.12);
  --accent: #b86f5c;
  --accent-soft: rgba(184, 111, 92, 0.14);
  --blue: #3f708f;
  --gold: #bf9746;
  --glass: rgba(255, 252, 246, 0.6);
  --glass-line: rgba(255, 255, 255, 0.85);
  --glass-highlight: rgba(255, 255, 255, 0.95);
  --glass-shadow: rgba(60, 45, 32, 0.34);
  --card: rgba(255, 252, 246, 0.64);
  --card-line: rgba(255, 255, 255, 0.88);
  --card-text: #1c2a22;
  --card-muted: rgba(28, 42, 34, 0.6);
  --input-bg: rgba(255, 253, 249, 0.64);
  --input-line: rgba(28, 42, 34, 0.14);
  --placeholder: rgba(28, 42, 34, 0.36);
  --btn-bg: #1c2a22;
  --btn-text: #f7f1e7;
  --blob-a: rgba(246, 158, 118, 0.68);
  --blob-b: rgba(112, 170, 226, 0.56);
  --blob-c: rgba(246, 196, 84, 0.52);
  --dots: rgba(28, 42, 34, 0.055);
  --glow-cursor: rgba(184, 111, 92, 0.1);

  position: relative;
  display: flex;
  flex-direction: column;
  min-height: 100vh;
  background: var(--bg);
  color: var(--text);
  font-family: var(--font-body);
  overflow-x: hidden;
  isolation: isolate;
  transition: background 0.4s ease;
}

/* ---------- 背景层 ---------- */
.deco {
  position: absolute;
  inset: 0;
  z-index: 0;
  overflow: hidden;
  pointer-events: none;
}

.blob {
  position: absolute;
  border-radius: 50%;
  filter: blur(90px);
  will-change: transform;
}
.blob-a {
  width: 46vw;
  height: 46vw;
  top: -16vw;
  left: -10vw;
  background: var(--blob-a);
  animation: drift-a 30s ease-in-out infinite alternate;
}
.blob-b {
  width: 40vw;
  height: 40vw;
  right: -8vw;
  top: 6vh;
  background: var(--blob-b);
  animation: drift-b 36s ease-in-out infinite alternate;
}
.blob-c {
  width: 34vw;
  height: 34vw;
  left: 24vw;
  bottom: -14vw;
  background: var(--blob-c);
  animation: drift-a 42s ease-in-out infinite alternate-reverse;
}

.grain {
  position: absolute;
  inset: 0;
  background-image: radial-gradient(var(--dots) 1px, transparent 1px);
  background-size: 22px 22px;
  -webkit-mask-image: radial-gradient(ellipse 80% 70% at 50% 40%, #000 10%, transparent 78%);
  mask-image: radial-gradient(ellipse 80% 70% at 50% 40%, #000 10%, transparent 78%);
}

.cursor-glow {
  position: absolute;
  inset: 0;
  background: radial-gradient(
    520px circle at var(--mx, 50%) var(--my, 40%),
    var(--glow-cursor),
    transparent 68%
  );
}

/* ---------- 开场动画 ---------- */
.loader {
  position: fixed;
  inset: 0;
  z-index: 9999;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  padding: 30px 36px 36px;
  background: var(--bg);
  color: var(--text);
}
.loader-top {
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.34em;
  text-transform: uppercase;
  color: var(--text-soft);
}
.loader-center {
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
}
.loader-word {
  font-size: clamp(40px, 8vw, 86px);
  font-weight: 800;
  letter-spacing: 0.06em;
  color: var(--text);
  animation: word-in 0.5s cubic-bezier(0.22, 1, 0.36, 1) both;
}
.loader-bottom {
  align-self: flex-end;
  font-size: clamp(56px, 10vw, 118px);
  font-weight: 800;
  line-height: 0.85;
  color: var(--text);
  opacity: 0.14;
  font-variant-numeric: tabular-nums;
}
.loader-bar {
  position: absolute;
  left: 0;
  right: 0;
  bottom: 0;
  height: 3px;
  background: var(--rule);
}
.loader-bar-fill {
  height: 100%;
  background: var(--accent);
  opacity: 0.7;
  transform-origin: left center;
}
.loader-leave-active {
  transition: opacity 0.5s ease;
}
.loader-leave-to {
  opacity: 0;
}

/* ---------- 主舞台 ---------- */
.stage {
  position: relative;
  z-index: 10;
  flex: 1;
  display: grid;
  grid-template-columns: 1.06fr 0.94fr;
  align-items: center;
  gap: 64px;
  width: 100%;
  max-width: 1200px;
  margin: 0 auto;
  padding: 56px 40px 64px;
  animation: page-in 0.44s cubic-bezier(0.22, 1, 0.36, 1) both;
}

.copy {
  position: relative;
}

.kicker {
  display: flex;
  align-items: center;
  gap: 10px;
  font-size: 11px;
  font-weight: 600;
  letter-spacing: 0.3em;
  text-transform: uppercase;
  color: var(--text-soft);
  transition: color 0.35s ease;
}
.kicker::before {
  content: '';
  width: 22px;
  height: 2px;
  border-radius: 2px;
  background: linear-gradient(90deg, var(--accent), var(--gold) 55%, var(--blue));
  transition: background 0.35s ease;
}

.title {
  margin: 16px 0 0 -4px;
  font-size: clamp(3rem, 8.6vw, 8.4rem);
  font-weight: 900;
  line-height: 1;
  letter-spacing: 0.02em;
  color: var(--text);
}
.title span {
  color: var(--accent);
  transition: color 0.45s ease;
}

.tagline {
  margin-top: 24px;
  font-size: 17px;
  color: var(--text-soft);
}

.lead {
  max-width: 452px;
  margin-top: 12px;
  font-size: 15.5px;
  line-height: 1.95;
  color: var(--text-soft);
}

.points {
  display: flex;
  flex-direction: column;
  gap: 11px;
  margin: 28px 0 0;
  padding: 0;
  list-style: none;
}
.point {
  display: flex;
  align-items: baseline;
  gap: 12px;
  font-size: 15px;
  color: var(--text-soft);
}
.point-no {
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.12em;
  color: var(--gold);
}

/* ---------- 毛玻璃卡片 ---------- */
.card-slot {
  justify-self: end;
  width: 100%;
  max-width: 408px;
  transition: max-width 0.35s cubic-bezier(0.22, 1, 0.36, 1);
}
.card-slot--wide {
  max-width: 452px;
}

.panel {
  position: relative;
  padding: 32px 30px 26px;
  border-radius: 24px;
  background: var(--card);
  border: 1px solid var(--card-line);
  backdrop-filter: blur(28px) saturate(160%);
  -webkit-backdrop-filter: blur(28px) saturate(160%);
  box-shadow: 0 40px 80px -46px var(--glass-shadow),
    0 12px 32px -24px var(--glass-shadow), inset 0 1px 0 var(--glass-highlight);
}
.panel::before {
  content: '';
  position: absolute;
  top: 0;
  left: 15%;
  right: 15%;
  height: 2px;
  border-radius: 2px;
  background: linear-gradient(
    90deg,
    transparent,
    var(--accent) 22%,
    var(--gold) 52%,
    var(--blue) 78%,
    transparent
  );
  opacity: 0.85;
  transition: background 0.45s ease;
}
.panel-eyebrow {
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.28em;
  text-transform: uppercase;
  color: var(--card-muted);
}
.panel-mark {
  display: block;
  width: 72px;
  height: 72px;
  margin-bottom: 14px;
  border-radius: 16px;
  box-shadow: 0 16px 28px -22px var(--glass-shadow);
}
.panel-title {
  margin: 10px 0 0;
  font-size: 25px;
  font-weight: 700;
  letter-spacing: 0.01em;
  line-height: 1.2;
  color: var(--card-text);
}
.panel-sub {
  margin-top: 8px;
  font-size: 13px;
  color: var(--card-muted);
}

/* ---------- 身份选择卡片 ---------- */
.role-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
  margin-top: 24px;
}
.role-card {
  display: flex;
  align-items: center;
  gap: 14px;
  width: 100%;
  padding: 15px 16px 15px 16px;
  border: 1px solid var(--input-line);
  border-radius: 16px;
  background: var(--input-bg);
  color: var(--card-text);
  font-family: inherit;
  text-align: left;
  cursor: pointer;
  transition: transform 0.28s cubic-bezier(0.22, 1, 0.36, 1), box-shadow 0.28s ease,
    border-color 0.28s ease, background 0.28s ease;
}
.role-card:hover,
.role-card:focus-visible {
  outline: none;
  transform: translateY(-2px);
  border-color: var(--role-accent);
  background: rgba(255, 253, 249, 0.94);
  box-shadow: 0 20px 36px -26px var(--role-accent);
}
.role-card:focus-visible {
  box-shadow: 0 0 0 3px var(--role-soft), 0 20px 36px -26px var(--role-accent);
}
.role-card:active {
  transform: translateY(0);
}
.role-icon {
  flex: 0 0 auto;
  display: grid;
  place-items: center;
  width: 46px;
  height: 46px;
  border-radius: 14px;
  background: var(--role-soft);
  color: var(--role-accent);
  transition: background 0.28s ease, color 0.28s ease;
}
.role-icon svg {
  width: 24px;
  height: 24px;
  fill: none;
  stroke: currentColor;
  stroke-width: 1.7;
  stroke-linecap: round;
  stroke-linejoin: round;
}
.role-card:hover .role-icon,
.role-card:focus-visible .role-icon {
  background: var(--role-accent);
  color: #fffaf2;
}
.role-body {
  flex: 1;
  min-width: 0;
  display: flex;
  align-items: center;
}
.role-name {
  display: flex;
  align-items: baseline;
  gap: 8px;
  font-size: 16px;
  font-weight: 700;
  letter-spacing: 0.02em;
  color: var(--card-text);
}
.role-en {
  font-size: 9.5px;
  font-weight: 600;
  letter-spacing: 0.2em;
  color: var(--card-muted);
}
.role-arrow {
  flex: 0 0 auto;
  width: 18px;
  height: 18px;
  fill: none;
  stroke: var(--card-muted);
  stroke-width: 1.8;
  stroke-linecap: round;
  stroke-linejoin: round;
  transition: transform 0.28s ease, stroke 0.28s ease;
}
.role-card:hover .role-arrow,
.role-card:focus-visible .role-arrow {
  stroke: var(--role-accent);
  transform: translateX(3px);
}

/* ---------- 登录表单 ---------- */
.back-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  margin: 0 0 16px;
  padding: 6px 11px 6px 8px;
  border: 1px solid var(--input-line);
  border-radius: 999px;
  background: transparent;
  color: var(--card-muted);
  font-family: inherit;
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: color 0.2s ease, border-color 0.2s ease, background 0.2s ease;
}
.back-btn:hover,
.back-btn:focus-visible {
  outline: none;
  color: var(--accent);
  border-color: var(--accent);
  background: var(--accent-soft);
}
.back-btn svg {
  width: 14px;
  height: 14px;
  fill: none;
  stroke: currentColor;
  stroke-width: 2;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.form {
  margin-top: 22px;
}
.field + .field {
  margin-top: 14px;
}
.field label {
  display: block;
  margin-bottom: 7px;
  font-size: 11.5px;
  font-weight: 600;
  letter-spacing: 0.16em;
  text-transform: uppercase;
  color: var(--card-muted);
}
.field input {
  width: 100%;
  padding: 12px 14px;
  border: 1px solid var(--input-line);
  border-radius: 12px;
  background: var(--input-bg);
  color: var(--card-text);
  font-family: inherit;
  font-size: 14.5px;
  transition: border-color 0.2s ease, box-shadow 0.2s ease, background 0.2s ease;
}
.field input::placeholder {
  color: var(--placeholder);
}
.field input:focus {
  outline: none;
  border-color: var(--accent);
  background: var(--card);
  box-shadow: 0 0 0 3px var(--accent-soft);
}

.consent {
  display: flex;
  gap: 9px;
  margin-top: 16px;
  font-size: 12.5px;
  line-height: 1.65;
  color: var(--card-muted);
  cursor: pointer;
}
.consent input {
  appearance: none;
  -webkit-appearance: none;
  flex: 0 0 auto;
  width: 16px;
  height: 16px;
  margin-top: 1px;
  border: 1px solid var(--input-line);
  border-radius: 5px;
  background: var(--input-bg);
  cursor: pointer;
  position: relative;
  transition: background 0.2s ease, border-color 0.2s ease;
}
.consent input:checked {
  background: var(--accent);
  border-color: var(--accent);
}
.consent input:checked::after {
  content: '✓';
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
  font-size: 10.5px;
  font-weight: 700;
  color: #fff;
}

.btn-solid,
.btn-ghost {
  width: 100%;
  padding: 13px;
  border-radius: 12px;
  font-family: inherit;
  font-size: 13.5px;
  cursor: pointer;
  transition: transform 0.25s ease, box-shadow 0.25s ease, background 0.25s ease,
    color 0.25s ease, border-color 0.25s ease;
}
.btn-solid {
  margin-top: 20px;
  border: none;
  background: var(--btn-bg);
  color: var(--btn-text);
  font-weight: 600;
  letter-spacing: 0.03em;
  box-shadow: 0 18px 34px -22px var(--glass-shadow);
}
.btn-solid:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow: 0 22px 40px -20px var(--glass-shadow);
}
.btn-solid:active:not(:disabled) {
  transform: translateY(0);
}
.btn-solid:disabled {
  opacity: 0.6;
  cursor: not-allowed;
}
.btn-ghost {
  margin-top: 10px;
  border: 1px solid var(--input-line);
  background: transparent;
  color: var(--card-text);
  font-weight: 500;
}
.btn-ghost:hover {
  border-color: var(--accent);
  color: var(--accent);
}

.hint {
  margin-top: 14px;
  padding: 10px 12px;
  border-radius: 10px;
  background: var(--accent-soft);
  font-size: 12px;
  line-height: 1.65;
  color: var(--card-muted);
  transition: background 0.35s ease;
}

.legal {
  margin-top: 8px;
  text-align: center;
  font-size: 12px;
  line-height: 1.7;
  color: var(--card-muted);
}
.legal a {
  color: var(--accent);
  text-decoration: none;
}

/* ---------- 动效 ---------- */
.rise {
  animation: rise-in 0.9s cubic-bezier(0.22, 1, 0.36, 1) both;
  animation-delay: var(--d, 0s);
}

.copy-enter-active,
.copy-leave-active {
  transition: opacity 0.24s ease, transform 0.24s ease;
}
.copy-enter-from {
  opacity: 0;
  transform: translateY(10px);
}
.copy-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

.swap-enter-active,
.swap-leave-active {
  transition: opacity 0.24s ease, transform 0.24s ease;
}
.swap-enter-from {
  opacity: 0;
  transform: translateY(10px);
}
.swap-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

@keyframes page-in {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}
@keyframes rise-in {
  from {
    opacity: 0;
    transform: translateY(18px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}
@keyframes word-in {
  from {
    opacity: 0;
    transform: translateY(22px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}
@keyframes drift-a {
  from {
    transform: translate3d(0, 0, 0) scale(1);
  }
  to {
    transform: translate3d(4vw, 4vh, 0) scale(1.1);
  }
}
@keyframes drift-b {
  from {
    transform: translate3d(0, 0, 0) scale(1.06);
  }
  to {
    transform: translate3d(-4vw, -3vh, 0) scale(1);
  }
}

/* ---------- 响应式 ---------- */
@media (max-width: 1080px) {
  .stage {
    grid-template-columns: 1fr;
    gap: 44px;
    padding: 40px 28px 52px;
    justify-items: stretch;
  }
  .card-slot {
    justify-self: start;
    max-width: 440px;
  }
  .card-slot--wide {
    max-width: 460px;
  }
}

@media (max-width: 720px) {
  .stage {
    padding: 30px 18px 42px;
    gap: 32px;
  }
  .title {
    margin-left: 0;
  }
  .tagline {
    margin-top: 18px;
    font-size: 15.5px;
  }
  .lead {
    font-size: 14.5px;
  }
  .panel {
    padding: 26px 20px 20px;
    border-radius: 20px;
  }
  .panel-title {
    font-size: 23px;
  }
}

@media (prefers-reduced-motion: reduce) {
  .stage,
  .rise,
  .loader-word,
  .blob {
    animation: none;
  }
  .copy-enter-active,
  .copy-leave-active,
  .swap-enter-active,
  .swap-leave-active {
    transition: none;
  }
}
</style>
