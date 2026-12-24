<template>
  <div class="dashboard">
    <section class="hero">
      <div class="hero-copy">
        <p class="hero-eyebrow">{{ todayLabel }} · 负责 {{ stats.classCount }} 个班</p>
        <h2>{{ greeting }}，{{ teacherName }}老师</h2>
        <p class="hero-sub">
          班里有 {{ stats.studentCount }} 名学生，{{ stats.activeTask }} 个任务正在进行；
          <template v-if="mood.focus">有 {{ mood.focus }} 名学生的情绪状态需要关注。</template>
          <template v-else>目前没有需要关注的异常情绪记录。</template>
        </p>
      </div>
      <div class="hero-side">
        <span class="hero-side-label">情绪状态良好</span>
        <b>{{ moodScore }}%</b>
        <span class="hero-side-note">{{ mood.good }} / {{ moodTotal }} 人</span>
      </div>
    </section>

    <div v-if="abnormalStudents.length" class="warning-strip">
      <el-icon><WarningFilled /></el-icon>
      <span>发现 {{ abnormalStudents.length }} 名学生情绪异常，请及时关注</span>
      <router-link to="/teacher/intervention">去干预管理</router-link>
    </div>

    <section class="stat-grid">
      <div class="stat-card">
        <div class="stat-icon purple"><el-icon><User /></el-icon></div>
        <div class="stat-info">
          <b>{{ stats.studentCount }}</b>
          <span>我的学生</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon violet"><el-icon><OfficeBuilding /></el-icon></div>
        <div class="stat-info">
          <b>{{ stats.classCount }}</b>
          <span>负责班级</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon orange"><el-icon><List /></el-icon></div>
        <div class="stat-info">
          <b>{{ stats.activeTask }}</b>
          <span>进行中任务</span>
        </div>
      </div>
      <div class="stat-card" :class="{ alert: stats.moodFocus > 0 }">
        <div class="stat-icon red"><el-icon><WarningFilled /></el-icon></div>
        <div class="stat-info">
          <b>{{ stats.moodFocus }}</b>
          <span>情绪需关注</span>
        </div>
      </div>
    </section>

    <div class="grid-two">
      <section class="card">
        <header class="card-head">
          <h3>班级情绪与近 7 天研习</h3>
          <span>数据来自学生档案与 learning_records</span>
        </header>
        <div class="mood-bars">
          <div v-for="m in moodRows" :key="m.key" class="mood-row">
            <span class="mood-label">{{ m.label }}</span>
            <div class="mood-track"><em :style="{ width: m.percent + '%', background: m.color }"></em></div>
            <span class="mood-value">{{ m.count }} 人</span>
          </div>
        </div>
        <p class="mini-title">近 7 天 AI 研习记录 <b>{{ weekTotal }}</b> 条</p>
        <div class="week-chart">
          <div v-for="d in weekTrend" :key="d.label" class="week-col">
            <span class="week-num">{{ d.value }}</span>
            <i class="week-bar" :style="{ height: barHeight(d.value) }"></i>
            <span class="week-label">{{ d.label }}</span>
          </div>
        </div>
        <p v-if="!weekTotal" class="card-empty">近 7 天还没有学生产生 AI 研习记录。</p>
      </section>

      <section class="card">
        <header class="card-head">
          <h3>经验与互动</h3>
          <span>累计 {{ pointsSummary.total }} 次变动</span>
        </header>
        <div class="points-row">
          <div><b class="add">+{{ pointsSummary.add }}</b><span>累计加经验</span></div>
          <div><b class="sub">-{{ pointsSummary.sub }}</b><span>累计扣经验</span></div>
          <div><b>{{ pointsSummary.total }}</b><span>变动条数</span></div>
        </div>
        <p class="mini-title">最近经验变动</p>
        <ul class="activity-list">
          <li v-for="(a, i) in recentActivities" :key="i">
            <span class="act-name">{{ a.name }}</span>
            <b :class="a.points > 0 ? 'add' : 'sub'">{{ a.points > 0 ? '+' : '' }}{{ a.points }}</b>
          </li>
        </ul>
        <p v-if="!recentActivities.length" class="card-empty">还没有经验变动记录。</p>
      </section>
    </div>

    <div class="grid-two">
      <section class="card">
        <header class="card-head"><h3>快捷入口</h3></header>
        <div class="quick-grid">
          <router-link v-for="q in quickItems" :key="q.path" :to="q.path" class="quick-item">
            <el-icon><component :is="q.icon" /></el-icon>
            <span>{{ q.name }}</span>
          </router-link>
        </div>
      </section>

      <section class="card">
        <header class="card-head">
          <h3>进行中的任务</h3>
          <span>{{ tasks.length }} 个</span>
        </header>
        <ul class="task-list">
          <li v-for="(t, i) in tasks" :key="i">
            <div class="task-main">
              <b>{{ t.name }}</b>
              <span>{{ t.className }} · 截止 {{ t.deadline || '未设置' }}</span>
            </div>
            <div class="task-rate">
              <div class="task-track"><em :style="{ width: t.completion + '%' }"></em></div>
              <span>{{ t.completion }}%</span>
            </div>
          </li>
        </ul>
        <p v-if="!tasks.length" class="card-empty">当前没有进行中的任务。</p>
      </section>
    </div>

    <div class="grid-two">
      <section class="card">
        <header class="card-head">
          <h3>班级概况</h3>
          <router-link to="/teacher/points">查看经验管理</router-link>
        </header>
        <ul class="class-list">
          <li v-for="c in classes" :key="c.id">
            <div class="class-info">
              <b>{{ c.name }}</b>
              <span>{{ c.studentCount }} 人 · 总经验 {{ c.totalPoints }}</span>
            </div>
            <div class="class-rate">
              <div class="task-track"><em :style="{ width: c.completion + '%' }"></em></div>
              <span>{{ c.completion }}%</span>
            </div>
          </li>
        </ul>
        <p v-if="!classes.length" class="card-empty">还没有负责的班级。</p>
      </section>

      <section class="card">
        <header class="card-head">
          <h3>最近研习动态</h3>
          <router-link to="/teacher/ai-board">AI 学习看板</router-link>
        </header>
        <ul class="activity-list">
          <li v-for="(a, i) in activities" :key="i">
            <span class="act-avatar">{{ (a.author || '学')[0] }}</span>
            <span class="act-name">{{ a.author }} {{ a.action }}</span>
            <span class="act-time">{{ a.time }}</span>
          </li>
        </ul>
        <p v-if="!activities.length" class="card-empty">还没有研习动态。</p>
      </section>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { useAppStore } from '../../stores/app'
