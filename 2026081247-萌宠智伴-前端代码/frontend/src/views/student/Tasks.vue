<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { studentApi } from '../../api/student'

interface Task { id: number; title: string; teacher: string; deadline: string; points: number }

const tasks = ref<Task[]>([])
const summary = ref<any>({})
const roadmap = ref<any[]>([])
const nextNode = ref<any>(null)
const weakTopics = ref<any[]>([])

const today = new Intl.DateTimeFormat('zh-CN', { month: 'long', day: 'numeric', weekday: 'long' }).format(new Date())
const progressPercent = computed(() => Number(summary.value?.progressPercent || 0))

const statusText = (status: string) =>
  status === 'mastered' ? '已点亮' : status === 'learning' ? '学习中' : '未开始'

onMounted(async () => {
  // 计划 = 学习路径推导出的「下一步」+ 老师发布的任务，两个请求并行、各自降级
  const [taskData, path] = await Promise.all([
    studentApi.getTasks().catch(() => null),
    studentApi.getLearningPath().catch(() => null),
  ])

  if (taskData) {
    const daily = Array.isArray((taskData as any).dailyTasks) ? (taskData as any).dailyTasks : []
    const weekly = Array.isArray((taskData as any).weeklyTasks) ? (taskData as any).weeklyTasks : []
    tasks.value = [...daily, ...weekly].map((t: any) => ({
      id: t.id,
      title: t.title || '未命名任务',
      teacher: t.teacher || '老师',
      deadline: t.deadline || '',
      points: Number(t.points) || 0,
    }))
  }

  if (path) {
    summary.value = (path as any).summary || {}
    roadmap.value = (path as any).roadmap || []
    nextNode.value = (path as any).nextNode || null
    weakTopics.value = (path as any).weakTopics || []
  }
})
</script>

<template>
<div class="plan-page">
  <!-- 探究计划：由真实学习记录推导出的「下一步」 -->
  <header class="plan-hero">
    <div class="hero-main">
      <p class="eyebrow">{{ today }} · 学习计划</p>
      <h2 v-if="nextNode">下一步：{{ nextNode.title }}</h2>
      <h2 v-else>今天的探究，从一节课开始</h2>
      <p class="hero-sub" v-if="nextNode">
        {{ nextNode.reason || nextNode.hint || '按课程顺序往下走，学完做一次小试就能点亮它。' }}
      </p>
      <p class="hero-sub" v-else>还没有学习记录，先去 AI 研习台选一节感兴趣的课。</p>
      <div class="hero-actions">
        <router-link class="btn-primary" to="/student/ai-learning">去 AI 研习台 →</router-link>
        <router-link class="btn-ghost" to="/student/growth-diary">看成长记录</router-link>
      </div>
    </div>
    <div class="hero-ring">
      <strong>{{ progressPercent }}%</strong>
      <span>本学段已点亮 {{ summary.masteredCount || 0 }}/{{ summary.courseTotal || 0 }}</span>
    </div>
  </header>

  <div class="plan-grid">
    <!-- 探究路线：全部是本学段真实课程与真实进度 -->
    <section class="card roadmap-card">
      <div class="card-head">
        <div><p class="eyebrow">探究路线</p><h3>本学段课程进度</h3></div>
        <span class="count-chip">学习 {{ summary.learningCount || 0 }} · 未开始 {{ summary.todoCount || 0 }}</span>
      </div>
      <ul v-if="roadmap.length" class="roadmap-list">
        <li v-for="n in roadmap" :key="n.id" :class="n.status">
          <span class="status-dot"></span>
          <div class="node-main">
            <strong>{{ n.title }}</strong>
            <span>{{ n.hint || (n.status === 'todo' ? '还没开始，等你来点亮。' : '') }}</span>
          </div>
          <div class="node-side">
            <span v-if="n.selfRatedHard" class="tag-hard">偏难 ★{{ n.selfRatingStars }}</span>
            <span class="status-text">{{ statusText(n.status) }}</span>
          </div>
        </li>
      </ul>
      <p v-else class="empty-tip">学习路线还在生成中，稍后再来看看。</p>
    </section>

    <div class="side-col">
      <!-- 需要复习：来自小测未满分与难度自评 -->
      <section v-if="weakTopics.length" class="card review-card">
        <div class="card-head">
          <div><p class="eyebrow">先补扎实</p><h3>需要复习</h3></div>
        </div>
        <ul class="review-list">
          <li v-for="w in weakTopics" :key="w.topic">
            <span class="review-topic">{{ w.topic }}</span>
            <span class="review-meta">{{ w.fromRating ? '你标过偏难' : '最高 ' + (w.bestScore || 0) + ' 分' }}</span>
          </li>
        </ul>
      </section>

      <!-- 老师布置的任务：只读展示真实任务名、经验与截止时间，不伪造完成状态 -->
      <section class="card teacher-card">
        <div class="card-head">
          <div><p class="eyebrow">老师布置</p><h3>任务清单</h3></div>
          <span class="count-chip">{{ tasks.length }} 项</span>
        </div>
        <ul v-if="tasks.length" class="task-list">
          <li v-for="(t, i) in tasks" :key="t.id">
            <span class="task-no">{{ i + 1 }}</span>
            <div class="task-main">
              <strong>{{ t.title }}</strong>
              <span>{{ t.teacher }}<template v-if="t.deadline"> · 截止 {{ t.deadline }}</template></span>
            </div>
            <span class="task-points">+{{ t.points }}</span>
          </li>
        </ul>
        <p v-else class="empty-tip">老师还没有布置任务。</p>
        <p class="readonly-note">任务由老师在教师端发布，这里只读展示，完成情况以老师登记为准。</p>
      </section>
    </div>
  </div>
