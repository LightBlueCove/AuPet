<script setup lang="ts">
import { ref, reactive, computed, watch, onMounted, onBeforeUnmount } from 'vue'
import { useRouter } from 'vue-router'
import { useUserStore } from '../../stores/user'
import { studentApi } from '../../api/student'
import { DEFAULT_PET_IMAGE, DEFAULT_STUDENT_AVATAR, setImageFallback } from '../../utils/images'

const router = useRouter()
const userStore = useUserStore()

// ---------------- 页面数据（全部来自后端回读） ----------------
const loading = ref(true)
const loadError = ref('')

const profile = reactive({
  name: '', nickname: '', studentNo: '', avatar: DEFAULT_STUDENT_AVATAR,
  email: '', phone: '', className: '', grade: '',
})
const partner = reactive({ petId: 0, petName: '', petImage: DEFAULT_PET_IMAGE, petType: '', birthday: '', callName: '' })
const prefs = reactive({ dailyGoal: 3, reminderEnabled: true, remindStart: '19:00', remindEnd: '21:00' })
const progress = reactive({ todayCount: 0, dailyGoal: 3 })
const meta = reactive({ version: '', termsVersion: '' })
const avatarOptions = ref<string[]>([])
const petOptions = ref<{ id: number; image: string; type: string }[]>([])
const usageLimitText = ref('3 小时')

// 密码表单不进快照，改完即清空
const pwd = reactive({ old: '', next: '', confirm: '' })

// ---------------- 家长授权 ----------------
const consent = ref<any>(null)
const consentError = ref('')
const terms = ref<any>(null)
const showTerms = ref(false)
const revokeConfirm = ref(false)
const revoking = ref(false)
const consentFlash = ref<{ kind: string; text: string } | null>(null)

const consentState = computed(() => consent.value?.state || 'none')
const consentStateText = computed(() => ({ agreed: '家长已同意', revoked: '已撤回', none: '未登记' } as any)[consentState.value])
const consentItems = computed(() => {
  const items = (terms.value?.items || []) as any[]
  const granted = new Set<string>((consent.value?.scopes || []).map((s: any) => String(s)))
  return items.map((it: any) => ({ ...it, granted: granted.has(String(it.code)) }))
})

// ---------------- 分组的「未保存」判断 ----------------
const snap = reactive({ account: '', partner: '', study: '' })
const accountKey = () => JSON.stringify([profile.nickname, profile.avatar, profile.email, profile.phone])
const partnerKey = () => JSON.stringify([partner.petName, partner.callName, partner.birthday, partner.petId])
const studyKey = () => JSON.stringify([prefs.dailyGoal, prefs.reminderEnabled, prefs.remindStart, prefs.remindEnd])
const dirty = computed(() => ({
  account: accountKey() !== snap.account,
  partner: partnerKey() !== snap.partner,
  study: studyKey() !== snap.study,
}))

// ---------------- 页内提示（不用弹窗） ----------------
const saving = reactive({ account: false, password: false, partner: false, study: false })
const flash = reactive<Record<string, { kind: string; text: string } | null>>({
  account: null, password: null, partner: null, study: null,
})
const flashTimers: Record<string, number> = {}

function setFlash(group: string, kind: 'ok' | 'err', text: string) {
  flash[group] = { kind, text }
  if (flashTimers[group]) window.clearTimeout(flashTimers[group])
  if (kind === 'ok') {
    flashTimers[group] = window.setTimeout(() => { flash[group] = null }, 6000)
  }
}

const errorText = (e: any, fallback: string) => e?.response?.data?.message || e?.message || fallback
const timeLabel = () => new Date().toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' })
const doneText = (what: string) => `${what}已保存到服务器 · ${timeLabel()}`

// ---------------- 读取 ----------------
function applySettings(data: any) {
  Object.assign(profile, data.profile || {})
  Object.assign(partner, data.partner || {})
  Object.assign(prefs, data.preferences || {})
  Object.assign(progress, data.progress || {})
  meta.version = data.meta?.version || ''
  meta.termsVersion = data.meta?.termsVersion || ''
  usageLimitText.value = `${Math.round((data.usageLimitMinutes || 180) / 60)} 小时`

  const avatars = [...(data.avatarOptions || [])] as string[]
  if (profile.avatar && !avatars.includes(profile.avatar)) avatars.unshift(profile.avatar)
  avatarOptions.value = avatars
  petOptions.value = data.petOptions || []

  snap.account = accountKey()
  snap.partner = partnerKey()
  snap.study = studyKey()
  userStore.updateStudentInfo({
    name: profile.name, nickname: profile.nickname, avatar: profile.avatar, class: profile.className,
  })
  userStore.updatePetInfo({ name: partner.petName, type: partner.petImage })
}

async function loadSettings() {
  try {
    const data: any = await studentApi.getSettings()
    if (!data?.profile) throw new Error('设置数据为空')
    applySettings(data)
  } catch (e: any) {
    loadError.value = errorText(e, '设置读取失败，请刷新页面重试')
  } finally {
    loading.value = false
  }
}

async function loadConsent() {
  try {
    consent.value = await studentApi.getConsentStatus()
  } catch (e: any) {
    consentError.value = errorText(e, '家长授权状态读取失败')
  }
}

async function loadTerms() {
  if (terms.value) return
  terms.value = await studentApi.getConsentTerms().catch(() => null)
}

async function toggleTerms() {
  showTerms.value = !showTerms.value
  if (showTerms.value) await loadTerms()
}

// ---------------- 保存：账号与安全 ----------------
async function saveAccount() {
  if (saving.account) return
  saving.account = true
  try {
    const res: any = await studentApi.saveProfile({
      nickname: profile.nickname.trim(),
      avatar: profile.avatar,
      email: profile.email.trim(),
      phone: profile.phone.trim(),
    })
    Object.assign(profile, res.profile)
    snap.account = accountKey()
    userStore.updateStudentInfo({ nickname: profile.nickname, avatar: profile.avatar })
    setFlash('account', 'ok', doneText('资料'))
  } catch (e: any) {
    setFlash('account', 'err', errorText(e, '保存失败，请稍后重试'))
  } finally {
    saving.account = false
  }
}

