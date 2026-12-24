<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useUserStore } from '../../stores/user'
import { studentApi } from '../../api/student'

const userStore = useUserStore()

// 首页只读真实记录：学习路径（课程/进度/足迹/弱项）是主数据源，任务与提问各自独立降级
const pathReady = ref(false)
const summary = ref<any>({})
const roadmap = ref<any[]>([])
const nextNode = ref<any>(null)
const activity = ref<any[]>([])
const weakTopics = ref<any[]>([])
const typeCount = ref<Record<string, number>>({})
const chatHistory = ref<any[]>([])
const tasks = ref<any[]>([])

const today = new Intl.DateTimeFormat('zh-CN', { month: 'long', day: 'numeric', weekday: 'long' }).format(new Date())
const gradeText = computed(() => userStore.grade || '')

// ---- 今天这一课 ----
const nextTitle = computed(() => nextNode.value?.title || '')
const nextCategory = computed(() => nextNode.value?.category || '')
const nextReason = computed(() => nextNode.value?.reason || nextNode.value?.hint || '')
// 还差什么才能点亮：只用后端给出的真实状态描述，不显示「最高 0 分」这种读起来像报错的数字
const nodeHint = computed(() => {
  const n = nextNode.value
  if (!n) return ''
  if (n.status === 'mastered') return '这一课已经点亮，随时可以回来复习。'
  if (n.bestScore) return `上次最高 ${n.bestScore} 分，再拿一次满分就能点亮。`
  if (n.studyCount) return '已经学过，还没拿到分数；做一次云笺小试就能点亮。'
  return '还没开始，点开就能学。'
})
const masteredCount = computed(() => Number(summary.value?.masteredCount || 0))
const courseTotal = computed(() => Number(summary.value?.courseTotal || 0))
const streakDays = computed(() => Number(summary.value?.streakDays || 0))

// ---- 成果：三件真实发生过的事（没有就整条不出现，不放 0）----
const facts = computed(() => {
  const s = summary.value || {}
  return [
    { key: 'book', text: `绘本 ${Number(s.bookMade || 0)} 本`, show: Number(s.bookMade || 0) > 0 },
    { key: 'quiz', text: `小测最高 ${Number(s.quizBest || 0)} 分`, show: Number(s.quizBest || 0) > 0 },
    { key: 'day', text: `学习 ${Number(s.studyDays || 0)} 天`, show: Number(s.studyDays || 0) > 0 },
  ].filter(f => f.show)
})

// ---- 探究五步：全部由真实学习记录推导；只表达状态，不带数字 ----
const steps = computed(() => {
  const asked = chatHistory.value.filter((m: any) => m.type === 'user').length
  const explored = Number(typeCount.value.animation || 0) + Number(typeCount.value.book || 0)
  const quizzed = Number(typeCount.value.quiz || 0)
  const reflected = roadmap.value.some((n: any) => n.selfRatedHard)
  return [
    { key: 'ask', label: '问', name: '提出疑问', done: asked > 0 },
    { key: 'probe', label: '探', name: '看讲解', done: explored > 0 },
    { key: 'try', label: '试', name: '做小试', done: quizzed > 0 },
    { key: 'master', label: '成', name: '点亮一课', done: masteredCount.value > 0 },
    { key: 'review', label: '顾', name: '标出难点', done: reflected },
  ]
})
const currentStep = computed(() => steps.value.findIndex(s => !s.done))

// ---- 我的问题：读真表 inquiry_questions（问题卡，不再从对话里临时推断）----
const questionCards = ref<any[]>([])
const openQuestionCount = computed(() => questionCards.value.filter((q: any) => q.status !== 'resolved').length)

// ---- 还要回头看：小测没满分 + 自己标过偏难的课（都来自真实记录，最多两条）----
const reviewItems = computed(() => weakTopics.value.slice(0, 2))

// ---- 最近的记录：连续的重复行为合并成一条，避免同一秒刷出三行一样的内容 ----
const recentRecords = computed(() => {
  const out: any[] = []
  for (const a of activity.value) {
    const last = out[out.length - 1]
    if (last && last.type === a.type && last.topic === a.topic && last.score === a.score && last.time === a.time) {
      last.count += 1
      continue
    }
    if (out.length === 4) break
    out.push({ ...a, count: 1 })
  }
  return out
})
const showScore = (r: any) => (r.type === 'quiz' || r.type === 'programming') && r.score !== null && r.score !== undefined

