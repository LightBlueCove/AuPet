<script setup lang="ts">
/**
 * 我的问题：探究的起点。
 * 数据来自真表 inquiry_questions（提问 / 猜想 / 状态 / 关联课程），
 * 证据计数由后端按「提问以来的对话、小试、编程提交」实时聚合。
 */
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { studentApi } from '../../api/student'

interface QuestionCard {
  id: number
  question: string
  guess: string
  status: string
  statusLabel: string
  courseId: number
  courseTitle: string
  createdAt: string
  resolvedAt: string
  verifyScore: number | null
  evidence: { chat: number; quiz: number; programming: number }
}

const router = useRouter()
const loading = ref(true)
const saving = ref(false)
const errorText = ref('')
const questions = ref<QuestionCard[]>([])
const counts = ref<Record<string, number>>({ open: 0, resolved: 0, parked: 0 })
const courses = ref<any[]>([])

const form = ref({ question: '', guess: '', courseId: 0 })

const columns = [
  { key: 'open', title: '还在想', hint: '还没想通的，先留着' },
  { key: 'resolved', title: '已解决', hint: '验证过、想明白了' },
  { key: 'parked', title: '先放着', hint: '暂时搁一搁，回头再看' },
]

const grouped = computed(() => {
  const map: Record<string, QuestionCard[]> = { open: [], resolved: [], parked: [] }
  questions.value.forEach(q => {
    (map[q.status] || map.open).push(q)
  })
  return map
})

const evidenceText = (q: QuestionCard) => {
  const parts: string[] = []
  if (q.evidence.chat) parts.push(`对话 ${q.evidence.chat} 条`)
  if (q.evidence.quiz) parts.push(`小试 ${q.evidence.quiz} 次`)
  if (q.evidence.programming) parts.push(`编程 ${q.evidence.programming} 次`)
  return parts.length ? parts.join(' · ') : '还没有记录'
}

const loadQuestions = async () => {
  loading.value = true
  errorText.value = ''
  try {
    const data: any = await studentApi.getQuestions()
    questions.value = data?.questions || []
    counts.value = data?.counts || { open: 0, resolved: 0, parked: 0 }
  } catch (e) {
    errorText.value = '问题列表加载失败，请稍后重试'
  } finally {
    loading.value = false
  }
}

const loadCourses = async () => {
  try {
    const gradeData: any = await studentApi.getGrade()
    const grade = gradeData?.grade || 'upper_primary'
    const list: any = await studentApi.getAICourses(grade)
    courses.value = Array.isArray(list) ? list : []
    if (!form.value.courseId && courses.value.length) form.value.courseId = courses.value[0].id
  } catch (e) { /* 课程表取不到时仍可只在问题里写清楚 */ }
}

const submitQuestion = async () => {
  const question = form.value.question.trim()
  if (question.length < 6) {
    errorText.value = '问题写清楚一点：至少 6 个字'
    return
  }
  saving.value = true
  errorText.value = ''
  try {
    const res: any = await studentApi.createQuestion({
      question, guess: form.value.guess.trim(), courseId: form.value.courseId || undefined,
    })
    if (res?.success) {
      form.value.question = ''
      form.value.guess = ''
      await loadQuestions()
    } else {
      errorText.value = res?.message || '保存失败'
    }
  } catch (e: any) {
    errorText.value = e?.response?.data?.message || '保存失败，请稍后重试'
  } finally {
    saving.value = false
  }
}

const setStatus = async (q: QuestionCard, status: string) => {
  if (q.status === status) return
  try {
    const res: any = await studentApi.updateQuestion(q.id, { status })
    if (res?.question) {
      const idx = questions.value.findIndex(x => x.id === q.id)
      if (idx >= 0) questions.value[idx] = res.question
      counts.value = counts.value || {}
      await loadQuestions()
    }
  } catch (e) {
    errorText.value = '状态没保存成功，请再试一次'
  }
}

const goStudy = (q: QuestionCard) => {
  router.push({ path: '/student/ai-learning', query: { q: String(q.id) } })
}

// ===== 「我明白了」→ 1–2 题验证小测，成绩与解决状态一起落库 =====
const verify = ref<{
  open: boolean; questionId: number; title: string; loading: boolean
  items: any[]; answers: number[]; result: any; message: string
}>({ open: false, questionId: 0, title: '', loading: false, items: [], answers: [], result: null, message: '' })