</div>
</template>

<style scoped>
.plan-page { display: flex; flex-direction: column; gap: 16px; padding: 4px; color: var(--stu-ink); max-width: 1320px; margin: 0 auto; }

.plan-hero, .card {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  border-radius: 20px;
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}
.eyebrow { font-size: 11.5px; letter-spacing: .6px; text-transform: uppercase; color: var(--stu-ink-mute); font-weight: 600; margin: 0; }

.plan-hero { display: flex; align-items: center; justify-content: space-between; gap: 24px; padding: 24px 28px; position: relative; overflow: hidden; }
.plan-hero::after {
  content: ''; position: absolute; top: -60%; right: -6%; width: 280px; height: 280px; border-radius: 50%;
  background: radial-gradient(circle, rgba(246, 158, 118, 0.24), transparent 70%);
}
.hero-main { position: relative; z-index: 1; }
.hero-main h2 { font-size: 23px; margin: 6px 0 8px; font-weight: 700; color: var(--stu-ink); }
.hero-sub { margin: 0; font-size: 13.5px; line-height: 1.7; color: var(--stu-ink-soft); max-width: 62ch; }
.hero-actions { display: flex; gap: 10px; margin-top: 16px; }
.btn-primary, .btn-ghost { text-decoration: none; font-size: 13.5px; font-weight: 600; padding: 10px 20px; border-radius: 999px; transition: all .2s; }
.btn-primary { background: var(--stu-accent); color: #fff; box-shadow: 0 10px 22px -12px rgba(152, 82, 63, .8); }
.btn-primary:hover { background: var(--stu-accent-deep); }
.btn-ghost { background: rgba(255, 255, 255, .6); color: var(--stu-accent-deep); border: 1px solid var(--stu-card-line); }
.btn-ghost:hover { border-color: rgba(184, 111, 92, .32); }
.hero-ring {
  position: relative; z-index: 1; min-width: 132px; text-align: center; padding: 16px 14px;
  background: rgba(255, 255, 255, .58); border: 1px solid var(--stu-card-line); border-radius: 18px;
}
.hero-ring strong { display: block; font-size: 28px; color: var(--stu-accent-deep); font-weight: 700; }
.hero-ring span { font-size: 11.5px; color: var(--stu-ink-mute); }

.plan-grid { display: grid; grid-template-columns: minmax(0, 1.5fr) minmax(0, 1fr); gap: 16px; align-items: start; }
.card { padding: 20px 22px; }
.card-head { display: flex; align-items: center; justify-content: space-between; gap: 12px; margin-bottom: 14px; }
.card-head h3 { margin: 4px 0 0; font-size: 16px; font-weight: 700; color: var(--stu-ink); }
.count-chip {
  flex-shrink: 0; font-size: 11.5px; font-weight: 600; color: var(--stu-ink-soft);
  background: rgba(255, 255, 255, .58); border: 1px solid var(--stu-card-line);
  padding: 5px 11px; border-radius: 999px;
}

.roadmap-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; max-height: 560px; overflow-y: auto; }
.roadmap-list li {
  display: flex; align-items: flex-start; gap: 11px;
  padding: 11px 12px; border-radius: 13px;
  border-top: 1px solid var(--stu-line);
}
.roadmap-list li:first-child { border-top: none; }
.roadmap-list li.learning { background: rgba(184, 111, 92, .08); }
.status-dot {
  flex-shrink: 0; width: 9px; height: 9px; border-radius: 50%; margin-top: 6px;
  background: rgba(28, 42, 34, .16);
}
.roadmap-list li.mastered .status-dot { background: var(--stu-gold); }
.roadmap-list li.learning .status-dot { background: var(--stu-accent); }
.node-main { flex: 1; min-width: 0; }
.node-main strong { display: block; font-size: 13.5px; font-weight: 600; color: var(--stu-ink); line-height: 1.5; }
.node-main span { display: block; font-size: 11.5px; color: var(--stu-ink-mute); line-height: 1.6; margin-top: 2px; }
.node-side { flex-shrink: 0; display: flex; flex-direction: column; align-items: flex-end; gap: 5px; }
.status-text { font-size: 11.5px; font-weight: 600; color: var(--stu-ink-soft); }
.roadmap-list li.mastered .status-text { color: var(--stu-gold); }
.roadmap-list li.learning .status-text { color: var(--stu-accent-deep); }
.tag-hard {
  font-size: 10.5px; font-weight: 600; color: var(--stu-accent-deep);
  background: var(--stu-accent-soft); border-radius: 999px; padding: 2px 8px;
}