// ---- 老师布置：同名任务合并成一组（后端任务名常常重复），组内逐条列老师与截止 ----
const shortDate = (d: string) => (/^\d{4}-\d{2}-\d{2}/.test(d) ? d.slice(5).replace('-', '/') : d)
const taskGroups = computed(() => {
  const groups: Array<{ title: string; count: number; items: Array<{ id: number; teacher: string; deadline: string; points: number }> }> = []
  for (const t of tasks.value) {
    const title = String(t.title || '任务')
    let g = groups.find(x => x.title === title)
    if (!g) { g = { title, count: 0, items: [] }; groups.push(g) }
    g.count += 1
    if (g.items.length < 3) {
      g.items.push({
        id: t.id,
        teacher: t.teacher || '老师',
        deadline: shortDate(String(t.deadline || '')),
        points: Number(t.points || 0),
      })
    }
  }
  return groups.slice(0, 2)
})
const taskPoints = computed(() => tasks.value.reduce((sum, t) => sum + Number(t.points || 0), 0))

onMounted(() => {
  // 三个请求互不依赖：谁先回来谁先渲染，任何一个失败都不影响其余区块
  studentApi.getDashboard()
    .then((dash: any) => { if (dash) userStore.applyDashboard(dash) })
    .catch(() => {})

  studentApi.getTasks()
    .then((data: any) => {
      const daily = Array.isArray(data?.dailyTasks) ? data.dailyTasks : []
      const weekly = Array.isArray(data?.weeklyTasks) ? data.weeklyTasks : []
      tasks.value = [...daily, ...weekly]
    })
    .catch(() => {})

  studentApi.getAIChatHistory()
    .then((data: any) => { if (Array.isArray(data)) chatHistory.value = data })
    .catch(() => {})

  studentApi.getQuestions()
    .then((data: any) => { questionCards.value = (data?.questions || []).slice(0, 3) })
    .catch(() => {})

  studentApi.getLearningPath()
    .then((path: any) => {
      if (!path) return
      summary.value = path.summary || {}
      roadmap.value = path.roadmap || []
      nextNode.value = path.nextNode || null
      activity.value = path.activity || []
      weakTopics.value = path.weakTopics || []
      const counts: Record<string, number> = {}
      ;(path.typeBreakdown || []).forEach((t: any) => { counts[t.key] = Number(t.count) || 0 })
      typeCount.value = counts
    })
    .catch(() => {})
    .finally(() => { pathReady.value = true })
})
</script>