const openVerify = async (q: QuestionCard) => {
  verify.value = { open: true, questionId: q.id, title: q.question, loading: true,
    items: [], answers: [], result: null, message: '' }
  try {
    const data: any = await studentApi.verifyQuestion(q.id, {})
    if (data?.questions?.length) {
      verify.value.items = data.questions
      verify.value.answers = data.questions.map(() => -1)
    } else {
      verify.value.message = data?.message || '验证小测暂时生成不出题目'
    }
  } catch (e: any) {
    verify.value.message = e?.response?.data?.message || '验证小测暂时打不开，请稍后再试'
  } finally {
    verify.value.loading = false
  }
}

const pick = (qi: number, oi: number) => {
  const next = [...verify.value.answers]
  next[qi] = oi
  verify.value.answers = next
}

const canSubmitVerify = computed(() =>
  verify.value.items.length > 0 && verify.value.answers.every(a => a >= 0))

const submitVerify = async () => {
  if (!canSubmitVerify.value) return
  verify.value.loading = true
  try {
    const data: any = await studentApi.verifyQuestion(verify.value.questionId, {
      questions: verify.value.items, answers: verify.value.answers,
    })
    verify.value.result = data
    if (data?.question) {
      const idx = questions.value.findIndex(x => x.id === data.question.id)
      if (idx >= 0) questions.value[idx] = data.question
      counts.value = counts.value || {}
    }
    await loadQuestions()
  } catch (e: any) {
    verify.value.message = e?.response?.data?.message || '提交失败，请稍后再试'
  } finally {
    verify.value.loading = false
  }
}

const closeVerify = () => { verify.value.open = false }

onMounted(async () => {
  await Promise.all([loadQuestions(), loadCourses()])
})
</script>