// ---------------- 保存：登录密码 ----------------
async function savePassword() {
  if (saving.password) return
  if (!pwd.old || !pwd.next) { setFlash('password', 'err', '请先填写当前密码和新密码'); return }
  if (pwd.next !== pwd.confirm) { setFlash('password', 'err', '两次输入的新密码不一致'); return }
  saving.password = true
  try {
    const res: any = await studentApi.changePassword({ oldPassword: pwd.old, newPassword: pwd.next })
    pwd.old = ''; pwd.next = ''; pwd.confirm = ''
    setFlash('password', 'ok', `${res?.message || '密码已更新'} · ${timeLabel()}`)
  } catch (e: any) {
    setFlash('password', 'err', errorText(e, '密码修改失败'))
  } finally {
    saving.password = false
  }
}

// ---------------- 保存：我的伙伴 ----------------
async function savePartner() {
  if (saving.partner) return
  saving.partner = true
  try {
    const res: any = await studentApi.savePartner({
      petName: partner.petName.trim(),
      callName: partner.callName.trim(),
      birthday: partner.birthday || '',
      petId: partner.petId,
    })
    Object.assign(partner, res.partner)
    snap.partner = partnerKey()
    userStore.updatePetInfo({ name: partner.petName, type: partner.petImage })
    setFlash('partner', 'ok', doneText('伙伴资料'))
  } catch (e: any) {
    setFlash('partner', 'err', errorText(e, '保存失败，请稍后重试'))
  } finally {
    saving.partner = false
  }
}

// ---------------- 保存：学习与提醒 ----------------
async function saveStudy() {
  if (saving.study) return
  saving.study = true
  try {
    const res: any = await studentApi.savePreferences({
      dailyGoal: prefs.dailyGoal,
      reminderEnabled: prefs.reminderEnabled,
      remindStart: prefs.remindStart,
      remindEnd: prefs.remindEnd,
    })
    Object.assign(prefs, res.preferences)
    Object.assign(progress, res.progress)
    snap.study = studyKey()
    window.dispatchEvent(new CustomEvent('student-settings-updated'))
    setFlash('study', 'ok', doneText('学习偏好'))
  } catch (e: any) {
    setFlash('study', 'err', errorText(e, '保存失败，请稍后重试'))
  } finally {
    saving.study = false
  }
}

const goalPercent = computed(() => {
  const goal = Math.max(1, Number(prefs.dailyGoal) || 1)
  return Math.min(100, Math.round((progress.todayCount / goal) * 100))
})
const stepGoal = (delta: number) => {
  prefs.dailyGoal = Math.min(12, Math.max(1, Number(prefs.dailyGoal) + delta))
}

// ---------------- 撤回家长授权 ----------------
async function doRevoke() {
  if (revoking.value) return
  revoking.value = true
  try {
    const res: any = await studentApi.revokeConsent('学生本人在设置页发起撤回')
    revokeConfirm.value = false
    consentFlash.value = { kind: 'ok', text: res?.message || '已撤回家长授权' }
    await loadConsent()
  } catch (e: any) {
    consentFlash.value = { kind: 'err', text: errorText(e, '撤回失败，请稍后重试') }
  } finally {
    revoking.value = false
  }
}

// ---------------- 左侧分组导航 ----------------
const sections = [
  { id: 'account', index: '01', label: '账号与安全' },
  { id: 'password', index: '02', label: '登录密码' },
  { id: 'partner', index: '03', label: '我的伙伴' },
  { id: 'study', index: '04', label: '学习与提醒' },
  { id: 'privacy', index: '05', label: '隐私与家长授权' },
  { id: 'about', index: '06', label: '关于' },
]
const activeSection = ref('account')
const navEl = ref<HTMLElement | null>(null)

function goSection(id: string) {
  activeSection.value = id
  document.getElementById(id)?.scrollIntoView({ behavior: 'smooth', block: 'start' })
}

// 滚动时让当前分组自动跟到高亮，长导航自动横向居中
watch(activeSection, (id) => {
  const nav = navEl.value
  const btn = nav?.querySelector<HTMLElement>(`[data-id="${id}"]`)
  if (!nav || !btn) return
  const left = btn.offsetLeft - (nav.clientWidth - btn.clientWidth) / 2
  nav.scrollTo({ left: Math.max(0, left), behavior: 'smooth' })
})

// 吸顶导航约占 60px，滚过这个位置就算「进入」该分组
const ACTIVATE_OFFSET = 130

const onScroll = () => {
  const host = document.querySelector('.main-content')
  const panels = Array.from(document.querySelectorAll<HTMLElement>('.settings-page .panel'))
  if (!panels.length) return
  let current = panels[0].id
  for (const panel of panels) {
    if (panel.getBoundingClientRect().top <= ACTIVATE_OFFSET) current = panel.id
  }
  // 滚到底部时强制高亮最后一组，避免最后一屏永远点不亮
  if (host && host.scrollTop + host.clientHeight >= host.scrollHeight - 8) {
    current = panels[panels.length - 1].id
  }
  activeSection.value = current
}

let scrollHost: HTMLElement | null = null
onMounted(async () => {
  await Promise.all([loadSettings(), loadConsent(), loadTerms()])
  scrollHost = document.querySelector<HTMLElement>('.main-content')
  scrollHost?.addEventListener('scroll', onScroll, { passive: true })
  onScroll()
})
onBeforeUnmount(() => {
  scrollHost?.removeEventListener('scroll', onScroll)
})
</script>

