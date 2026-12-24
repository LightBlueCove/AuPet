<template>
  <div class="app-container" :class="{ 'senior-shell': isSenior }">
    <!-- 柔和背景：三颗雾面光球 -->
    <div class="shell-deco" aria-hidden="true">
      <i class="blob blob-a"></i>
      <i class="blob blob-b"></i>
      <i class="blob blob-c"></i>
    </div>

    <div v-if="showTimeWarning" class="time-warning-dialog" @click.self="closeWarning">
      <div class="dialog-content">
        <h3>温馨提醒</h3>
        <p>距离今日使用时长结束还有5分钟，请注意休息！</p>
        <button @click="closeWarning">知道了</button>
      </div>
    </div>

    <div v-if="showTimeUpDialog" class="time-up-dialog">
      <div class="dialog-content">
        <h3>使用时长已到</h3>
        <p>今日学习时间已用完，请休息！</p>
        <button @click="closeTimeUpDialog">确定</button>
      </div>
    </div>

    <aside class="sidebar">
      <div class="sidebar-header">
        <img class="logo-icon" src="/images/brand/logo-mark-128.webp" alt="萌宠智伴" />
        <div class="logo-text">
          <h1>{{ isSenior ? '成长空间' : '学生端' }}</h1>
          <span class="logo-sub">PET COMPANION</span>
        </div>
      </div>

      <nav class="nav-menu">
        <template v-for="(item, i) in navItems" :key="item.path">
          <span v-if="i === 0 || navItems[i - 1].section !== item.section" class="nav-section">{{ item.section }}</span>
          <router-link :to="item.path" class="nav-item" :class="{ active: route.path === item.path }">
            <img class="nav-icon" :src="item.icon" :alt="item.label" />
            <span class="nav-label">{{ item.label }}</span>
          </router-link>
        </template>
      </nav>

      <!-- 设置不归属任何分区，单独沉在侧栏底部 -->
      <div class="sidebar-pinned">
        <router-link :to="pinItem.path" class="nav-item" :class="{ active: route.path === pinItem.path }">
          <img class="nav-icon" :src="pinItem.icon" :alt="pinItem.label" />
          <span class="nav-label">{{ pinItem.label }}</span>
        </router-link>
      </div>
    </aside>

    <div class="main-wrap">
      <header class="top-header-bar">
        <div class="header-left">
          <span class="current-page">{{ currentTitle }}</span>
        </div>
        <div class="timer-bar">
          <span class="timer-label">今日剩余时长：</span>
          <span class="timer-value" :class="{ warning: remainingTime <= 300 }">{{ formatTime(remainingTime) }}</span>
        </div>
        <div class="header-right">
          <div class="top-user">
            <!-- 头像悬停/聚焦弹出退出项，替代原侧栏退出按钮 -->
            <div
              ref="userMenuRef"
              class="avatar-menu"
              @mouseenter="openUserMenu"
              @mouseleave="onUserMenuMouseLeave"
              @focusin="openUserMenu"
              @focusout="onUserMenuFocusOut"
              @keydown.esc.stop.prevent="closeUserMenu(true)"
            >
              <button
                ref="avatarBtnRef"
                type="button"
                class="top-avatar-btn"
                aria-label="账户菜单"
                aria-haspopup="true"
                :aria-expanded="userMenuOpen"
                @click="openUserMenu"
                @keydown.down.prevent="openUserMenu"
              >
                <img class="top-avatar" :src="userStore.studentInfo.avatar" alt="" @error="setImageFallback($event, DEFAULT_STUDENT_AVATAR)" />
              </button>
              <div v-show="userMenuOpen" class="user-menu">
                <div class="user-menu-inner">
                  <button type="button" class="user-menu-item" @click="handleLogout">退出登录</button>
                </div>
              </div>
            </div>
            <span class="top-name">{{ userStore.studentInfo.nickname || userStore.studentInfo.name }}</span>
            <span class="top-class">{{ userStore.studentInfo.class }}</span>
          </div>
          <div class="top-pet">
            <img class="top-pet-img" :src="userStore.petInfo.type" alt="" @error="setImageFallback($event, DEFAULT_PET_IMAGE)" />
            <span class="top-pet-name">我的宠物：{{ userStore.petInfo.name }}</span>
          </div>
        </div>
      </header>

      <!-- 站内学习提醒：启用且处于提醒时段时出现，当天点「今天不再提示」后不再打扰 -->
      <div v-if="showReminder" class="reminder-strip">
        <span class="reminder-dot" aria-hidden="true"></span>
        <p class="reminder-text">现在是你的学习时段，今天 {{ reminder.goal }} 件小目标还在等你。</p>
        <button type="button" class="reminder-action" @click="goStudy">去学习</button>
        <button type="button" class="reminder-close" @click="dismissReminder">今天不再提示</button>
      </div>

      <main class="main-content" :class="{ 'flush-top': route.path === '/student/settings' }">
        <router-view />
      </main>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useAppStore } from '../../stores/app'