<template>
  <div class="questions-page">
    <header class="page-hero">
      <div>
        <p class="eyebrow">提出问题 · 作出猜想</p>
        <h2>我的问题</h2>
        <p class="hero-sub">
          探究从这里开始：把你没想通的那句话记下来，可以顺手写下「我猜…」。
          想明白了就在问题卡上点「我明白了」，做一次 1–2 题的小验证，成绩和你标的状态会一起留在档案里。
        </p>
      </div>
      <div class="hero-stats">
        <div><strong>{{ counts.open || 0 }}</strong><span>还在想</span></div>
        <div><strong>{{ counts.resolved || 0 }}</strong><span>已解决</span></div>
        <div><strong>{{ counts.parked || 0 }}</strong><span>先放着</span></div>
      </div>
    </header>

    <section class="new-card">
      <div class="new-head">
        <h3>写下一条新问题</h3>
        <span class="new-hint">一句话就行，最好带个问号</span>
      </div>
      <input v-model="form.question" class="line-input" maxlength="200"
             placeholder="例如：为什么 AI 认不出画反的猫？" @keyup.enter="submitQuestion" />
      <input v-model="form.guess" class="line-input guess-input" maxlength="200"
             placeholder="我猜…（可空，想到什么写什么）" />
      <div class="new-foot">
        <label class="course-pick">
          <span>挂到课程</span>
          <select v-model.number="form.courseId">
            <option :value="0">暂不关联</option>
            <option v-for="c in courses" :key="c.id" :value="c.id">{{ c.title }}</option>
          </select>
        </label>
        <span v-if="errorText" class="err">{{ errorText }}</span>
        <button class="primary-btn" :disabled="saving || !form.question.trim()" @click="submitQuestion">
          {{ saving ? '保存中…' : '存成问题卡' }}
        </button>
      </div>
    </section>

    <div v-if="loading" class="empty-tip">正在读取你的问题…</div>

    <div v-else class="board">
      <section v-for="col in columns" :key="col.key" class="board-col">
        <div class="col-head">
          <h3>{{ col.title }}<em>{{ grouped[col.key].length }}</em></h3>
          <span>{{ col.hint }}</span>
        </div>
        <article v-for="q in grouped[col.key]" :key="q.id" class="q-card" :class="'is-' + q.status">
          <div class="q-top">
            <span class="q-status">{{ q.statusLabel }}</span>
            <span v-if="q.courseTitle" class="q-course" :title="q.courseTitle">{{ q.courseTitle }}</span>
            <span class="q-time">{{ q.createdAt.slice(5) }}</span>
          </div>
          <p class="q-text">{{ q.question }}</p>
          <p v-if="q.guess" class="q-guess">💭 {{ q.guess }}</p>
          <p class="q-evidence">📎 {{ evidenceText(q) }}<template v-if="q.verifyScore !== null && q.verifyScore !== undefined"> · 验证 {{ q.verifyScore }} 分</template></p>
          <div class="q-actions">
            <button class="ghost-btn" @click="goStudy(q)">继续查</button>
            <button v-if="q.status !== 'resolved'" class="ghost-btn" @click="setStatus(q, 'resolved')">已解决</button>
            <button v-if="q.status !== 'open'" class="ghost-btn" @click="setStatus(q, 'open')">还在想</button>
            <button v-if="q.status !== 'parked'" class="ghost-btn" @click="setStatus(q, 'parked')">先放着</button>
            <button class="primary-btn small" @click="openVerify(q)">我明白了</button>
          </div>
        </article>
        <p v-if="!grouped[col.key].length" class="col-empty">这一栏还空着。</p>
      </section>
    </div>

    <!-- 验证小测：说「我明白了」之后自动出 1–2 题，交卷即写库 -->
    <div v-if="verify.open" class="verify-mask" @click.self="closeVerify">
      <div class="verify-box">
        <div class="verify-head">
          <h3>{{ verify.result ? '验证结果' : '用 1–2 道小题验证一下' }}</h3>
          <button class="close-btn" @click="closeVerify">关闭</button>
        </div>
        <p class="verify-q">{{ verify.title }}</p>

        <div v-if="verify.loading" class="verify-tip">正在准备题目…</div>
        <p v-else-if="verify.message" class="verify-tip err">{{ verify.message }}</p>

        <template v-if="!verify.result && verify.items.length">
          <div v-for="(item, qi) in verify.items" :key="qi" class="verify-item">
            <p class="verify-ask">{{ qi + 1 }}. {{ item.question }}</p>
            <button v-for="(opt, oi) in item.options" :key="oi" class="verify-opt"
                    :class="{ picked: verify.answers[qi] === oi }" @click="pick(Number(qi), Number(oi))">
              {{ String.fromCharCode(65 + Number(oi)) }}. {{ opt }}
            </button>
          </div>
        </template>

        <div v-if="verify.result" class="verify-result">
          <p class="score-line">
            <strong>{{ verify.result.score }}</strong> 分
            <span>（{{ verify.result.correct }}/{{ verify.result.total }} 题）</span>
          </p>
          <ul class="verify-detail">
            <li v-for="(d, i) in verify.result.details" :key="i">
              <span :class="d.isCorrect ? 'ok' : 'no'">{{ d.isCorrect ? '√' : '×' }}</span>
              {{ d.question }}
              <em v-if="!d.isCorrect">正确答案：{{ String.fromCharCode(65 + Number(d.correctAnswer)) }} · {{ d.explanation }}</em>
            </li>
          </ul>
          <p class="verify-note">
            {{ verify.result.score >= 60
              ? '这次验证通过了，问题已标为「已解决」，成绩也写进了学习记录。'
              : '这次没到 60 分，问题先留在原状态；可以回去再看一遍资料再验证。' }}
          </p>
        </div>

        <div class="verify-foot">
          <button v-if="!verify.result" class="primary-btn"
                  :disabled="!canSubmitVerify || verify.loading" @click="submitVerify">交卷</button>
          <button v-else class="primary-btn" @click="closeVerify">知道了</button>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.questions-page { display: flex; flex-direction: column; gap: 16px; padding: 4px; color: var(--stu-ink); }
.page-hero, .new-card, .board-col {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  border-radius: 20px;
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}
.page-hero { display: flex; align-items: center; justify-content: space-between; gap: 24px; padding: 22px 26px; }
.eyebrow { font-size: 11.5px; letter-spacing: .6px; text-transform: uppercase; color: var(--stu-ink-mute); font-weight: 600; margin: 0; }
.page-hero h2 { font-size: 22px; margin: 6px 0 8px; font-weight: 700; }
.hero-sub { margin: 0; font-size: 13.5px; line-height: 1.7; color: var(--stu-ink-soft); max-width: 70ch; }
.hero-stats { display: flex; gap: 10px; flex-shrink: 0; }
.hero-stats div {
  min-width: 82px; text-align: center; padding: 12px 10px;
  background: rgba(255, 255, 255, .58); border: 1px solid var(--stu-card-line); border-radius: 16px;
}
.hero-stats strong { display: block; font-size: 22px; color: var(--stu-accent-deep); font-weight: 700; }
.hero-stats span { font-size: 11px; color: var(--stu-ink-mute); }