.side-col { display: flex; flex-direction: column; gap: 16px; }
.review-list, .task-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; }
.review-list li {
  display: flex; align-items: center; justify-content: space-between; gap: 10px;
  padding: 9px 0; border-top: 1px solid var(--stu-line); font-size: 13px;
}
.review-list li:first-child { border-top: none; }
.review-topic { color: var(--stu-ink); font-weight: 500; }
.review-meta { font-size: 11.5px; color: var(--stu-accent-deep); flex-shrink: 0; }

.task-list li {
  display: flex; align-items: center; gap: 10px;
  padding: 10px 0; border-top: 1px solid var(--stu-line);
}
.task-list li:first-child { border-top: none; }
.task-no {
  flex-shrink: 0; width: 19px; height: 19px; border-radius: 50%;
  display: flex; align-items: center; justify-content: center;
  font-size: 10.5px; font-weight: 700;
  background: var(--stu-accent-soft); color: var(--stu-accent-deep);
}
.task-main { flex: 1; min-width: 0; }
.task-main strong { display: block; font-size: 13px; font-weight: 600; color: var(--stu-ink); line-height: 1.5; }
.task-main span { display: block; font-size: 11.5px; color: var(--stu-ink-mute); margin-top: 2px; }
.task-points { flex-shrink: 0; font-size: 12px; font-weight: 700; color: var(--stu-gold); }
.empty-tip { margin: 0; font-size: 12.5px; color: var(--stu-ink-mute); line-height: 1.7; }
.readonly-note {
  margin: 12px 0 0; padding-top: 10px; border-top: 1px dashed var(--stu-line-strong);
  font-size: 11.5px; color: var(--stu-ink-mute); line-height: 1.65;
}

@media (max-width: 1100px) {
  .plan-grid { grid-template-columns: 1fr; }
}
@media (max-width: 800px) {
  .plan-hero { flex-direction: column; align-items: flex-start; }
  .hero-ring { min-width: 0; width: 100%; display: flex; align-items: baseline; justify-content: center; gap: 12px; }
}
</style>
