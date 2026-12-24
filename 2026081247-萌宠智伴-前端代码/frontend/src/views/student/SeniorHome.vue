<script setup lang="ts">
import { computed } from 'vue'
import { useUserStore } from '../../stores/user'

interface ClassPet { id: number; studentName: string; petName: string; points: number; level: string; progress: number }
const props = defineProps<{ classPets: ClassPet[] }>()
const userStore = useUserStore()
const progress = computed(() => Math.min(100, userStore.completedTasks || 0))
const today = new Intl.DateTimeFormat('zh-CN', { month: 'long', day: 'numeric', weekday: 'short' }).format(new Date())
</script>

<template>
  <section class="senior-home">
    <div class="senior-hero">
      <div>
        <p class="eyebrow">{{ today }} · {{ userStore.grade || '高中阶段' }}</p>
        <h2>你好，{{ userStore.studentInfo.name }}</h2>
        <p class="subtitle">保持节奏，今天也向你的目标前进一点。</p>
      </div>
      <div class="goal-card">
        <span>本周学习完成度</span>
        <strong>{{ progress }}%</strong>
        <div class="track"><i :style="{ width: progress + '%' }"></i></div>
      </div>
    </div>

    <div class="stat-grid">
      <article><span>宠物经验</span><strong>{{ userStore.userPoints }}</strong><small>答对题目、完成任务都能积累</small></article>
      <article><span>班级排名</span><strong>#{{ userStore.rank || '--' }}</strong><small>专注自己的进步</small></article>
      <article><span>完成任务</span><strong>{{ userStore.completedTasks || 0 }}</strong><small>每个完成都值得记录</small></article>
    </div>

    <div class="content-grid">
      <article class="plan-card">
        <div class="section-title"><div><span>今日计划</span><h3>把大目标拆成现在能做的事</h3></div><router-link to="/student/tasks">查看计划 →</router-link></div>
        <div class="plan-row"><b>01</b><div><strong>完成今日学习任务</strong><p>按优先级推进，完成后及时记录。</p></div><span>进行中</span></div>
        <div class="plan-row"><b>02</b><div><strong>与 AI 学习伙伴复盘</strong><p>梳理难点，形成自己的理解。</p></div><router-link to="/student/ai-learning">开始</router-link></div>
      </article>
      <article class="companion-card">
        <p>成长伙伴</p><h3>{{ userStore.petInfo.name || '学习伙伴' }}</h3>
        <span>陪你记录每一次专注与突破</span>
        <router-link to="/student/ai-companion">去聊一聊</router-link>
      </article>
    </div>

    <section class="peers">
      <div class="section-title"><div><span>班级动态</span><h3>同伴的学习进度</h3></div></div>
      <div class="peer-grid"><article v-for="peer in props.classPets.slice(0, 4)" :key="peer.id"><strong>{{ peer.studentName }}</strong><span>{{ peer.petName }} · {{ peer.points }} 经验</span><div class="mini-track"><i :style="{ width: peer.progress + '%' }"></i></div></article></div>
    </section>
  </section>
</template>

<style scoped>
.senior-home { color: var(--stu-ink); max-width: 1280px; margin: 0 auto; padding: 4px; }
.senior-hero {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  color: var(--stu-ink);
  border-radius: 20px;
  padding: 30px 34px;
  display: flex; justify-content: space-between; align-items: center; gap: 24px;
  position: relative; overflow: hidden;
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}
.senior-hero::after {
  content: ''; position: absolute; top: -50%; right: -10%; width: 300px; height: 300px;
  background: radial-gradient(circle, rgba(246, 158, 118, 0.28), transparent 70%);
  border-radius: 50%;
}
.eyebrow { color: var(--stu-accent-deep); font-size: 12.5px; margin-bottom: 8px; letter-spacing: 0.4px; font-weight: 600; }
.senior-hero h2 { font-size: 27px; margin: 0 0 8px; font-weight: 700; color: var(--stu-ink); }
.subtitle { color: var(--stu-ink-soft); margin: 0; font-size: 14px; line-height: 1.6; }
.goal-card {
  min-width: 220px;
  background: rgba(255, 255, 255, 0.55);
  border: 1px solid var(--stu-card-line);
  border-radius: 16px; padding: 18px;
  backdrop-filter: blur(8px);
  position: relative; z-index: 1;
}
.goal-card span, .goal-card strong { display: block; }
.goal-card span { color: var(--stu-ink-soft); font-size: 12.5px; }
.goal-card strong { font-size: 30px; margin: 6px 0; color: var(--stu-accent-deep); font-weight: 700; }
.track, .mini-track { background: rgba(28, 42, 34, 0.08); height: 6px; border-radius: 999px; overflow: hidden; }
.track i, .mini-track i { display: block; height: 100%; background: linear-gradient(90deg, var(--stu-accent), var(--stu-gold)); border-radius: inherit; }
.stat-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 16px; margin: 16px 0; }
.stat-grid article, .plan-card, .peers {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  border-radius: 18px;
  padding: 20px 22px;
  box-shadow: var(--stu-shadow-soft), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}