<template>
<div class="settings-page">
  <!-- 快速导航：横向一行，滚动时吸在顶栏下方 -->
  <nav class="section-nav" aria-label="设置分组" ref="navEl">
    <button
      v-for="s in sections" :key="s.id" type="button"
      class="section-nav-item" :class="{ active: activeSection === s.id }"
      :data-id="s.id"
      :aria-current="activeSection === s.id ? 'true' : undefined"
      @click="goSection(s.id)"
    >
      <em>{{ s.index }}</em>
      <span>{{ s.label }}</span>
    </button>
  </nav>

  <div class="settings-body">
    <!-- ============ 左侧：身份卡 ============ -->
    <aside class="rail">
      <div class="rail-card">
        <div class="id-block">
          <img class="id-avatar" :src="profile.avatar" alt="avatar" @error="setImageFallback($event, DEFAULT_STUDENT_AVATAR)" />
          <div class="id-text">
            <strong>{{ profile.nickname || profile.name || '同学' }}</strong>
            <span>{{ profile.className }}<template v-if="profile.studentNo"> · {{ profile.studentNo }}</template></span>
          </div>
        </div>

        <div class="id-consent" :class="consentState">
          <i></i>
          <span>{{ consentStateText }}</span>
        </div>

        <p class="rail-note">这里的改动都会写入服务器数据库，刷新或换一台电脑登录后依然保留。</p>
      </div>
    </aside>

  <!-- ============ 右侧：分组设置 ============ -->
  <div class="panel-stack">
    <div v-if="loading" class="loading-block">
      <span class="loading-dot"></span>正在读取你的设置…
    </div>
    <div v-else-if="loadError" class="loading-block error">{{ loadError }}</div>

    <template v-else>
      <!-- 01 账号与安全 -->
      <section id="account" class="panel">
        <header class="panel-head">
          <span class="panel-index">01</span>
          <div class="panel-title">
            <h2>账号与安全</h2>
            <p>头像和昵称决定你在自己界面里的样子；姓名、班级以学校档案为准，这里不改。</p>
          </div>
        </header>

        <div class="rows">
          <div class="row">
            <div class="row-label">
              <span>头像</span>
              <small>选一个代表你的形象</small>
            </div>
            <div class="row-control">
              <div class="avatar-picker">
                <button
                  v-for="a in avatarOptions" :key="a" type="button"
                  class="avatar-option" :class="{ selected: profile.avatar === a }"
                  :aria-pressed="profile.avatar === a" @click="profile.avatar = a"
                >
                  <img :src="a" alt="" @error="setImageFallback($event, DEFAULT_STUDENT_AVATAR)" />
                </button>
              </div>
            </div>
          </div>

          <div class="row">
            <div class="row-label">
              <span>昵称</span>
              <small>只影响你自己的界面显示，老师看到的仍是真实姓名</small>
            </div>
            <div class="row-control">
              <input v-model="profile.nickname" class="text-input" type="text" maxlength="12" placeholder="1-12 个字" />
            </div>
          </div>

          <div class="row">
            <div class="row-label">
              <span>邮箱</span>
              <small>用于找回账号，可以留空</small>
            </div>
            <div class="row-control">
              <input v-model="profile.email" class="text-input" type="email" placeholder="name@school.com" />
            </div>
          </div>

          <div class="row">
            <div class="row-label">
              <span>手机号</span>
              <small>仅用于账号安全，不会公开展示</small>
            </div>
            <div class="row-control">
              <input v-model="profile.phone" class="text-input" type="tel" maxlength="11" placeholder="11 位手机号" />
            </div>
          </div>
        </div>

        <footer class="panel-foot">
          <span class="flash" :class="flash.account?.kind" v-if="flash.account">{{ flash.account.text }}</span>
          <span class="flash muted" v-else-if="dirty.account">有修改还没保存</span>
          <span class="foot-spacer"></span>
          <button type="button" class="btn-save" :disabled="!dirty.account || saving.account" @click="saveAccount">
            {{ saving.account ? '保存中…' : '保存资料' }}
          </button>
        </footer>
      </section>

      <!-- 02 登录密码 -->
      <section id="password" class="panel">
        <header class="panel-head">
          <span class="panel-index">02</span>
          <div class="panel-title">
            <h2>登录密码</h2>
            <p>修改后下一次登录请使用新密码，当前页面不需要重新登录。</p>
          </div>
        </header>

        <div class="rows">
          <div class="row">
            <div class="row-label"><span>当前密码</span><small>用于确认是你本人操作</small></div>
            <div class="row-control">
              <input v-model="pwd.old" class="text-input" type="password" autocomplete="current-password" placeholder="请输入当前密码" />
            </div>
          </div>
          <div class="row">
            <div class="row-label"><span>新密码</span><small>6-20 位，建议字母和数字组合</small></div>
            <div class="row-control">
              <input v-model="pwd.next" class="text-input" type="password" autocomplete="new-password" placeholder="请输入新密码" />
            </div>
          </div>
          <div class="row">
            <div class="row-label"><span>确认新密码</span><small>再输入一次，避免打错</small></div>
            <div class="row-control">
              <input v-model="pwd.confirm" class="text-input" type="password" autocomplete="new-password" placeholder="请再次输入新密码" />
            </div>
          </div>
        </div>

        <footer class="panel-foot">
          <span class="flash" :class="flash.password?.kind" v-if="flash.password">{{ flash.password.text }}</span>
          <span class="foot-spacer"></span>
          <button type="button" class="btn-save" :disabled="saving.password" @click="savePassword">
            {{ saving.password ? '提交中…' : '更新密码' }}
          </button>
        </footer>
      </section>

      <!-- 03 我的伙伴 -->
      <section id="partner" class="panel">
        <header class="panel-head">
          <span class="panel-index">03</span>
          <div class="panel-title">
            <h2>我的伙伴</h2>
            <p>它的称呼、样子和生日。经验与等级由学习记录自动成长，去「我的宠物」查看。</p>
          </div>
        </header>

        <div class="rows">
          <div class="row">
            <div class="row-label"><span>它的称呼</span><small>页面顶栏和聊天里都会用它</small></div>
            <div class="row-control">
              <input v-model="partner.petName" class="text-input" type="text" maxlength="12" placeholder="1-12 个字" />
            </div>
          </div>

          <div class="row">
            <div class="row-label"><span>它的样子</span><small>换形象不会影响已有的经验</small></div>
            <div class="row-control">
              <div class="pet-picker">
                <button
                  v-for="p in petOptions" :key="p.id" type="button"
                  class="pet-option" :class="{ selected: partner.petId === p.id }"
                  :aria-pressed="partner.petId === p.id" @click="partner.petId = p.id"
                >
                  <img :src="p.image" alt="" @error="setImageFallback($event, DEFAULT_PET_IMAGE)" />
                </button>
              </div>
            </div>
          </div>

          <div class="row">
            <div class="row-label"><span>它的生日</span><small>留空就当作还没记录</small></div>
            <div class="row-control">
              <input v-model="partner.birthday" class="text-input narrow" type="date" />
            </div>
          </div>

          <div class="row">
            <div class="row-label"><span>它怎么叫你</span><small>知心畅聊里它会这样称呼你</small></div>
            <div class="row-control">
              <input v-model="partner.callName" class="text-input" type="text" maxlength="10" placeholder="例如：小宇、队长" />
            </div>
          </div>
        </div>

        <footer class="panel-foot">
          <span class="flash" :class="flash.partner?.kind" v-if="flash.partner">{{ flash.partner.text }}</span>
          <span class="flash muted" v-else-if="dirty.partner">有修改还没保存</span>
          <span class="foot-spacer"></span>
          <button type="button" class="btn-ghost" @click="router.push('/student/my-pet')">查看它的成长</button>
          <button type="button" class="btn-save" :disabled="!dirty.partner || saving.partner" @click="savePartner">
            {{ saving.partner ? '保存中…' : '保存伙伴资料' }}
          </button>
        </footer>
      </section>

      <!-- 04 学习与提醒 -->
      <section id="study" class="panel">
        <header class="panel-head">
          <span class="panel-index">04</span>
          <div class="panel-title">
            <h2>学习与提醒</h2>
            <p>每天想完成几件事、什么时候希望被提醒一下。</p>
          </div>
        </header>

        <div class="rows">
          <div class="row">
            <div class="row-label">
              <span>每日目标</span>
              <small>以「完成一次学习动作」计数：上完一课、做完一组练习、做一本绘本都算一件</small>
            </div>
            <div class="row-control">
              <div class="goal-block">
                <div class="stepper">
                  <button type="button" @click="stepGoal(-1)" :disabled="prefs.dailyGoal <= 1" aria-label="减少">−</button>
                  <strong>{{ prefs.dailyGoal }}</strong>
                  <button type="button" @click="stepGoal(1)" :disabled="prefs.dailyGoal >= 12" aria-label="增加">+</button>
                  <span class="stepper-unit">件 / 天</span>
                </div>
                <div class="goal-progress">
                  <div class="goal-track"><div class="goal-fill" :style="{ width: goalPercent + '%' }"></div></div>
                  <span class="goal-text">今天已完成 <b>{{ progress.todayCount }}</b> 件</span>
                </div>
              </div>
            </div>
          </div>

          <div class="row">
            <div class="row-label">
              <span>学习提醒</span>
              <small>到时间后，你打开学生端会在页面顶部看到一条提示</small>
            </div>
            <div class="row-control">
              <div class="reminder-block">
                <button
                  type="button" class="switch" :class="{ on: prefs.reminderEnabled }"
                  role="switch" :aria-checked="prefs.reminderEnabled"
                  @click="prefs.reminderEnabled = !prefs.reminderEnabled"
                ><i></i></button>
                <div class="time-range" :class="{ off: !prefs.reminderEnabled }">
                  <input v-model="prefs.remindStart" class="text-input time" type="time" :disabled="!prefs.reminderEnabled" />
                  <span class="time-sep">—</span>
                  <input v-model="prefs.remindEnd" class="text-input time" type="time" :disabled="!prefs.reminderEnabled" />
                </div>
              </div>
              <p class="row-note">短信与手机推送通道尚未接入，所以提醒不会发到手机；它只在学生端页面内出现。</p>
            </div>
          </div>

          <div class="row">
            <div class="row-label"><span>每日使用时长</span><small>由学校统一设定，学生端不可修改</small></div>
            <div class="row-control">
              <p class="readonly-value">{{ usageLimitText }}，到时自动提醒休息</p>
            </div>
          </div>
        </div>

        <footer class="panel-foot">
          <span class="flash" :class="flash.study?.kind" v-if="flash.study">{{ flash.study.text }}</span>
          <span class="flash muted" v-else-if="dirty.study">有修改还没保存</span>
          <span class="foot-spacer"></span>
          <button type="button" class="btn-save" :disabled="!dirty.study || saving.study" @click="saveStudy">
            {{ saving.study ? '保存中…' : '保存偏好' }}
          </button>
        </footer>
      </section>

      <!-- 05 隐私与家长授权 -->
      <section id="privacy" class="panel">
        <header class="panel-head">
          <span class="panel-index">05</span>
          <div class="panel-title">
            <h2>隐私与家长授权</h2>
            <p>这些授权由家长给出，你在这里可以看到每一项的状态，也可以发起撤回。</p>
          </div>
        </header>

        <div v-if="consentError" class="inline-error">{{ consentError }}</div>

        <div class="consent-head" v-if="consent">
          <span class="state-chip" :class="consentState">{{ consentStateText }}</span>
          <span class="consent-line" v-if="consent.state === 'agreed'">
            {{ consent.guardianName || '监护人' }}（{{ consent.guardianRelation || '监护人' }}）·
            {{ consent.guardianPhone || '—' }} · {{ consent.methodText }}
          </span>
          <span class="consent-line" v-if="consent.state === 'agreed' && consent.consentedAt">
            登记于 {{ consent.consentedAt.slice(0, 10) }}，条款版本 {{ consent.termsVersion }}
          </span>
          <span class="consent-line" v-if="consent.state === 'revoked' && consent.revokedAt">
            撤回于 {{ consent.revokedAt.slice(0, 10) }}
          </span>
        </div>

        <div class="consent-items" v-if="consent && consent.state === 'agreed'">
          <div class="consent-item" v-for="item in consentItems" :key="item.code">
            <div class="consent-text">
              <span class="consent-title">{{ item.title }}</span>
              <small>{{ item.desc }}</small>
            </div>
            <span class="item-chip" :class="item.granted ? 'on' : 'off'">
              {{ item.required ? '使用必需' : item.granted ? '已同意' : '未同意' }}
            </span>
          </div>
        </div>

        <div class="consent-empty" v-if="consent && consent.state !== 'agreed'">
          <p v-if="consent.state === 'none'">
            还没有完成家长知情同意登记。AI 伙伴和知心畅聊需要家长同意「保存 AI 对话记录」后才能使用。
          </p>
          <p v-else>
            家长已撤回同意，AI 伙伴与知心畅聊暂停，对话也不再保存；学习课程、练习和宠物养成不受影响。
          </p>
          <p class="consent-empty-note">
            重新开启需要家长本人在学生端填写手机号并输入验证码完成，或由班主任回收纸质《告家长书》后统一登记；
            学生端不能代替家长勾选授权。
          </p>
        </div>

        <div class="consent-actions" v-if="consent && consent.state === 'agreed'">
          <template v-if="!revokeConfirm">
            <button type="button" class="btn-ghost danger" @click="revokeConfirm = true">撤回家长授权</button>
            <span class="row-note">撤回后对话记录不再保存，AI 伙伴暂停，班主任也看不到你的对话。</span>
          </template>
          <div v-else class="revoke-confirm">
            <p>确定要撤回吗？撤回后需要家长重新完成同意书才能恢复对话功能。</p>
            <div class="revoke-btns">
              <button type="button" class="btn-ghost" @click="revokeConfirm = false">先不撤回</button>
              <button type="button" class="btn-save danger" :disabled="revoking" @click="doRevoke">
                {{ revoking ? '撤回中…' : '确认撤回' }}
              </button>
            </div>
          </div>
        </div>

        <div class="consent-actions">
          <button type="button" class="link-btn" @click="goSection('about'); showTerms = true; loadTerms()">
            查看《家长知情同意书》全文
          </button>
          <span class="flash" :class="consentFlash?.kind" v-if="consentFlash">{{ consentFlash.text }}</span>
        </div>
      </section>

      <!-- 06 关于 -->
      <section id="about" class="panel">
        <header class="panel-head">
          <span class="panel-index">06</span>
          <div class="panel-title">
            <h2>关于</h2>
            <p>版本信息、条款入口和这个系统怎么处理你的数据。</p>
          </div>
        </header>

        <div class="rows">
          <div class="row">
            <div class="row-label"><span>版本</span><small>学生端 · 接口版本与条款版本</small></div>
            <div class="row-control">
              <p class="readonly-value">v{{ meta.version || '1.0.0' }} · 条款 {{ meta.termsVersion || '—' }}</p>
            </div>
          </div>

          <div class="row">
            <div class="row-label"><span>条款与个人信息处理规则</span><small>家长知情同意书的完整正文</small></div>
            <div class="row-control">
              <button type="button" class="btn-ghost" @click="toggleTerms">{{ showTerms ? '收起条款' : '展开条款全文' }}</button>
            </div>
          </div>

          <div class="row">
            <div class="row-label"><span>数据说明</span><small>哪些数字是自动算的</small></div>
            <div class="row-control">
              <p class="readonly-value">
                经验、等级、学习记录、情绪记录由系统按你的学习行为自动统计，不能在设置里直接修改。
              </p>
            </div>
          </div>

          <div class="row">
            <div class="row-label"><span>帮助与反馈</span><small>遇到问题找谁</small></div>
            <div class="row-control">
              <p class="readonly-value">请联系班主任或学校信息中心；账号与班级信息由学校统一维护。</p>
            </div>
          </div>
        </div>

        <div class="terms-body" v-if="showTerms">
          <div v-if="!terms" class="terms-loading">正在读取条款…</div>
          <template v-else>
            <h3>{{ terms.title }}</h3>
            <p class="terms-meta">版本 {{ terms.version }} · 更新于 {{ terms.updatedAt }}</p>
            <p class="terms-intro">{{ terms.intro }}</p>
            <div class="terms-section" v-for="(sec, i) in terms.sections" :key="i">
              <h4>{{ sec.title }}</h4>
              <p>{{ sec.body }}</p>
            </div>
            <p class="terms-note">{{ terms.note }}</p>
          </template>
        </div>
      </section>
    </template>
  </div>
  </div>