import { teacherApi } from '../../api/teacher'
import {
  User, OfficeBuilding, List, WarningFilled, Coin,
  Connection, DataAnalysis, ChatDotSquare
} from '@element-plus/icons-vue'

const store = useAppStore()
const teacherName = computed(() => store.user?.name || store.user?.username || '老师')

const stats = reactive({ studentCount: 0, classCount: 0, activeTask: 0, moodFocus: 0 })
const mood = reactive({ good: 0, focus: 0, none: 0 })
const pointsSummary = reactive({ add: 0, sub: 0, total: 0 })
const abnormalStudents = reactive<any[]>([])
const weekTrend = ref<any[]>([])
const recentActivities = ref<any[]>([])
const tasks = ref<any[]>([])
const classes = ref<any[]>([])
const activities = ref<any[]>([])

const greeting = computed(() => {
  const hour = new Date().getHours()
  if (hour < 11) return '早上好'
  if (hour < 18) return '下午好'
  return '晚上好'
})

const todayLabel = computed(() => {
  const now = new Date()
  return `${now.getMonth() + 1} 月 ${now.getDate()} 日`
})

const moodTotal = computed(() => mood.good + mood.focus + mood.none)
const moodScore = computed(() => moodTotal.value ? Math.round((mood.good / moodTotal.value) * 100) : 0)

const moodRows = computed(() => {
  const total = moodTotal.value || 1
  return [
    { key: 'good', label: '状态良好', count: mood.good, color: '#8985cf' },
    { key: 'focus', label: '需要关注', count: mood.focus, color: '#f48d45' },
    { key: 'none', label: '未记录', count: mood.none, color: '#cfcbe8' },
  ].map(m => ({ ...m, percent: Math.round((m.count / total) * 100) }))
})

const weekTotal = computed(() => weekTrend.value.reduce((sum, d) => sum + (d.value || 0), 0))
const weekMax = computed(() => Math.max(1, ...weekTrend.value.map(d => d.value || 0)))
const barHeight = (value: number) => `${Math.round(6 + (value / weekMax.value) * 54)}px`