<template>
<div class="home">
  <article class="sheet">
    <p class="meta">
      {{ today }}<template v-if="gradeText"> · {{ gradeText }}</template>
      <template v-if="pathReady && streakDays > 0"> · 连续学习 {{ streakDays }} 天</template>
    </p>

    <!-- 一、今天这一课：全页唯一主信息 + 唯一主操作 -->
    <section class="band hero-band">
      <header class="hero">
        <template v-if="pathReady">
          <p class="kicker">{{ nextCategory || '下一课' }}</p>
          <h1 class="title">{{ nextTitle || '还没有可学的课程' }}</h1>
          <p class="lede">{{ nextReason || '去 AI 研习里挑一个你最想弄明白的问题。' }}</p>
          <p v-if="nodeHint && nextTitle" class="hint">{{ nodeHint }}</p>
        </template>
        <template v-else>
          <span class="skeleton sk-kicker"></span>
          <span class="skeleton sk-title"></span>
          <span class="skeleton sk-lede"></span>
        </template>

        <div class="actions">
          <router-link class="cta" to="/student/ai-learning">
            {{ nextTitle || !pathReady ? '进入这一课' : '去 AI 研习' }}<i class="cta-arrow">→</i>
          </router-link>
          <p v-if="facts.length" class="facts">
            <template v-for="(f, i) in facts" :key="f.key">
              <span v-if="i" class="facts-sep">·</span>{{ f.text }}
            </template>
          </p>
          <p v-else-if="pathReady" class="facts facts-empty">还没有留下成果，学完一课、做一次小试就会记在这里。</p>
        </div>
      </header>

      <!-- 探究五步：这一课怎么学，进度数字全页只出现一次 -->
      <aside class="rail">
        <div class="rail-head">
          <span class="label">探究五步</span>
          <span class="rail-stat">
            <template v-if="pathReady">已点亮 <b>{{ masteredCount }}</b> / {{ courseTotal }}</template>
            <template v-else>—</template>
          </span>
        </div>
        <ol class="steps">
          <li v-for="(s, i) in steps" :key="s.key" :class="{ done: pathReady && s.done, current: pathReady && i === currentStep }">
            <span class="dot" aria-hidden="true"></span>
            <span class="step-word">{{ s.label }}</span>
            <span class="step-name">{{ s.name }}</span>
          </li>
        </ol>
      </aside>
    </section>

    <!-- 二、我的问题（真表 inquiry_questions）+ 还要回头看的课 -->
    <section class="band two">
      <div class="col">
        <p class="label">
          我的问题
          <span v-if="questionCards.length" class="count">待解决 {{ openQuestionCount }} 个</span>
          <router-link class="label-link" to="/student/questions">全部问题 →</router-link>
        </p>
        <ul v-if="questionCards.length" class="q-list">
          <li v-for="q in questionCards" :key="q.id">
            <span class="q-status" :class="'is-' + q.status">{{ q.statusLabel }}</span>
            <span class="q-text">{{ q.question }}</span>
            <span class="q-time">{{ q.createdAt.slice(5) }}</span>
          </li>
        </ul>
        <p v-else class="empty">{{ pathReady ? '还没存过问题卡。听不懂的地方在 AI 研习顶部存成问题，会留在这里。' : '正在读取…' }}</p>
      </div>

      <div class="col">
        <p class="label">还要回头看</p>
        <ul v-if="reviewItems.length" class="weak-list">
          <li v-for="w in reviewItems" :key="w.topic">
            <span class="weak-topic">{{ w.topic }}</span>
            <span class="weak-meta">{{ w.fromRating ? '你标过偏难' : '最高 ' + (w.bestScore || 0) + ' 分' }}</span>
          </li>
        </ul>
        <p v-else class="empty">{{ pathReady ? '暂时没有需要回头补的课，保持住。' : '正在读取…' }}</p>
        <router-link v-if="reviewItems.length" class="more" to="/student/ai-learning">回去补上 →</router-link>
      </div>
    </section>

    <!-- 三、最近的记录 + 老师布置 -->
    <section class="band two">
      <div class="col">
        <p class="label">
          最近的记录
          <router-link v-if="recentRecords.length" class="label-link" to="/student/growth-diary">全部足迹 →</router-link>
        </p>
        <ul v-if="recentRecords.length" class="rec-list">
          <li v-for="(r, i) in recentRecords" :key="i">
            <span class="rec-type">{{ r.typeLabel }}<template v-if="r.count > 1"> ×{{ r.count }}</template></span>
            <span class="rec-topic" :title="r.topic">{{ r.topic }}</span>
            <span v-if="showScore(r)" class="rec-score">{{ r.score }} 分</span>
            <span class="rec-time">{{ r.time }}</span>
          </li>
        </ul>
        <p v-else class="empty">{{ pathReady ? '还没有学习记录。' : '正在读取…' }}</p>
      </div>

      <div class="col">
        <p class="label">
          老师布置
          <router-link v-if="taskGroups.length" class="label-link" to="/student/tasks">查看任务 →</router-link>
        </p>
        <template v-if="taskGroups.length">
          <div v-for="g in taskGroups" :key="g.title" class="task-group">
            <p class="task-title">
              {{ g.title }}<span v-if="g.count > 1" class="times">×{{ g.count }}</span>
            </p>
            <ul class="task-list">
              <li v-for="t in g.items" :key="t.id">
                <span class="task-teacher">{{ t.teacher }}</span>
                <span v-if="t.deadline" class="task-deadline">截止 {{ t.deadline }}</span>
                <span class="task-points">+{{ t.points }}</span>
              </li>
            </ul>
          </div>
          <p class="task-sum">共 {{ tasks.length }} 项 · {{ taskPoints }} 点经验</p>
        </template>
        <p v-else class="empty">{{ pathReady ? '老师还没有布置任务。' : '正在读取…' }}</p>
      </div>
    </section>
  </article>
</div>
</template>

<style scoped>
/* 统一刻度：间距 4 / 8 / 12 / 16 / 24 / 32 / 48，字号 11 / 12.5 / 15 / 17 / 标题 */
.home { display: flex; }

/* 全页只有一张玻璃纸：分区靠细线与留白，没有并排卡片 */
.sheet {
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  width: 100%;
  max-width: 1180px;
  min-height: calc(100vh - var(--header-height) - 36px);
  margin: 0 auto;
  padding: 38px 56px 40px;
  border-radius: 26px;
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}

.meta {
  margin: 0;
  font-size: 11px;
  font-weight: 600;
  letter-spacing: .16em;
  color: var(--stu-ink-mute);
}

/* 三段之间：一条细线 + 均匀留白，右侧栏与上方栅格严格对齐 */
.band + .band {
  margin-top: 26px;
  padding-top: 24px;
  border-top: 1px solid var(--stu-line);
}
.hero-band,
.two {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 288px;
  gap: 0 52px;
  align-items: start;
}