</div>
</template>

<style scoped>
.settings-page { padding: 16px 4px 4px; }

/* ---------- 快速导航：横向吸顶 ---------- */
.section-nav {
  position: sticky;
  /* 内容区自身就是滚动容器，吸顶后紧贴顶栏下沿 */
  top: 0;
  z-index: 40;
  display: flex; align-items: center; gap: 6px;
  margin-bottom: 16px; padding: 8px 10px;
  overflow-x: auto; overflow-y: hidden; white-space: nowrap;
  background: rgba(255, 252, 246, 0.97);
  border: 1px solid var(--stu-card-line);
  border-radius: 16px;
  box-shadow: 0 16px 30px -28px rgba(60, 45, 32, 0.5), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(20px) saturate(140%);
  -webkit-backdrop-filter: blur(20px) saturate(140%);
  scrollbar-width: none;
}
.section-nav::-webkit-scrollbar { display: none; }
.section-nav-item {
  flex: 0 0 auto;
  display: inline-flex; align-items: center; gap: 8px;
  padding: 9px 16px; border: 1px solid transparent; border-radius: 11px;
  background: transparent; color: var(--stu-ink-soft);
  font-family: inherit; font-size: 13.5px; line-height: 1.2; cursor: pointer;
  transition: background 0.18s ease, color 0.18s ease;
}
.section-nav-item em {
  font-style: normal; font-size: 10.5px; font-weight: 700; letter-spacing: 0.08em;
  color: var(--stu-ink-mute); font-variant-numeric: tabular-nums;
}
.section-nav-item:hover { background: rgba(184, 111, 92, 0.08); color: var(--stu-ink); }
.section-nav-item.active {
  background: var(--stu-ink); color: #f7f1e7; font-weight: 600;
  box-shadow: 0 10px 22px -18px rgba(60, 45, 32, 0.6);
}
.section-nav-item.active em { color: rgba(247, 241, 231, 0.7); }