const quickItems = [
  { name: '经验管理', icon: Coin, path: '/teacher/points' },
  { name: '班级管理', icon: OfficeBuilding, path: '/teacher/classes' },
  { name: '干预管理', icon: WarningFilled, path: '/teacher/intervention' },
  { name: '角色网络', icon: Connection, path: '/teacher/role-network' },
  { name: 'AI 学习看板', icon: DataAnalysis, path: '/teacher/ai-board' },
  { name: '交流论坛', icon: ChatDotSquare, path: '/teacher/forum' },
]

const loadDashboard = async () => {
  try {
    const data: any = await teacherApi.getDashboard()
    if (data.stats) Object.assign(stats, data.stats)
    if (data.mood) Object.assign(mood, data.mood)
    if (data.pointsSummary) Object.assign(pointsSummary, data.pointsSummary)
    abnormalStudents.splice(0, abnormalStudents.length, ...(data.abnormalStudents || []))
    weekTrend.value = Array.isArray(data.weekTrend) ? data.weekTrend : []
    recentActivities.value = Array.isArray(data.recentActivities) ? data.recentActivities : []
    tasks.value = Array.isArray(data.tasks) ? data.tasks : []
    classes.value = Array.isArray(data.classes) ? data.classes : []
    activities.value = Array.isArray(data.activities) ? data.activities : []
  } catch (e) {
    // 接口失败时保持页面可用，全部展示空值
  }
}

onMounted(loadDashboard)
</script>

<style scoped>
.dashboard { display: flex; flex-direction: column; gap: 12px; }