.stat-grid span, .stat-grid small { display: block; color: var(--stu-ink-soft); font-size: 12.5px; }
.stat-grid span { text-transform: uppercase; letter-spacing: 0.4px; font-size: 11.5px; }
.stat-grid strong { display: block; font-size: 28px; margin: 10px 0 4px; color: var(--stu-ink); font-weight: 700; }
.content-grid { display: grid; grid-template-columns: 2fr 1fr; gap: 16px; }
.section-title { display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px; }
.section-title span { font-size: 11.5px; color: var(--stu-ink-mute); text-transform: uppercase; letter-spacing: 0.5px; }
.section-title h3 { margin: 4px 0 0; font-size: 17.5px; color: var(--stu-ink); font-weight: 700; }
.section-title a, .plan-row > a { color: var(--stu-accent-deep); text-decoration: none; font-size: 13px; font-weight: 600; transition: color 0.2s; }
.section-title a:hover, .plan-row > a:hover { color: var(--stu-accent); }
.plan-row { display: flex; gap: 14px; align-items: center; border-top: 1px solid var(--stu-line); padding: 14px 0; }
.plan-row b { color: var(--stu-gold); font-size: 17px; font-weight: 700; }
.plan-row div { flex: 1; }
.plan-row strong { font-size: 14px; color: var(--stu-ink); }
.plan-row p { color: var(--stu-ink-soft); font-size: 12.5px; margin: 4px 0 0; }
.plan-row > span {
  color: var(--stu-accent-deep);
  background: var(--stu-accent-soft);
  padding: 4px 11px; border-radius: 999px; font-size: 12px; font-weight: 600;
  border: 1px solid rgba(184, 111, 92, 0.2);
}
.companion-card {
  background: linear-gradient(150deg, rgba(63, 112, 143, 0.16), rgba(63, 112, 143, 0.08));
  border: 1px solid rgba(63, 112, 143, 0.2);
  border-radius: 18px; padding: 22px;
  display: flex; flex-direction: column; align-items: flex-start; color: var(--stu-ink);
  box-shadow: var(--stu-shadow-soft);
}
.companion-card p { color: var(--stu-ink-soft); margin: 0; font-size: 12.5px; }
.companion-card h3 { margin: 10px 0 6px; color: var(--stu-blue); font-size: 20px; font-weight: 700; }
.companion-card span { color: var(--stu-ink-soft); font-size: 13px; line-height: 1.7; }
.companion-card a { margin-top: auto; padding-top: 24px; color: var(--stu-blue); text-decoration: none; font-weight: 600; transition: color 0.2s; }
.companion-card a:hover { color: var(--stu-ink); }
.peers { margin-top: 16px; }
.peer-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; }
.peer-grid article {
  background: rgba(255, 255, 255, 0.52);
  padding: 14px; border-radius: 14px;
  border: 1px solid var(--stu-card-line);
  transition: all 0.2s;
}
.peer-grid article:hover { border-color: rgba(184, 111, 92, 0.3); box-shadow: var(--stu-shadow-soft); transform: translateY(-2px); }
.peer-grid strong, .peer-grid span { display: block; }
.peer-grid strong { color: var(--stu-ink); }
.peer-grid span { font-size: 12px; color: var(--stu-ink-soft); margin: 5px 0 10px; }
.mini-track { background: rgba(28, 42, 34, 0.08); }
@media (max-width: 800px) { .senior-hero, .content-grid { grid-template-columns: 1fr; display: grid; } .stat-grid, .peer-grid { grid-template-columns: 1fr 1fr; } }
</style>