/* ---------- 一、今天这一课 ---------- */
.hero { display: flex; flex-direction: column; align-items: flex-start; }
.kicker {
  margin: 0 0 10px;
  font-size: 12px;
  font-weight: 600;
  letter-spacing: .08em;
  color: var(--stu-accent-deep);
}
.title {
  margin: 0;
  max-width: 13em;
  font-size: clamp(32px, 2.5vw, 42px);
  line-height: 1.18;
  font-weight: 600;
  letter-spacing: -0.01em;
  color: var(--stu-ink);
}
.lede {
  margin: 14px 0 0;
  max-width: 26em;
  font-size: 15px;
  line-height: 1.8;
  color: var(--stu-ink-soft);
}
.hint {
  margin: 8px 0 0;
  max-width: 30em;
  font-size: 12.5px;
  line-height: 1.7;
  color: var(--stu-ink-mute);
}
.actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 10px 18px;
  margin-top: 26px;
}
.cta {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  height: 44px;
  padding: 0 22px 0 24px;
  border-radius: 999px;
  background: var(--stu-accent);
  color: #fff;
  font-size: 15px;
  font-weight: 600;
  text-decoration: none;
  box-shadow: 0 16px 30px -20px rgba(152, 82, 63, .9);
  transition: background .2s ease, transform .2s ease, box-shadow .2s ease;
}
.cta:hover { background: var(--stu-accent-deep); transform: translateY(-1px); box-shadow: 0 20px 34px -20px rgba(152, 82, 63, .9); }
.cta-arrow { font-style: normal; transition: transform .2s ease; }
.cta:hover .cta-arrow { transform: translateX(3px); }

/* 成果：一条真实事实，不是指标卡 */
.facts {
  margin: 0;
  font-size: 12.5px;
  color: var(--stu-ink-soft);
  font-variant-numeric: tabular-nums;
}
.facts-sep { margin: 0 6px; color: var(--stu-ink-mute); }
.facts-empty { max-width: 22em; line-height: 1.7; }

/* 加载占位：与正文同尺寸，不闪 0 值、不跳版 */
.skeleton {
  display: block;
  border-radius: 8px;
  background: rgba(28, 42, 34, .07);
  animation: pulse 1.6s ease-in-out infinite;
}
.sk-kicker { width: 74px; height: 12px; margin-bottom: 12px; }
.sk-title { width: min(80%, 440px); height: 40px; margin-bottom: 14px; }
.sk-lede { width: min(56%, 320px); height: 15px; }
@keyframes pulse { 0%, 100% { opacity: 1; } 50% { opacity: .45; } }

/* ---------- 探究五步 ---------- */
.rail { padding-top: 2px; }
.rail-head { display: flex; align-items: baseline; justify-content: space-between; gap: 12px; }
.rail-stat { font-size: 12px; color: var(--stu-ink-mute); font-variant-numeric: tabular-nums; }
.rail-stat b { font-size: 13px; font-weight: 700; color: var(--stu-ink); }

.steps { display: flex; flex-direction: column; gap: 16px; margin: 22px 0 0; padding: 0; list-style: none; }
.steps li { display: flex; align-items: center; gap: 11px; }
.dot {
  flex: none;
  width: 7px; height: 7px;
  border-radius: 50%;
  border: 1px solid rgba(28, 42, 34, .22);
  transition: background .2s ease, border-color .2s ease;
}
.step-word { width: 1em; flex: none; font-size: 16px; font-weight: 600; color: var(--stu-ink-mute); transition: color .2s ease; }
.step-name { font-size: 13px; color: var(--stu-ink-mute); }
.steps li.done .dot { background: var(--stu-accent); border-color: var(--stu-accent); }
.steps li.done .step-word { color: var(--stu-ink); }
.steps li.current .dot { border-color: var(--stu-accent-deep); box-shadow: 0 0 0 3px var(--stu-accent-soft); }
.steps li.current .step-word { color: var(--stu-accent-deep); }

/* ---------- 二 / 三：两列事实区 ---------- */
.col { display: flex; flex-direction: column; min-width: 0; }
.label {
  display: flex;
  align-items: baseline;
  gap: 10px;
  margin: 0 0 14px;
  font-size: 11px;
  font-weight: 700;
  letter-spacing: .16em;
  color: var(--stu-ink-mute);
}
.count { font-size: 11px; font-weight: 600; letter-spacing: .04em; color: var(--stu-ink-mute); }
.label-link {
  margin-left: auto;
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0;
  color: var(--stu-accent-deep);
  text-decoration: none;
}
.label-link:hover { text-decoration: underline; text-underline-offset: 3px; }