.settings-body {
  display: grid;
  grid-template-columns: 282px minmax(0, 1fr);
  gap: 20px;
  align-items: start;
}

/* ---------- 左侧栏 ---------- */
/* 身份卡随页面滚动停在导航条下方 */
.rail { position: sticky; top: 66px; }
.rail-card {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  border-radius: 20px;
  padding: 20px 18px;
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}
.id-block { display: flex; align-items: center; gap: 12px; }
.id-avatar {
  width: 54px; height: 54px; border-radius: 50%; object-fit: cover; flex-shrink: 0;
  border: 2px solid rgba(184, 111, 92, 0.3);
  box-shadow: var(--stu-shadow-soft);
}
.id-text { display: flex; flex-direction: column; gap: 4px; min-width: 0; }
.id-text strong {
  font-size: 16px; font-weight: 700; color: var(--stu-ink);
  white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}
.id-text span { font-size: 12px; color: var(--stu-ink-mute); }

.id-consent {
  display: inline-flex; align-items: center; gap: 7px;
  margin-top: 14px; padding: 6px 12px; border-radius: 999px;
  font-size: 12px; font-weight: 600;
  border: 1px solid transparent;
}
.id-consent i { width: 6px; height: 6px; border-radius: 50%; background: currentColor; }
.id-consent.agreed { background: rgba(63, 122, 85, 0.11); border-color: rgba(63, 122, 85, 0.24); color: #3f7a55; }
.id-consent.revoked { background: rgba(179, 64, 47, 0.1); border-color: rgba(179, 64, 47, 0.22); color: #b3402f; }
.id-consent.none { background: rgba(191, 151, 70, 0.14); border-color: rgba(191, 151, 70, 0.3); color: #8a6a26; }

.rail-note {
  margin-top: 16px; padding-top: 14px; border-top: 1px solid var(--stu-line);
  font-size: 11.5px; line-height: 1.7; color: var(--stu-ink-mute);
}

/* ---------- 右侧分组容器：一张卡，内部用细线分层 ---------- */
.panel-stack {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  border-radius: 22px;
  padding: 6px 32px 10px;
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
  min-height: 420px;
}
.loading-block {
  display: flex; align-items: center; gap: 10px;
  padding: 60px 4px; font-size: 13px; color: var(--stu-ink-mute);
}
.loading-block.error { color: #b3402f; }
.loading-dot {
  width: 8px; height: 8px; border-radius: 50%; background: var(--stu-accent);
  animation: pulse 1.1s ease-in-out infinite;
}
@keyframes pulse { 0%, 100% { opacity: 0.25; transform: scale(0.8); } 50% { opacity: 1; transform: scale(1); } }

.panel { padding: 24px 0 20px; border-bottom: 1px solid var(--stu-line); scroll-margin-top: 66px; }
.panel:last-child { border-bottom: none; }

.panel-head { display: flex; align-items: flex-start; gap: 14px; }
.panel-index {
  padding-top: 4px; font-size: 11px; font-weight: 700; letter-spacing: 0.16em;
  color: var(--stu-accent); font-variant-numeric: tabular-nums;
}
.panel-title h2 { font-size: 17.5px; font-weight: 700; color: var(--stu-ink); letter-spacing: 0.01em; }
.panel-title p { margin-top: 6px; font-size: 12.5px; line-height: 1.65; color: var(--stu-ink-mute); }

/* ---------- 设置行 ---------- */
.rows { margin-top: 12px; }
.row {
  display: grid; grid-template-columns: 220px minmax(0, 1fr);
  gap: 22px; align-items: center;
  padding: 13px 0;
}
.row + .row { border-top: 1px solid var(--stu-line); }
.row-label { display: flex; flex-direction: column; gap: 4px; }
.row-label > span { font-size: 13.5px; font-weight: 600; color: var(--stu-ink); }
.row-label small { font-size: 11.5px; line-height: 1.55; color: var(--stu-ink-mute); }
.row-control { min-width: 0; }
.row-note { margin-top: 8px; font-size: 11.5px; line-height: 1.6; color: var(--stu-ink-mute); }

.text-input {
  width: 100%; max-width: 360px;
  padding: 10px 13px;
  border: 1px solid var(--stu-line-strong);
  border-radius: 11px;
  font-size: 13.5px; font-family: inherit; color: var(--stu-ink);
  background: rgba(255, 255, 255, 0.68);
  transition: border-color 0.18s ease, box-shadow 0.18s ease, background 0.18s ease;
}
.text-input:focus {
  outline: none; border-color: var(--stu-accent);
  box-shadow: 0 0 0 3px var(--stu-accent-soft);
  background: rgba(255, 255, 255, 0.9);
}
.text-input:disabled { background: rgba(28, 42, 34, 0.04); color: var(--stu-ink-mute); }
.text-input.narrow { max-width: 180px; }
.text-input.time { width: 118px; }

.readonly-value { font-size: 13px; line-height: 1.65; color: var(--stu-ink-soft); }

/* 头像 / 宠物形象选择 */
.avatar-picker { display: flex; flex-wrap: wrap; gap: 10px; }
.avatar-option {
  width: 46px; height: 46px; padding: 0; overflow: hidden;
  border: 1px solid var(--stu-line-strong); border-radius: 50%;
  background: rgba(255, 255, 255, 0.7); cursor: pointer;
  transition: border-color 0.18s ease, transform 0.18s ease, box-shadow 0.18s ease;
}
.avatar-option img { width: 100%; height: 100%; object-fit: cover; display: block; }
.avatar-option:hover { transform: translateY(-2px); border-color: rgba(184, 111, 92, 0.45); }
.avatar-option.selected {
  border-color: var(--stu-accent);
  box-shadow: 0 0 0 3px rgba(184, 111, 92, 0.18);
}
.pet-picker { display: flex; flex-wrap: wrap; gap: 9px; }
.pet-option {
  width: 54px; height: 54px; padding: 3px; overflow: hidden;
  border: 1px solid var(--stu-line-strong); border-radius: 14px;
  background: #fff; cursor: pointer;
  transition: border-color 0.18s ease, transform 0.18s ease, box-shadow 0.18s ease;
}
.pet-option img { width: 100%; height: 100%; object-fit: contain; display: block; border-radius: 10px; }
.pet-option:hover { transform: translateY(-2px); border-color: rgba(184, 111, 92, 0.45); }
.pet-option.selected { border-color: var(--stu-accent); box-shadow: 0 0 0 3px rgba(184, 111, 92, 0.16); }

/* 每日目标 */
.goal-block { display: flex; align-items: center; gap: 22px; flex-wrap: wrap; }
.stepper {
  display: inline-flex; align-items: center; gap: 4px;
  padding: 4px; border-radius: 999px;
  border: 1px solid var(--stu-line-strong); background: rgba(255, 255, 255, 0.66);
}
.stepper button {
  width: 26px; height: 26px; border-radius: 50%;
  border: none; background: var(--stu-accent-soft); color: var(--stu-accent-deep);
  font-size: 15px; line-height: 1; cursor: pointer; font-family: inherit;
  transition: background 0.18s ease;
}
.stepper button:hover:not(:disabled) { background: rgba(184, 111, 92, 0.24); }
.stepper button:disabled { opacity: 0.35; cursor: default; }
.stepper strong {
  min-width: 26px; text-align: center; font-size: 15.5px; color: var(--stu-ink);
  font-variant-numeric: tabular-nums;
}
.stepper-unit { padding-right: 8px; font-size: 11.5px; color: var(--stu-ink-mute); }
.goal-progress { display: flex; flex-direction: column; gap: 6px; min-width: 168px; }
.goal-track {
  height: 7px; border-radius: 999px; overflow: hidden;
  background: rgba(28, 42, 34, 0.08);
}
.goal-fill {
  height: 100%; border-radius: 999px;
  background: linear-gradient(90deg, var(--stu-accent) 0%, var(--stu-gold) 100%);
  transition: width 0.5s ease;
}
.goal-text { font-size: 11.5px; color: var(--stu-ink-mute); }
.goal-text b { color: var(--stu-accent-deep); font-size: 12.5px; }

/* 提醒 */
.reminder-block { display: flex; align-items: center; gap: 16px; flex-wrap: wrap; }
.switch {
  position: relative; width: 46px; height: 26px; padding: 0;
  border-radius: 999px; border: 1px solid var(--stu-line-strong);
  background: rgba(28, 42, 34, 0.12); cursor: pointer;
  transition: background 0.22s ease, border-color 0.22s ease;
}
.switch i {
  position: absolute; top: 2px; left: 2px;
  width: 20px; height: 20px; border-radius: 50%;
  background: #fff; box-shadow: 0 2px 6px -2px rgba(60, 45, 32, 0.5);
  transition: transform 0.22s ease;
}
.switch.on { background: var(--stu-accent); border-color: var(--stu-accent); }
.switch.on i { transform: translateX(20px); }
.time-range { display: inline-flex; align-items: center; gap: 8px; }
.time-range.off { opacity: 0.45; }
.time-sep { font-size: 12px; color: var(--stu-ink-mute); }

/* ---------- 页脚 ---------- */
.panel-foot {
  display: flex; align-items: center; gap: 12px; flex-wrap: wrap;
  margin-top: 6px; padding-top: 16px; border-top: 1px solid var(--stu-line);
}
.foot-spacer { flex: 1; }
.flash { display: inline-flex; align-items: center; gap: 7px; font-size: 12.5px; }
.flash::before { content: ''; width: 6px; height: 6px; border-radius: 50%; background: currentColor; }
.flash.ok { color: #3f7a55; }
.flash.err { color: #b3402f; }
.flash.muted { color: var(--stu-ink-mute); }
.flash.muted::before { background: var(--stu-ink-mute); }

.btn-save {
  padding: 10px 24px; border: none; border-radius: 999px;
  background: var(--stu-ink); color: #f7f1e7;
  font-size: 13.5px; font-weight: 600; font-family: inherit; cursor: pointer;
  box-shadow: 0 16px 30px -22px rgba(60, 45, 32, 0.55);
  transition: transform 0.2s ease, box-shadow 0.2s ease, opacity 0.2s ease;
}
.btn-save:hover:not(:disabled) { transform: translateY(-1px); box-shadow: 0 20px 34px -20px rgba(60, 45, 32, 0.5); }
.btn-save:disabled { opacity: 0.34; cursor: default; box-shadow: none; transform: none; }
.btn-save.danger { background: #b3402f; }
.btn-ghost {
  padding: 9px 18px; border-radius: 999px;
  border: 1px solid var(--stu-line-strong); background: rgba(255, 255, 255, 0.62);
  color: var(--stu-ink); font-size: 13px; font-family: inherit; cursor: pointer;
  transition: border-color 0.18s ease, background 0.18s ease, color 0.18s ease;
}
.btn-ghost:hover { border-color: rgba(184, 111, 92, 0.45); color: var(--stu-accent-deep); background: rgba(255, 255, 255, 0.85); }
.btn-ghost.danger { border-color: rgba(179, 64, 47, 0.32); color: #b3402f; }
.btn-ghost.danger:hover { background: rgba(179, 64, 47, 0.08); border-color: rgba(179, 64, 47, 0.5); }
.link-btn {
  padding: 0; border: none; background: none;
  color: var(--stu-accent-deep); font-size: 12.5px; font-family: inherit;
  text-decoration: underline; text-underline-offset: 3px; cursor: pointer;
}

/* ---------- 家长授权 ---------- */
.inline-error { margin-top: 12px; font-size: 12.5px; color: #b3402f; }
.consent-head {
  display: flex; align-items: center; gap: 12px; flex-wrap: wrap;
  margin-top: 14px;
}
.state-chip {
  padding: 5px 12px; border-radius: 999px; font-size: 12px; font-weight: 600;
  border: 1px solid transparent;
}
.state-chip.agreed { background: rgba(63, 122, 85, 0.11); border-color: rgba(63, 122, 85, 0.24); color: #3f7a55; }
.state-chip.revoked { background: rgba(179, 64, 47, 0.1); border-color: rgba(179, 64, 47, 0.22); color: #b3402f; }
.state-chip.none { background: rgba(191, 151, 70, 0.14); border-color: rgba(191, 151, 70, 0.3); color: #8a6a26; }
.consent-line { font-size: 12px; color: var(--stu-ink-mute); }

.consent-items { margin-top: 8px; }
.consent-item {
  display: flex; align-items: center; gap: 16px;
  padding: 13px 0; border-top: 1px solid var(--stu-line);
}
.consent-text { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 4px; }
.consent-title { font-size: 13.5px; font-weight: 600; color: var(--stu-ink); }
.consent-text small { font-size: 11.5px; line-height: 1.6; color: var(--stu-ink-mute); }
.item-chip {
  flex-shrink: 0; padding: 4px 11px; border-radius: 999px;
  font-size: 11.5px; font-weight: 600; border: 1px solid transparent;
}
.item-chip.on { background: rgba(63, 122, 85, 0.11); border-color: rgba(63, 122, 85, 0.22); color: #3f7a55; }
.item-chip.off { background: rgba(28, 42, 34, 0.05); border-color: var(--stu-line); color: var(--stu-ink-mute); }

.consent-empty {
  margin-top: 12px; padding: 14px 16px; border-radius: 14px;
  background: rgba(191, 151, 70, 0.09); border: 1px solid rgba(191, 151, 70, 0.24);
  font-size: 12.5px; line-height: 1.75; color: var(--stu-ink-soft);
}
.consent-empty-note { margin-top: 6px; color: var(--stu-ink-mute); }

.consent-actions {
  display: flex; align-items: center; gap: 14px; flex-wrap: wrap;
  margin-top: 16px; padding-top: 14px; border-top: 1px solid var(--stu-line);
}
.revoke-confirm {
  width: 100%; padding: 14px 16px; border-radius: 14px;
  background: rgba(179, 64, 47, 0.06); border: 1px solid rgba(179, 64, 47, 0.2);
}
.revoke-confirm p { font-size: 12.5px; line-height: 1.7; color: #8d3a2c; }
.revoke-btns { display: flex; gap: 10px; margin-top: 12px; }

/* ---------- 条款 ---------- */
.terms-body {
  margin-top: 16px; padding: 20px 22px;
  border-radius: 16px;
  background: rgba(255, 255, 255, 0.56);
  border: 1px solid var(--stu-line);
}
.terms-body h3 { font-size: 15px; font-weight: 700; color: var(--stu-ink); }
.terms-meta { margin-top: 6px; font-size: 11.5px; color: var(--stu-ink-mute); }
.terms-intro { margin-top: 12px; font-size: 12.5px; line-height: 1.8; color: var(--stu-ink-soft); }
.terms-section { margin-top: 14px; }
.terms-section h4 { font-size: 13px; font-weight: 700; color: var(--stu-accent-deep); }
.terms-section p { margin-top: 5px; font-size: 12.5px; line-height: 1.8; color: var(--stu-ink-soft); }
.terms-note {
  margin-top: 16px; padding-top: 12px; border-top: 1px solid var(--stu-line);
  font-size: 11.5px; color: var(--stu-ink-mute);
}
.terms-loading { font-size: 12.5px; color: var(--stu-ink-mute); }

/* ---------- 窄屏 ---------- */
@media (min-width: 1600px) {
  .settings-body { grid-template-columns: 300px minmax(0, 1fr); gap: 24px; }
  .panel-stack { padding: 6px 42px 10px; }
  .row { grid-template-columns: 248px minmax(0, 1fr); gap: 26px; }
  .text-input { max-width: 420px; }
  .section-nav-item { font-size: 14px; padding: 10px 18px; }
}
@media (max-width: 1180px) {
  .settings-body { grid-template-columns: 1fr; }
  .rail { position: static; }
  .rail-card { display: flex; flex-wrap: wrap; align-items: center; gap: 12px; }
  .id-consent { margin-top: 0; }
  .rail-note { width: 100%; margin-top: 6px; }
  .panel-stack { padding: 6px 20px 10px; }
}
@media (max-width: 860px) {
  .row { grid-template-columns: 1fr; gap: 8px; align-items: start; }
  .panel-foot { flex-direction: column; align-items: stretch; }
  .panel-foot .btn-save { width: 100%; }
  .section-nav { border-radius: 14px; padding: 6px 8px; }
  .section-nav-item { padding: 8px 12px; font-size: 13px; }
}
</style>