.new-card { padding: 18px 22px 20px; display: flex; flex-direction: column; gap: 10px; }
.new-head { display: flex; align-items: baseline; gap: 12px; }
.new-head h3 { margin: 0; font-size: 15px; font-weight: 700; display: flex; align-items: center; gap: 9px; }
.new-head h3::before { content: ''; width: 4px; height: 15px; border-radius: 3px; background: linear-gradient(180deg, var(--stu-accent), var(--stu-gold)); }
.new-hint { font-size: 11.5px; color: var(--stu-ink-mute); }
.line-input {
  width: 100%; height: 44px; padding: 0 14px; font-size: 13.5px; font-family: inherit;
  color: var(--stu-ink); background: rgba(255, 255, 255, .6);
  border: 1px solid var(--stu-line-strong); border-radius: 12px;
}
.line-input:focus { outline: none; border-color: var(--stu-accent); box-shadow: 0 0 0 3px var(--stu-accent-soft); }
.guess-input { background: rgba(255, 255, 255, .45); }
.new-foot { display: flex; align-items: center; gap: 14px; }
.course-pick { display: flex; align-items: center; gap: 8px; font-size: 12.5px; color: var(--stu-ink-soft); }
.course-pick select {
  height: 36px; padding: 0 10px; font-family: inherit; font-size: 12.5px;
  color: var(--stu-ink); background: rgba(255, 255, 255, .7);
  border: 1px solid var(--stu-line-strong); border-radius: 10px; max-width: 260px;
}
.new-foot .err { font-size: 12px; color: #b3402f; }
.primary-btn {
  margin-left: auto; height: 38px; padding: 0 20px; border: none; border-radius: 999px;
  background: var(--stu-ink); color: #f7f1e7; font-size: 13px; font-weight: 600;
  font-family: inherit; cursor: pointer; transition: transform .2s ease, box-shadow .2s ease;
}
.primary-btn:hover:not(:disabled) { transform: translateY(-1px); box-shadow: 0 14px 26px -18px rgba(60, 45, 32, .5); }
.primary-btn:disabled { opacity: .45; cursor: not-allowed; }
.primary-btn.small { height: 32px; padding: 0 14px; font-size: 12.5px; margin-left: 0; }

.board { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; align-items: start; }
.board-col { padding: 18px; display: flex; flex-direction: column; gap: 12px; min-height: 220px; }
.col-head { display: flex; flex-direction: column; gap: 3px; padding-bottom: 10px; border-bottom: 1px solid var(--stu-line); }
.col-head h3 { margin: 0; font-size: 14.5px; font-weight: 700; display: flex; align-items: center; gap: 7px; }
.col-head em {
  font-style: normal; font-size: 11px; font-weight: 700; color: var(--stu-accent-deep);
  background: var(--stu-accent-soft); border-radius: 999px; padding: 1px 8px;
}
.col-head span { font-size: 11.5px; color: var(--stu-ink-mute); }
.col-empty { margin: 0; font-size: 12px; color: var(--stu-ink-mute); }

.q-card {
  background: rgba(255, 255, 255, .6); border: 1px solid var(--stu-card-line);
  border-radius: 16px; padding: 14px; display: flex; flex-direction: column; gap: 8px;
  box-shadow: var(--stu-shadow-soft);
}
.q-card.is-resolved { background: rgba(184, 111, 92, .07); }
.q-top { display: flex; align-items: center; gap: 8px; font-size: 11px; }
.q-status {
  flex-shrink: 0; font-weight: 600; color: var(--stu-accent-deep);
  background: var(--stu-accent-soft); border-radius: 6px; padding: 2px 8px;
}
.q-course {
  flex: 1; min-width: 0; color: var(--stu-ink-mute); overflow: hidden;
  text-overflow: ellipsis; white-space: nowrap;
}
.q-time { flex-shrink: 0; color: var(--stu-ink-mute); }
.q-text { margin: 0; font-size: 14px; font-weight: 600; line-height: 1.55; color: var(--stu-ink); }
.q-guess {
  margin: 0; font-size: 12.5px; line-height: 1.6; color: var(--stu-ink-soft);
  background: rgba(28, 42, 34, .045); border-radius: 10px; padding: 7px 10px;
}
.q-evidence { margin: 0; font-size: 11.5px; color: var(--stu-ink-mute); }
.q-actions { display: flex; flex-wrap: wrap; gap: 6px; padding-top: 2px; }
.ghost-btn {
  height: 28px; padding: 0 11px; font-size: 12px; font-family: inherit; cursor: pointer;
  color: var(--stu-ink-soft); background: transparent;
  border: 1px solid var(--stu-line-strong); border-radius: 999px; transition: all .18s ease;
}
.ghost-btn:hover { color: var(--stu-accent-deep); border-color: rgba(184, 111, 92, .45); background: var(--stu-accent-soft); }

.empty-tip {
  background: var(--stu-card); border: 1px solid var(--stu-card-line); border-radius: 18px;
  padding: 22px; font-size: 13px; color: var(--stu-ink-mute);
}

/* ---------- 验证小测 ---------- */
.verify-mask {
  position: fixed; inset: 0; z-index: 2000; display: flex; align-items: center; justify-content: center;
  background: rgba(28, 42, 34, .38); backdrop-filter: blur(4px); padding: 24px;
}
.verify-box {
  width: min(620px, 92vw); max-height: 86vh; overflow-y: auto; padding: 22px 24px;
  background: rgba(255, 252, 246, .97); border: 1px solid var(--stu-card-line);
  border-radius: 22px; box-shadow: 0 40px 80px -46px rgba(28, 42, 34, .5);
  display: flex; flex-direction: column; gap: 12px;
}
.verify-head { display: flex; align-items: center; justify-content: space-between; }
.verify-head h3 { margin: 0; font-size: 16px; font-weight: 700; }
.close-btn {
  border: none; background: transparent; font-family: inherit; font-size: 12.5px;
  color: var(--stu-ink-mute); cursor: pointer;
}
.verify-q { margin: 0; font-size: 13px; color: var(--stu-ink-soft); background: rgba(184, 111, 92, .08); padding: 9px 12px; border-radius: 10px; }
.verify-tip { margin: 0; font-size: 12.5px; color: var(--stu-ink-mute); }
.verify-tip.err { color: #b3402f; }
.verify-item { display: flex; flex-direction: column; gap: 7px; }
.verify-ask { margin: 0; font-size: 13.5px; font-weight: 600; line-height: 1.6; }
.verify-opt {
  text-align: left; padding: 9px 12px; font-size: 13px; font-family: inherit; cursor: pointer;
  color: var(--stu-ink); background: rgba(255, 255, 255, .7);
  border: 1px solid var(--stu-line-strong); border-radius: 11px; transition: all .18s ease;
}
.verify-opt:hover { border-color: rgba(184, 111, 92, .45); }
.verify-opt.picked { border-color: var(--stu-accent); background: var(--stu-accent-soft); color: var(--stu-accent-deep); font-weight: 600; }
.verify-result { display: flex; flex-direction: column; gap: 10px; }
.score-line { margin: 0; font-size: 14px; color: var(--stu-ink); }
.score-line strong { font-size: 26px; color: var(--stu-accent-deep); margin-right: 4px; }
.score-line span { font-size: 12px; color: var(--stu-ink-mute); }
.verify-detail { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 8px; }
.verify-detail li { font-size: 12.5px; line-height: 1.6; color: var(--stu-ink-soft); }
.verify-detail .ok { color: #4f7a52; font-weight: 700; margin-right: 6px; }
.verify-detail .no { color: #b3402f; font-weight: 700; margin-right: 6px; }
.verify-detail em { display: block; font-style: normal; font-size: 11.5px; color: var(--stu-ink-mute); }
.verify-note { margin: 0; font-size: 12.5px; line-height: 1.6; color: var(--stu-ink-soft); }
.verify-foot { display: flex; justify-content: flex-end; }
.verify-foot .primary-btn { margin-left: 0; }

@media (max-width: 1180px) {
  .board { grid-template-columns: 1fr; }
  .page-hero { flex-direction: column; align-items: flex-start; }
}
</style>