/* 我的问题 */
.q-list { display: flex; flex-direction: column; gap: 12px; margin: 0; padding: 0; list-style: none; }
.q-list li { display: flex; align-items: baseline; gap: 14px; }
.q-text {
  flex: 1;
  min-width: 0;
  font-size: 14px;
  line-height: 1.65;
  color: var(--stu-ink);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.q-time { flex: none; font-size: 11.5px; color: var(--stu-ink-mute); font-variant-numeric: tabular-nums; }
.q-status {
  flex: none;
  padding: 1px 7px;
  border-radius: 6px;
  font-size: 10.5px;
  font-weight: 700;
  color: var(--stu-accent-deep);
  background: var(--stu-accent-soft);
}
.q-status.is-resolved { color: #4f7a52; background: rgba(79, 122, 82, .14); }
.q-status.is-parked { color: var(--stu-ink-mute); background: rgba(28, 42, 34, .07); }

/* 还要回头看 */
.weak-list { display: flex; flex-direction: column; gap: 12px; margin: 0; padding: 0; list-style: none; }
.weak-list li { display: flex; align-items: baseline; justify-content: space-between; gap: 12px; }
.weak-topic {
  min-width: 0;
  font-size: 14px;
  font-weight: 600;
  color: var(--stu-ink);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.weak-meta { flex: none; font-size: 11.5px; color: var(--stu-blue); font-variant-numeric: tabular-nums; }
.more {
  align-self: flex-start;
  margin-top: 12px;
  font-size: 12.5px;
  font-weight: 600;
  color: var(--stu-accent-deep);
  text-decoration: none;
}
.more:hover { text-decoration: underline; text-underline-offset: 3px; }

/* 最近的记录 */
.rec-list { display: flex; flex-direction: column; margin: 0; padding: 0; list-style: none; }
.rec-list li {
  display: flex;
  align-items: baseline;
  gap: 10px;
  padding: 9px 0;
  border-bottom: 1px solid var(--stu-line);
}
.rec-list li:last-child { border-bottom: none; }
.rec-type { flex: none; font-size: 11.5px; font-weight: 600; color: var(--stu-accent-deep); }
.rec-topic {
  flex: 1;
  min-width: 0;
  font-size: 13.5px;
  color: var(--stu-ink);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.rec-score, .rec-time { flex: none; font-size: 11.5px; color: var(--stu-ink-mute); font-variant-numeric: tabular-nums; }
.rec-score { color: var(--stu-ink-soft); font-weight: 600; }

/* 老师布置 */
.task-group + .task-group { margin-top: 12px; }
.task-title {
  margin: 0 0 6px;
  font-size: 14px;
  font-weight: 600;
  color: var(--stu-ink);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.times { margin-left: 3px; font-size: 11.5px; font-weight: 600; color: var(--stu-ink-mute); }
.task-list { display: flex; flex-direction: column; gap: 6px; margin: 0; padding: 0; list-style: none; }
.task-list li { display: flex; align-items: baseline; gap: 8px; font-size: 11.5px; color: var(--stu-ink-mute); font-variant-numeric: tabular-nums; }
.task-teacher { color: var(--stu-ink-soft); }
.task-deadline { color: var(--stu-ink-mute); }
.task-points { margin-left: auto; font-weight: 600; color: var(--stu-accent-deep); }
.task-sum { margin: 12px 0 0; font-size: 11.5px; line-height: 1.7; color: var(--stu-ink-mute); font-variant-numeric: tabular-nums; }

.empty { margin: 0; max-width: 26em; font-size: 12.5px; line-height: 1.75; color: var(--stu-ink-mute); }

@media (max-width: 1240px) {
  .sheet { padding: 34px 40px 36px; }
  .hero-band, .two { grid-template-columns: minmax(0, 1fr) 248px; gap: 0 36px; }
}
@media (max-width: 900px) {
  .sheet { min-height: 0; padding: 28px 22px; justify-content: flex-start; }
  .hero-band, .two { grid-template-columns: minmax(0, 1fr); gap: 26px; }
  .rail { padding-top: 20px; border-top: 1px solid var(--stu-line); }
  .band + .band { margin-top: 22px; padding-top: 20px; }
}
@media (prefers-reduced-motion: reduce) {
  .skeleton { animation: none; }
  .cta, .cta-arrow, .dot, .step-word { transition: none; }
}
</style>
