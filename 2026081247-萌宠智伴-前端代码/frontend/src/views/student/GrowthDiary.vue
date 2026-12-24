<script setup lang="ts">
/**
 * 研习档案（原「成长记录」升级）
 * 只读聚合：问题、资料（课程图册）、对话、测验、编程提交、心情 —— 全部来自现有表。
 * 本页不新增任何写入，唯一会写库的动作仍是「记心情」（student_emotions）。
 */
import { ref, computed, onMounted } from 'vue'
import { studentApi } from '../../api/student'

interface TimelineItem {
  type: string
  typeLabel: string
  title: string
  detail: string
  at: string
  link: string
}

const loading = ref(true)
const pad = (n: number) => String(n).padStart(2, '0')
const ymd = (d: Date) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`
const timeline = ref<TimelineItem[]>([])
const steps = ref<any[]>([])
const doneSteps = ref(0)
const summary = ref<any>({})
const activeType = ref('')
const visibleCount = ref(24)

// 心情：保留原来的真实写入（student_emotions）
const moodEntries = ref<Record<string, any>>({})
const selectedDate = ref(ymd(new Date()))
const newNote = ref('')
const currentMood = ref('/images/Mood_Diary/happy.jpg')
const pointHistory = ref<Array<{ date: string; points: number }>>([])

const moodList = [
  { emoji: '/images/Mood_Diary/happy.jpg', name: '开心' }, { emoji: '/images/Mood_Diary/relax.jpg', name: '愉快' },
  { emoji: '/images/Mood_Diary/puzzled.jpg', name: '一般' }, { emoji: '/images/Mood_Diary/sad.jpg', name: '难过' },
  { emoji: '/images/Mood_Diary/angry.jpg', name: '生气' }, { emoji: '/images/Mood_Diary/shock.jpg', name: '困倦' },
]

const filters = [
  { key: '', label: '全部' },
  { key: 'question', label: '问题' },
  { key: 'material', label: '资料' },
  { key: 'chat', label: '对话' },
  { key: 'quiz', label: '测验' },
  { key: 'programming', label: '编程' },
  { key: 'mood', label: '心情' },
]

const typeDot: Record<string, string> = {
  question: '问', guess: '猜', resolved: '解', material: '料',
  chat: '聊', quiz: '试', programming: '码', mood: '心',
}

const filtered = computed(() => {
  if (!activeType.value) return timeline.value
  if (activeType.value === 'question') return timeline.value.filter(t => ['question', 'guess', 'resolved'].includes(t.type))
  return timeline.value.filter(t => t.type === activeType.value)
})
const shown = computed(() => filtered.value.slice(0, visibleCount.value))

const weekDays = computed(() => {
  const days = []
  const today = new Date()
  const names = ['周日', '周一', '周二', '周三', '周四', '周五', '周六']
  for (let i = 6; i >= 0; i--) {
    const date = new Date(today)
    date.setDate(today.getDate() - i)
    const dateStr = ymd(date)
    days.push({ date: dateStr, day: date.getDate(), weekDay: names[date.getDay()],
      entry: moodEntries.value[dateStr] || null })
  }
  return days
})

const moodBg = (day: any) => {
  if (!day.entry) return 'rgba(255, 255, 255, 0.35)'
  const map: Record<string, string> = {
    '/images/Mood_Diary/happy.jpg': 'rgba(184, 111, 92, 0.16)',
    '/images/Mood_Diary/relax.jpg': 'rgba(63, 112, 143, 0.14)',
    '/images/Mood_Diary/puzzled.jpg': 'rgba(191, 151, 70, 0.16)',
    '/images/Mood_Diary/sad.jpg': 'rgba(63, 112, 143, 0.22)',
  }
  return map[day.entry.mood] || 'rgba(255, 255, 255, 0.35)'
}

const selectDay = (date: string) => {
  selectedDate.value = date
  const entry = moodEntries.value[date]
  if (entry?.mood) currentMood.value = entry.mood
}

const setMood = (mood: string) => {
  currentMood.value = mood
  const date = selectedDate.value
  const entry = moodEntries.value[date] || { date, mood, note: '' }
  entry.mood = mood
  moodEntries.value[date] = entry
  studentApi.recordEmotion({ date, mood }).catch(() => {})
}

const addNote = async () => {
  if (!newNote.value.trim()) return
  const date = selectedDate.value
  const mood = currentMood.value
  const noteText = newNote.value
  const entry = moodEntries.value[date] || { date, mood, note: '' }
  entry.note = noteText
  entry.mood = mood
  moodEntries.value[date] = entry
  newNote.value = ''
  try {
    await studentApi.recordEmotion({ date, mood, note: noteText })
    await loadArchive()
  } catch (e) { /* 失败保持本地状态，不阻塞 */ }
}

const maxPoints = computed(() => Math.max(...pointHistory.value.map(p => p.points), 100))
const bars = computed(() => pointHistory.value.filter(p => !!p.date))

async function loadArchive() {
  try {
    const data: any = await studentApi.getArchive()
    timeline.value = data?.timeline || []
    steps.value = data?.steps || []
    doneSteps.value = data?.doneSteps || 0
    summary.value = data?.summary || {}
  } catch (e) {
    timeline.value = []
  } finally {
    loading.value = false
  }
}

onMounted(async () => {
  const [emotions, points] = await Promise.all([
    studentApi.getEmotions().catch(() => null),
    studentApi.getPoints().catch(() => null),
  ])
  if ((emotions as any)?.moodEntries) moodEntries.value = (emotions as any).moodEntries
  if (Array.isArray(points)) pointHistory.value = points.filter((p: any) => p.date)
  const todayEntry = moodEntries.value[selectedDate.value]
  if (todayEntry?.mood) currentMood.value = todayEntry.mood
  await loadArchive()
})
</script>

<template>
  <div class="archive-page">
    <header class="page-hero">
      <div>
        <p class="eyebrow">过程记录 · 反思回顾</p>
        <h2>研习档案</h2>
        <p class="hero-sub">
          这里只摆真实发生过的事：你提的问题、看过的资料、和 AI 的对话、做过的测验、跑通的代码、记下的心情。
          一条时间线按发生顺序排，点任意一条都能回到当时那一页。
        </p>
      </div>
      <div class="hero-stats">
        <div><strong>{{ summary.questionCount || 0 }}</strong><span>提出问题</span></div>
        <div><strong>{{ summary.resolvedCount || 0 }}</strong><span>已验证解决</span></div>
        <div><strong>{{ summary.quizCount || 0 }}</strong><span>小试次数</span></div>
        <div><strong>{{ doneSteps }}/6</strong><span>探究环节</span></div>
      </div>
    </header>

    <div class="archive-grid">
      <section class="card steps-card">
        <div class="card-head"><h3>六步完成度</h3><span>{{ doneSteps }}/6</span></div>
        <ul class="step-list">
          <li v-for="s in steps" :key="s.key" :class="{ done: s.done }">
            <i class="step-dot">{{ s.done ? '✓' : '·' }}</i>
            <div>
              <strong>{{ s.label }}</strong>
              <span>{{ s.hint }}</span>
            </div>
          </li>
        </ul>
        <router-link class="card-link" to="/student/questions">去「我的问题」写一条 →</router-link>
      </section>

      <section class="card timeline-card">
        <div class="card-head">
          <h3>过程时间线</h3>
          <span>共 {{ filtered.length }} 条</span>
        </div>
        <div class="filter-row">
          <button v-for="f in filters" :key="f.key" class="filter-btn"
                  :class="{ active: activeType === f.key }" @click="activeType = f.key; visibleCount = 24">
            {{ f.label }}
          </button>
        </div>

        <p v-if="loading" class="empty-tip">正在汇总你的过程记录…</p>
        <ol v-else-if="shown.length" class="timeline">
          <li v-for="(item, i) in shown" :key="i" class="tl-item" :class="'tl-' + item.type">
            <i class="tl-dot">{{ typeDot[item.type] || '记' }}</i>
            <div class="tl-body">
              <div class="tl-top">
                <span class="tl-label">{{ item.typeLabel }}</span>
                <span class="tl-time">{{ item.at }}</span>
              </div>
              <p class="tl-title">{{ item.title }}</p>
              <p v-if="item.detail" class="tl-detail">{{ item.detail }}</p>
              <router-link v-if="item.link" class="tl-link" :to="item.link">回到这一页 →</router-link>
            </div>
          </li>
        </ol>
        <p v-else class="empty-tip">这一类还没有记录。去研习台提一个问题、做一次小试、或者看一节课的图册。</p>
        <button v-if="filtered.length > shown.length" class="more-btn" @click="visibleCount += 24">
          再看 24 条（还有 {{ filtered.length - shown.length }} 条）
        </button>
      </section>

      <section class="card mood-week">
        <div class="card-head"><h3>近一周心情</h3><span>点一天可以补记</span></div>
        <div class="mood-cards">
          <div v-for="day in weekDays" :key="day.date" class="mood-card"
               :class="{ selected: day.date === selectedDate }" :style="{ background: moodBg(day) }"
               @click="selectDay(day.date)">
            <span class="mood-weekday">{{ day.weekDay }}</span>
            <span class="mood-daynum">{{ day.day }}</span>
            <img class="mood-img" :src="day.entry?.mood || '/images/Mood_Diary/happy.jpg'" alt="心情" />
            <span v-if="day.entry?.note" class="mood-note">{{ day.entry.note.slice(0, 12) }}</span>
          </div>
        </div>

        <div class="mood-editor">
          <div class="mood-picker">
            <button v-for="m in moodList" :key="m.emoji" class="mood-btn"
                    :class="{ active: currentMood === m.emoji }" @click="setMood(m.emoji)">
              <img :src="m.emoji" :alt="m.name" />
            </button>
          </div>
          <div class="note-row">
            <input v-model="newNote" placeholder="写下今天的心情或一句反思…" @keyup.enter="addNote" />
            <button @click="addNote">记下</button>
          </div>
          <p class="mood-hint">{{ selectedDate }} · 心情与一句话会写进档案时间线</p>
        </div>
      </section>

      <section class="card points-card">
        <div class="card-head"><h3>经验明细</h3><span>近 7 条发放记录</span></div>
        <div v-if="bars.length" class="bars">
          <div v-for="(item, i) in bars" :key="i" class="bar-col">
            <span class="bar-val">{{ item.points }}</span>
            <div class="bar" :style="{ height: Math.max(6, item.points / maxPoints * 100) + '%' }"></div>
            <span class="bar-date">{{ item.date.slice(5) }}</span>
          </div>
        </div>
        <p v-else class="empty-tip">还没有经验发放记录。老师发放经验后，会出现在这里。</p>
      </section>
    </div>
  </div>
</template>

<style scoped>
.archive-page { display: flex; flex-direction: column; gap: 16px; padding: 4px; color: var(--stu-ink); }
.page-hero, .card {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  border-radius: 20px;
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}
.page-hero { display: flex; align-items: center; justify-content: space-between; gap: 24px; padding: 22px 26px; }
.eyebrow { margin: 0; font-size: 11.5px; font-weight: 600; letter-spacing: .6px; text-transform: uppercase; color: var(--stu-ink-mute); }
.page-hero h2 { margin: 6px 0 8px; font-size: 22px; font-weight: 700; }
.hero-sub { margin: 0; max-width: 72ch; font-size: 13.5px; line-height: 1.7; color: var(--stu-ink-soft); }
.hero-stats { display: flex; gap: 10px; flex-shrink: 0; }
.hero-stats div {
  min-width: 84px; text-align: center; padding: 12px 10px;
  background: rgba(255, 255, 255, .58); border: 1px solid var(--stu-card-line); border-radius: 16px;
}
.hero-stats strong { display: block; font-size: 22px; font-weight: 700; color: var(--stu-accent-deep); }
.hero-stats span { font-size: 11px; color: var(--stu-ink-mute); }

.archive-grid { display: grid; grid-template-columns: 320px minmax(0, 1fr); gap: 16px; align-items: start; }
.card { padding: 20px; display: flex; flex-direction: column; gap: 14px; }
.card-head { display: flex; align-items: baseline; justify-content: space-between; gap: 10px;
  padding-bottom: 10px; border-bottom: 1px solid var(--stu-line); }
.card-head h3 { margin: 0; display: flex; align-items: center; gap: 9px; font-size: 15px; font-weight: 700; }
.card-head h3::before { content: ''; width: 4px; height: 15px; border-radius: 3px;
  background: linear-gradient(180deg, var(--stu-accent), var(--stu-gold)); }
.card-head span { font-size: 11.5px; color: var(--stu-ink-mute); }
.card-link { font-size: 12.5px; font-weight: 600; color: var(--stu-accent-deep); text-decoration: none; }

.step-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 10px; }
.step-list li { display: flex; gap: 10px; align-items: flex-start; }
.step-dot {
  flex-shrink: 0; width: 22px; height: 22px; border-radius: 50%; font-style: normal;
  display: flex; align-items: center; justify-content: center; font-size: 11px; font-weight: 700;
  color: var(--stu-ink-mute); background: rgba(28, 42, 34, .06); border: 1px solid var(--stu-line);
}
.step-list li.done .step-dot { color: #fff; background: var(--stu-accent); border-color: var(--stu-accent); }
.step-list strong { display: block; font-size: 13px; font-weight: 600; }
.step-list span { display: block; margin-top: 2px; font-size: 11.5px; line-height: 1.5; color: var(--stu-ink-mute); }

.timeline-card { grid-column: 2; grid-row: 1 / span 3; }
.filter-row { display: flex; flex-wrap: wrap; gap: 6px; }
.filter-btn {
  height: 28px; padding: 0 12px; font-family: inherit; font-size: 12px; cursor: pointer;
  color: var(--stu-ink-soft); background: rgba(255, 255, 255, .55);
  border: 1px solid var(--stu-line-strong); border-radius: 999px; transition: all .18s ease;
}
.filter-btn:hover { color: var(--stu-accent-deep); border-color: rgba(184, 111, 92, .4); }
.filter-btn.active { color: #fff; background: var(--stu-accent); border-color: var(--stu-accent); font-weight: 600; }

.timeline {
  list-style: none; margin: 0; padding: 0 6px 0 6px; display: flex; flex-direction: column; gap: 2px;
  max-height: 620px; overflow-y: auto;
}
.tl-item { position: relative; display: flex; gap: 12px; padding: 9px 0 9px 0; }
.tl-item::before {
  content: ''; position: absolute; left: 13px; top: 0; bottom: 0; width: 1px; background: var(--stu-line);
}
.tl-item:first-child::before { top: 14px; }
.tl-item:last-child::before { bottom: calc(100% - 20px); }
.tl-dot {
  position: relative; z-index: 1; flex-shrink: 0;
  width: 27px; height: 27px; border-radius: 50%; font-style: normal;
  display: flex; align-items: center; justify-content: center;
  font-size: 11.5px; font-weight: 700; color: var(--stu-accent-deep);
  background: #fffdf9; border: 1px solid rgba(184, 111, 92, .3);
}
.tl-body { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 3px; }
.tl-top { display: flex; align-items: baseline; gap: 8px; }
.tl-label {
  font-size: 10.5px; font-weight: 700; color: var(--stu-accent-deep);
  background: var(--stu-accent-soft); border-radius: 6px; padding: 1px 7px;
}
.tl-time { font-size: 11px; color: var(--stu-ink-mute); }
.tl-title { margin: 0; font-size: 13px; font-weight: 600; line-height: 1.55; color: var(--stu-ink); }
.tl-detail { margin: 0; font-size: 12px; line-height: 1.6; color: var(--stu-ink-soft); }
.tl-link { font-size: 11.5px; font-weight: 600; color: var(--stu-accent-deep); text-decoration: none; }
.tl-link:hover { text-decoration: underline; }
.tl-resolved .tl-dot { color: #4f7a52; border-color: rgba(79, 122, 82, .36); }
.more-btn {
  align-self: center; height: 32px; padding: 0 16px; font-family: inherit; font-size: 12.5px;
  cursor: pointer; color: var(--stu-accent-deep); background: rgba(255, 255, 255, .6);
  border: 1px solid var(--stu-line-strong); border-radius: 999px;
}

.mood-cards { display: grid; grid-template-columns: repeat(7, 1fr); gap: 6px; }
.mood-card {
  display: flex; flex-direction: column; align-items: center; gap: 3px;
  padding: 8px 4px; border-radius: 12px; cursor: pointer;
  border: 1px solid var(--stu-card-line); transition: transform .18s ease, box-shadow .18s ease;
}
.mood-card:hover { transform: translateY(-2px); box-shadow: var(--stu-shadow-soft); }
.mood-card.selected { border-color: var(--stu-accent); box-shadow: 0 0 0 3px rgba(184, 111, 92, .12); }
.mood-weekday { font-size: 10px; color: var(--stu-ink-soft); }
.mood-daynum { font-size: 15px; font-weight: 700; color: var(--stu-ink); }
.mood-img { width: 26px; height: 26px; object-fit: contain; }
.mood-note { font-size: 9.5px; color: var(--stu-ink-mute); text-align: center; line-height: 1.3; }
.mood-editor { display: flex; flex-direction: column; gap: 10px; }
.mood-picker { display: flex; gap: 8px; flex-wrap: wrap; }
.mood-btn {
  width: 38px; height: 38px; padding: 4px; cursor: pointer;
  border: 1px solid var(--stu-line-strong); border-radius: 12px; background: rgba(255, 255, 255, .6);
  display: flex; align-items: center; justify-content: center; transition: all .18s ease;
}
.mood-btn img { width: 28px; height: 28px; object-fit: contain; }
.mood-btn:hover { transform: translateY(-2px); border-color: rgba(184, 111, 92, .45); }
.mood-btn.active { border-color: var(--stu-accent); background: var(--stu-accent-soft); }
.note-row { display: flex; gap: 8px; }
.note-row input {
  flex: 1; min-width: 0; height: 38px; padding: 0 12px; font-family: inherit; font-size: 12.5px;
  color: var(--stu-ink); background: rgba(255, 255, 255, .6);
  border: 1px solid var(--stu-line-strong); border-radius: 11px;
}
.note-row input:focus { outline: none; border-color: var(--stu-accent); box-shadow: 0 0 0 3px var(--stu-accent-soft); }
.note-row button {
  height: 38px; padding: 0 16px; font-family: inherit; font-size: 12.5px; font-weight: 600;
  cursor: pointer; color: #f7f1e7; background: var(--stu-ink); border: none; border-radius: 11px;
}
.mood-hint { margin: 0; font-size: 11px; color: var(--stu-ink-mute); }

.bars { display: flex; align-items: flex-end; gap: 8px; height: 130px; }
.bar-col { flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: flex-end; height: 100%; gap: 4px; }
.bar-val { font-size: 11px; font-weight: 700; color: var(--stu-accent-deep); }
.bar { width: 100%; max-width: 26px; border-radius: 7px 7px 0 0;
  background: linear-gradient(180deg, var(--stu-accent), var(--stu-gold)); }
.bar-date { font-size: 10.5px; color: var(--stu-ink-mute); }

.empty-tip { margin: 0; font-size: 12.5px; line-height: 1.7; color: var(--stu-ink-mute); }

@media (max-width: 1200px) {
  .archive-grid { grid-template-columns: 1fr; }
  .timeline-card { grid-column: 1; grid-row: auto; max-height: none; }
  .timeline { max-height: none; overflow: visible; }
  .page-hero { flex-direction: column; align-items: flex-start; }
}
</style>