import { useUserStore } from '../../stores/user'
import { studentApi } from '../../api/student'
import { DEFAULT_PET_IMAGE, DEFAULT_STUDENT_AVATAR, setImageFallback } from '../../utils/images'

const router = useRouter()
const route = useRoute()
const store = useAppStore()
const userStore = useUserStore()

const isSenior = computed(() => userStore.educationStage === 'senior')
// 导航按「学习 → 成长」两组排列，学段统一同一套名称；路由保持原样
// 成长组顺序固定为：我的宠物 → 知心畅聊 → 成长记录（知心畅聊保留为独立菜单项）
const navItems = computed(() => [
  { path: '/student', label: '学习概览', section: '学习', icon: '/images/Student_Navigation_Bar/首页.svg' },
  { path: '/student/ai-learning', label: 'AI 研习', section: '学习', icon: '/images/Student_Navigation_Bar/聊天.svg' },
  { path: '/student/questions', label: '我的问题', section: '学习', icon: '/images/Student_Navigation_Bar/提问.svg' },
  { path: '/student/tasks', label: '学习计划', section: '学习', icon: '/images/Student_Navigation_Bar/任务.svg' },
  { path: '/student/my-pet', label: '我的宠物', section: '成长', icon: '/images/Student_Navigation_Bar/携带宠物.svg' },
  { path: '/student/ai-companion', label: '知心畅聊', section: '成长', icon: '/images/Student_Navigation_Bar/聊天.svg' },
  { path: '/student/growth-diary', label: '研习档案', section: '成长', icon: '/images/Student_Navigation_Bar/日记.svg' },
])

// 设置既不进「学习」也不进「成长」，单独沉在侧栏底部
const pinItem = { path: '/student/settings', label: '设置', icon: '/images/Student_Navigation_Bar/设置.svg' }

const currentTitle = computed(() => {
  const item = navItems.value.find(n => n.path === route.path) || (route.path === pinItem.path ? pinItem : null)
  return item?.label || '学习概览'
})

const DAILY_TIME_LIMIT = 3 * 60 * 60  // 每日使用时长上限：3 小时
const TIME_STORAGE_KEY = 'studentRemainingTime'

const dailyTimeLimit = ref(DAILY_TIME_LIMIT)
const remainingTime = ref(DAILY_TIME_LIMIT)
const showTimeWarning = ref(false)
const showTimeUpDialog = ref(false)
let timer: number | null = null
let currentDay = ''