.hero {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 24px;
  padding: 18px 24px;
  border-radius: 14px;
  background: linear-gradient(120deg, #8985cf 0%, #7773c2 55%, #6c66b8 100%);
  box-shadow: 0 10px 26px rgba(108, 102, 184, 0.24);
  color: #fff;
}
.hero-eyebrow { margin: 0 0 6px; font-size: 12px; letter-spacing: .08em; color: rgba(255,255,255,.78); }
.hero-copy h2 { margin: 0 0 6px; font-size: 21px; font-weight: 600; }
.hero-sub { margin: 0; font-size: 13px; color: rgba(255,255,255,.86); }
.hero-side {
  flex-shrink: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  padding: 10px 22px;
  border-radius: 12px;
  background: rgba(255,255,255,.16);
  border: 1px solid rgba(255,255,255,.28);
}
.hero-side-label { font-size: 12px; color: rgba(255,255,255,.82); }
.hero-side b { font-size: 24px; line-height: 1.3; }
.hero-side-note { font-size: 11px; color: rgba(255,255,255,.75); }

.warning-strip {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 10px 16px;
  border-radius: 10px;
  background: #fff6f2;
  border: 1px solid #ffd8c7;
  color: #b5572f;
  font-size: 13px;
}
.warning-strip a { margin-left: auto; color: #6c66b8; text-decoration: none; font-weight: 600; }
.warning-strip a:hover { text-decoration: underline; }

.stat-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; }
.stat-card {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  background: #fff;
  border: 1px solid #e8e0f0;
  border-radius: 12px;
}
.stat-card.alert { border-color: #ffd8c7; }
.stat-icon {
  width: 40px; height: 40px; border-radius: 10px;
  display: flex; align-items: center; justify-content: center;
  font-size: 18px; color: #fff;
}
.stat-icon.purple { background: linear-gradient(135deg, #acb6f3, #8985cf); }
.stat-icon.violet { background: linear-gradient(135deg, #c3bdf0, #8985cf); }
.stat-icon.orange { background: linear-gradient(135deg, #f4bb6e, #f48d45); }
.stat-icon.red { background: linear-gradient(135deg, #ff9d8a, #f4644d); }
.stat-info b { display: block; font-size: 22px; line-height: 1.2; color: #3f3a6b; }
.stat-info span { font-size: 12px; color: #8b87a8; }

.grid-two { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }

.card {
  background: #fff;
  border: 1px solid #e8e0f0;
  border-radius: 12px;
  padding: 14px 16px;
  min-width: 0;
}
.card-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 10px;
  margin-bottom: 12px;
}
.card-head h3 { margin: 0; font-size: 14px; font-weight: 600; color: #3f3a6b; }
.card-head span { font-size: 11.5px; color: #9a96b4; }
.card-head a { font-size: 12px; color: #6c66b8; text-decoration: none; }
.card-head a:hover { text-decoration: underline; }

.mood-row { display: flex; align-items: center; gap: 10px; margin-bottom: 8px; }
.mood-label { width: 62px; font-size: 12px; color: #6f6b93; }
.mood-track { flex: 1; height: 8px; border-radius: 999px; background: #f1eef8; overflow: hidden; }
.mood-track em { display: block; height: 100%; border-radius: 999px; transition: width .4s; }
.mood-value { width: 48px; text-align: right; font-size: 12px; color: #3f3a6b; }

.mini-title { margin: 14px 0 8px; font-size: 12px; color: #8b87a8; }
.mini-title b { color: #6c66b8; font-size: 14px; }

.week-chart { display: flex; align-items: flex-end; gap: 8px; height: 84px; padding: 0 2px; }
.week-col { flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: flex-end; gap: 4px; height: 100%; }
.week-num { font-size: 11px; color: #6f6b93; }
.week-bar { width: 62%; max-width: 26px; border-radius: 6px 6px 2px 2px; background: linear-gradient(180deg, #acb6f3, #8985cf); }
.week-label { font-size: 10.5px; color: #9a96b4; }

.points-row { display: flex; justify-content: space-between; gap: 12px; padding: 6px 0 10px; border-bottom: 1px dashed #ece7f6; }
.points-row div { display: flex; flex-direction: column; align-items: center; gap: 2px; }
.points-row b { font-size: 20px; color: #3f3a6b; }
.points-row b.add { color: #4a7f5e; }
.points-row b.sub { color: #b5572f; }
.points-row span { font-size: 11.5px; color: #9a96b4; }

.activity-list { list-style: none; margin: 0; padding: 0; max-height: 118px; overflow-y: auto; }
.activity-list li {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 5px 0;
  border-bottom: 1px solid #f4f1fa;
  font-size: 12.5px;
}
.activity-list li:last-child { border-bottom: none; }
.act-name { flex: 1; color: #4a4674; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.act-name b { font-weight: 600; }
.activity-list b.add { color: #4a7f5e; }
.activity-list b.sub { color: #b5572f; }
.act-avatar {
  width: 24px; height: 24px; border-radius: 50%;
  display: flex; align-items: center; justify-content: center;
  background: #f1eef8; color: #6c66b8; font-size: 12px; font-weight: 600;
}
.act-time { font-size: 11px; color: #a8a4c0; flex-shrink: 0; }

.quick-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; }
.quick-item {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px 12px;
  border-radius: 10px;
  background: #faf8ff;
  border: 1px solid #ece7f6;
  color: #4a4674;
  font-size: 12.5px;
  text-decoration: none;
  transition: all .2s;
}
.quick-item:hover { background: #f1eef8; border-color: #d8d1ee; color: #4c4780; }
.quick-item .el-icon { font-size: 17px; color: #8985cf; }

.task-list, .class-list { list-style: none; margin: 0; padding: 0; max-height: 168px; overflow-y: auto; }
.task-list li, .class-list li {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 8px 0;
  border-bottom: 1px solid #f4f1fa;
}
.task-list li:last-child, .class-list li:last-child { border-bottom: none; }
.task-main { flex: 1; min-width: 0; }
.task-main b { display: block; font-size: 13px; color: #3f3a6b; }
.task-main span { font-size: 11.5px; color: #9a96b4; }
.task-rate, .class-rate { display: flex; align-items: center; gap: 8px; width: 140px; flex-shrink: 0; }
.task-track { flex: 1; height: 6px; border-radius: 999px; background: #f1eef8; overflow: hidden; }
.task-track em { display: block; height: 100%; border-radius: 999px; background: linear-gradient(90deg, #acb6f3, #8985cf); }
.task-rate span, .class-rate span { width: 34px; text-align: right; font-size: 12px; color: #4a4674; }
.class-info { flex: 1; min-width: 0; }
.class-info b { display: block; font-size: 13px; color: #3f3a6b; }
.class-info span { font-size: 11.5px; color: #9a96b4; }

.card-empty { margin: 10px 0 0; font-size: 12px; color: #a8a4c0; }

@media (max-width: 1280px) {
  .hero { flex-direction: column; align-items: flex-start; }
  .hero-side { align-self: stretch; flex-direction: row; justify-content: space-between; gap: 12px; }
}
</style>