const formatTime = (seconds: number) => {
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor((seconds % 3600) / 60)
  const secs = seconds % 60
  return `${hours.toString().padStart(2, '0')}:${minutes.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
}

// 本地日期（YYYY-MM-DD），用于判断是否跨天
const todayKey = () => {
  const d = new Date()
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

// 读取今日剩余时长：跨天（或旧版无日期的数据）一律恢复为完整额度
const loadRemainingTime = () => {
  const raw = localStorage.getItem(TIME_STORAGE_KEY)
  if (!raw) return dailyTimeLimit.value
  try {
    const data = JSON.parse(raw)
    if (data && typeof data === 'object' && typeof data.date === 'string' && typeof data.remaining === 'number') {
      if (data.date !== currentDay) return dailyTimeLimit.value
      return Math.min(dailyTimeLimit.value, Math.max(0, Math.floor(data.remaining)))
    }
  } catch { /* 旧格式为纯数字，无法判断日期，按新的一天处理 */ }
  return dailyTimeLimit.value
}

const saveRemainingTime = () => {
  localStorage.setItem(TIME_STORAGE_KEY, JSON.stringify({ date: currentDay, remaining: remainingTime.value }))
}

const tick = () => {
  const today = todayKey()
  // 跨天：恢复新的每日额度，并清掉上一日的提醒状态
  if (today !== currentDay) {
    currentDay = today
    remainingTime.value = dailyTimeLimit.value
    showTimeWarning.value = false
    showTimeUpDialog.value = false
    saveRemainingTime()
    return
  }
  if (remainingTime.value <= 0) return
  remainingTime.value--
  if (remainingTime.value === 300) {
    showTimeWarning.value = true
  } else if (remainingTime.value === 0) {
    showTimeUpDialog.value = true
  }
  saveRemainingTime()
}

const closeWarning = () => { showTimeWarning.value = false }
const closeTimeUpDialog = () => { showTimeUpDialog.value = false }

// ---------- 站内学习提醒（读取设置页保存的提醒时段） ----------
const REMINDER_DISMISS_KEY = 'studentReminderDismissedDate'
const reminder = ref({ enabled: false, start: '19:00', end: '21:00', goal: 3 })
const showReminder = ref(false)

const clockText = (d: Date) => `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`

const inReminderWindow = () => {
  const now = clockText(new Date())
  return now >= reminder.value.start && now < reminder.value.end
}

const refreshReminder = () => {
  const dismissedToday = localStorage.getItem(REMINDER_DISMISS_KEY) === todayKey()
  showReminder.value = reminder.value.enabled && inReminderWindow() && !dismissedToday
}

const loadReminder = async () => {
  const data: any = await studentApi.getSettings().catch(() => null)
  const p = data?.preferences
  if (!p) return
  reminder.value = {
    enabled: !!p.reminderEnabled,
    start: p.remindStart || '19:00',
    end: p.remindEnd || '21:00',
    goal: Number(p.dailyGoal) || 3,
  }
  refreshReminder()
}

const dismissReminder = () => {
  localStorage.setItem(REMINDER_DISMISS_KEY, todayKey())
  showReminder.value = false
}

const goStudy = () => { router.push('/student') }

onMounted(() => {
  store.load()
  currentDay = todayKey()
  remainingTime.value = loadRemainingTime()
  saveRemainingTime()
  timer = window.setInterval(tick, 1000)
  loadReminder()
  window.addEventListener('student-settings-updated', loadReminder)
})

onUnmounted(() => {
  if (timer) clearInterval(timer)
  window.removeEventListener('student-settings-updated', loadReminder)
})

function handleLogout() {
  store.logout()
  router.push('/login')
}

// ---------- 顶栏头像菜单（退出登录） ----------
const userMenuOpen = ref(false)
const userMenuRef = ref<HTMLElement | null>(null)
const avatarBtnRef = ref<HTMLButtonElement | null>(null)
let refocusingAvatar = false

const openUserMenu = () => {
  // Esc 收起后会把焦点交回头像，这次 focusin 不应再展开菜单
  if (refocusingAvatar) { refocusingAvatar = false; return }
  userMenuOpen.value = true
}

// returnFocus 为 true 时把焦点交回头像按钮（Esc 收起场景）
const closeUserMenu = (returnFocus = false) => {
  userMenuOpen.value = false
  const btn = avatarBtnRef.value
  if (returnFocus && btn && document.activeElement !== btn) {
    refocusingAvatar = true
    btn.focus()
  }
}

// 焦点移出整个菜单（含头像按钮）时才收起；鼠标移开由 mouseleave 收起
const onUserMenuFocusOut = (e: FocusEvent) => {
  const next = e.relatedTarget as Node | null
  if (!next || !userMenuRef.value?.contains(next)) userMenuOpen.value = false
}

// 鼠标移开即收起；但焦点已落到菜单项里时保持展开，避免键鼠混用被意外关闭
const onUserMenuMouseLeave = () => {
  const active = document.activeElement as Node | null
  const focusInMenu = !!active && active !== avatarBtnRef.value && !!userMenuRef.value?.contains(active)
  if (!focusInMenu) userMenuOpen.value = false
}
</script>

<style>
* {
  margin: 0;
  padding: 0;
  box-sizing: border-box;
}
:root {
  --sidebar-width: 236px;
  --header-height: 68px;
  --stu-bg: #f1eadf;
  --stu-ink: #1c2a22;
  --stu-ink-soft: rgba(28, 42, 34, 0.64);
  --stu-ink-mute: rgba(28, 42, 34, 0.44);
  --stu-accent: #b86f5c;
  --stu-accent-deep: #98523f;
  --stu-accent-soft: rgba(184, 111, 92, 0.14);
  --stu-blue: #3f708f;
  --stu-gold: #bf9746;
  --stu-card: rgba(255, 252, 246, 0.66);
  --stu-card-line: rgba(255, 255, 255, 0.88);
  --stu-card-highlight: rgba(255, 255, 255, 0.95);
  --stu-line: rgba(28, 42, 34, 0.1);
  --stu-line-strong: rgba(28, 42, 34, 0.16);
  --stu-shadow: 0 34px 64px -46px rgba(60, 45, 32, 0.36), 0 12px 28px -22px rgba(60, 45, 32, 0.2);
  --stu-shadow-soft: 0 18px 36px -28px rgba(60, 45, 32, 0.32);
}
.app-container {
  position: relative;
  min-height: 100vh;
  background: var(--stu-bg);
  color: var(--stu-ink);
  display: flex;
  overflow-x: hidden;
  isolation: isolate;
}
.shell-deco {
  position: fixed;
  inset: 0;
  z-index: 0;
  pointer-events: none;
  overflow: hidden;
}
.shell-deco .blob {
  position: absolute;
  border-radius: 50%;
  filter: blur(90px);
}
.shell-deco .blob-a {
  width: 42vw; height: 42vw; top: -18vw; left: -12vw;
  background: rgba(246, 158, 118, 0.5);
}
.shell-deco .blob-b {
  width: 36vw; height: 36vw; right: -10vw; top: 4vh;
  background: rgba(112, 170, 226, 0.36);
}
.shell-deco .blob-c {
  width: 30vw; height: 30vw; left: 28vw; bottom: -14vw;
  background: rgba(246, 196, 84, 0.34);
}

/* ---------- 时长提示弹窗 ---------- */
.time-warning-dialog, .time-up-dialog {
  position: fixed; top: 0; left: 0; right: 0; bottom: 0;
  background: rgba(28, 42, 34, 0.38);
  backdrop-filter: blur(4px);
  display: flex; align-items: center; justify-content: center;
  z-index: 2000;
}
.dialog-content {
  background: rgba(255, 252, 246, 0.92);
  border: 1px solid var(--stu-card-line);
  padding: 30px;
  border-radius: 22px;
  text-align: center;
  box-shadow: 0 40px 80px -46px rgba(28, 42, 34, 0.5), inset 0 1px 0 var(--stu-card-highlight);
  min-width: 300px;
  backdrop-filter: blur(24px) saturate(150%);
}
.dialog-content h3 { color: var(--stu-ink); margin-bottom: 12px; font-size: 20px; font-weight: 700; }
.dialog-content p { color: var(--stu-ink-soft); font-size: 14.5px; margin-bottom: 22px; line-height: 1.6; }
.dialog-content button {
  background: var(--stu-ink); color: #f7f1e7; border: none;
  padding: 11px 32px; border-radius: 999px; font-size: 14px; font-weight: 600; cursor: pointer;
  transition: transform 0.2s ease, box-shadow 0.2s ease;
}
.dialog-content button:hover {
  transform: translateY(-1px);
  box-shadow: 0 14px 28px -18px rgba(60, 45, 32, 0.5);
}

/* ---------- 侧边栏 ---------- */
.sidebar {
  position: fixed; left: 0; top: 0; bottom: 0;
  width: var(--sidebar-width);
  background: linear-gradient(180deg, rgba(255, 252, 246, 0.82), rgba(250, 243, 233, 0.72));
  border-right: 1px solid var(--stu-card-line);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
  box-shadow: 1px 0 0 rgba(28, 42, 34, 0.04), 20px 0 50px -40px rgba(60, 45, 32, 0.3);
  display: flex; flex-direction: column;
  z-index: 100;
}
.sidebar-header {
  padding: 22px 18px 18px;
  display: flex; align-items: center; gap: 11px;
  border-bottom: 1px solid var(--stu-line);
}
.logo-icon {
  width: 42px; height: 42px; object-fit: contain;
  border-radius: 11px;
  background: #fffdf9;
  border: 1px solid var(--stu-card-line);
  padding: 0;
  flex: 0 0 auto;
  box-shadow: var(--stu-shadow-soft);
}
.logo-text { display: flex; flex-direction: column; gap: 2px; }
.logo-text h1 { font-size: 17px; color: var(--stu-ink); font-weight: 700; margin: 0; letter-spacing: 0.02em; }
.logo-sub {
  font-size: 8.5px; font-weight: 600; letter-spacing: 0.24em;
  color: var(--stu-ink-mute);
}
.nav-menu { flex: 1; padding: 14px 12px; overflow-y: auto; }
.nav-section {
  display: block;
  padding: 12px 13px 6px;
  font-size: 10.5px; font-weight: 700; letter-spacing: 0.18em;
  color: var(--stu-ink-mute);
}
.nav-section:first-child { padding-top: 2px; }
.nav-item {
  display: flex; align-items: center; gap: 11px;
  padding: 11px 13px;
  color: var(--stu-ink-soft);
  text-decoration: none;
  border-radius: 13px;
  border: 1px solid transparent;
  transition: background 0.2s ease, color 0.2s ease, border-color 0.2s ease, box-shadow 0.2s ease;
  cursor: pointer;
  margin-bottom: 4px;
  font-size: 14px;
}
.nav-item:hover { background: rgba(184, 111, 92, 0.08); color: var(--stu-ink); }
.nav-item.active {
  background: var(--stu-accent-soft);
  border-color: rgba(184, 111, 92, 0.24);
  color: var(--stu-accent-deep);
  font-weight: 600;
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.7);
}
.nav-icon { width: 22px; height: 22px; object-fit: contain; flex-shrink: 0; }
.nav-label { font-size: 14px; letter-spacing: 0.01em; }
.sidebar-pinned { padding: 10px 12px 16px; border-top: 1px solid var(--stu-line); }
.sidebar-pinned .nav-item { margin-bottom: 0; }

/* ---------- 顶栏 ---------- */
.main-wrap {
  position: relative;
  z-index: 1;
  margin-left: var(--sidebar-width);
  width: calc(100% - var(--sidebar-width));
  display: flex;
  flex-direction: column;
  height: 100vh;
  overflow: hidden;
}
.top-header-bar {
  height: var(--header-height);
  background: rgba(255, 252, 246, 0.93);
  border-bottom: 1px solid var(--stu-card-line);
  backdrop-filter: blur(20px) saturate(150%);
  -webkit-backdrop-filter: blur(20px) saturate(150%);
  box-shadow: 0 18px 40px -36px rgba(60, 45, 32, 0.4), inset 0 1px 0 var(--stu-card-highlight);
  display: flex; align-items: center; justify-content: space-between;
  padding: 0 26px;
  position: sticky; top: 0; z-index: 99;
}
.header-left { flex: 1; display: flex; align-items: center; gap: 10px; min-width: 0; }
.current-page {
  display: inline-flex; align-items: center; gap: 9px;
  font-size: 17px; font-weight: 700; color: var(--stu-ink); letter-spacing: 0.01em;
}
.current-page::before {
  content: '';
  width: 4px; height: 16px; border-radius: 3px;
  background: linear-gradient(180deg, var(--stu-accent), var(--stu-gold));
}
.timer-bar {
  position: absolute;
  left: 50%;
  transform: translateX(-50%);
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 7px 18px;
  border-radius: 999px;
  background: rgba(255, 252, 246, 0.72);
  border: 1px solid rgba(184, 111, 92, 0.28);
  box-shadow: 0 10px 24px -20px rgba(60, 45, 32, 0.4), inset 0 1px 0 var(--stu-card-highlight);
}
.timer-label { color: var(--stu-ink-soft); font-size: 12.5px; font-weight: 500; }
.timer-value { color: var(--stu-accent-deep); font-size: 15px; font-weight: 700; font-variant-numeric: tabular-nums; letter-spacing: 0.02em; }
.timer-value.warning { color: #b3402f; animation: blink 1s infinite; }
@keyframes blink {
  0%, 100% { opacity: 1; }
  50% { opacity: 0.5; }
}
.header-right { display: flex; align-items: center; gap: 22px; }
.top-user { display: flex; align-items: center; gap: 8px; }
/* 头像即退出入口：悬停或聚焦展开菜单 */
.avatar-menu { position: relative; display: flex; align-items: center; }
.top-avatar-btn {
  display: inline-flex; align-items: center; justify-content: center;
  padding: 0; margin: 0; line-height: 0;
  background: transparent; border: none; border-radius: 50%;
  cursor: pointer;
}
.top-avatar-btn:focus-visible { outline: none; box-shadow: 0 0 0 2px rgba(255, 253, 249, 1), 0 0 0 4px rgba(184, 111, 92, 0.6); }
.top-avatar {
  width: 34px; height: 34px; border-radius: 50%; object-fit: cover;
  border: 1.5px solid var(--stu-card-line);
  transition: border-color 0.2s ease, box-shadow 0.2s ease;
}
.avatar-menu:hover .top-avatar,
.avatar-menu:focus-within .top-avatar {
  border-color: rgba(184, 111, 92, 0.55);
  box-shadow: 0 8px 18px -12px rgba(60, 45, 32, 0.6);
}
/* padding-top 作为悬停桥接区，鼠标从头像移到菜单不会中途收起 */
.user-menu {
  position: absolute; top: 100%; left: 50%; transform: translateX(-50%);
  padding-top: 10px;
  z-index: 30;
}
.user-menu-inner {
  min-width: 132px; padding: 6px;
  background: rgba(255, 253, 249, 0.985);
  border: 1px solid var(--stu-line-strong);
  border-radius: 14px;
  box-shadow: 0 20px 40px -20px rgba(60, 45, 32, 0.5), 0 3px 10px -4px rgba(60, 45, 32, 0.18), inset 0 1px 0 rgba(255, 255, 255, 0.9);
  backdrop-filter: blur(20px) saturate(150%);
  -webkit-backdrop-filter: blur(20px) saturate(150%);
}
.user-menu-item {
  display: flex; align-items: center; width: 100%;
  padding: 9px 12px;
  background: transparent; border: none; border-radius: 10px;
  color: var(--stu-ink-soft);
  font-family: inherit; font-size: 13px; font-weight: 500;
  text-align: left; white-space: nowrap; cursor: pointer;
  transition: background 0.18s ease, color 0.18s ease;
}
.user-menu-item:hover,
.user-menu-item:focus,
.user-menu-item:focus-visible {
  background: var(--stu-accent-soft);
  color: var(--stu-accent-deep);
  outline: none;
}
.top-name { font-size: 13.5px; color: var(--stu-ink); font-weight: 600; }
.top-class { font-size: 12px; color: var(--stu-ink-mute); }
.top-pet {
  display: flex; align-items: center; gap: 6px;
  padding: 6px 13px 6px 8px;
  background: var(--stu-accent-soft);
  border: 1px solid rgba(184, 111, 92, 0.22);
  border-radius: 999px;
}
.top-pet-img { width: 24px; height: 24px; object-fit: contain; border-radius: 50%; background: rgba(255, 255, 255, 0.7); }
.top-pet-name { font-size: 12.5px; color: var(--stu-accent-deep); font-weight: 600; }

/* ---------- 站内学习提醒条 ---------- */
.reminder-strip {
  display: flex; align-items: center; gap: 12px;
  margin: 12px 18px 0;
  padding: 10px 16px;
  border-radius: 14px;
  background: rgba(255, 252, 246, 0.78);
  border: 1px solid rgba(184, 111, 92, 0.26);
  box-shadow: 0 14px 28px -26px rgba(60, 45, 32, 0.45), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(18px) saturate(150%);
  -webkit-backdrop-filter: blur(18px) saturate(150%);
}
.reminder-dot {
  width: 7px; height: 7px; border-radius: 50%; flex-shrink: 0;
  background: var(--stu-accent);
  box-shadow: 0 0 0 4px rgba(184, 111, 92, 0.16);
}
.reminder-text { flex: 1; min-width: 0; font-size: 12.5px; color: var(--stu-ink-soft); }
.reminder-action {
  flex-shrink: 0; padding: 6px 16px; border: none; border-radius: 999px;
  background: var(--stu-ink); color: #f7f1e7;
  font-size: 12.5px; font-weight: 600; font-family: inherit; cursor: pointer;
  transition: transform 0.2s ease;
}
.reminder-action:hover { transform: translateY(-1px); }
.reminder-close {
  flex-shrink: 0; padding: 6px 10px;
  border: none; background: transparent; border-radius: 999px;
  color: var(--stu-ink-mute); font-size: 12px; font-family: inherit; cursor: pointer;
  transition: color 0.18s ease, background 0.18s ease;
}
.reminder-close:hover { color: var(--stu-accent-deep); background: var(--stu-accent-soft); }

/* ---------- 内容区 ---------- */
.main-content {
  flex: 1;
  min-height: 0;
  padding: 18px;
  background: transparent;
  overflow-y: auto;
  overflow-x: hidden;
}
/* 设置页的快速导航需要吸在顶栏下沿，去掉顶部留白避免内容从缝里透出 */
.main-content.flush-top { padding-top: 0; }
/* 高中阶段与小学阶段统一使用同一套柔和配色 */
.senior-shell .sidebar { background: linear-gradient(180deg, rgba(255, 252, 246, 0.82), rgba(250, 243, 233, 0.72)); }
.senior-shell .main-content { background: transparent; }
.senior-shell .top-header-bar { background: rgba(255, 252, 246, 0.62); }
</style>
