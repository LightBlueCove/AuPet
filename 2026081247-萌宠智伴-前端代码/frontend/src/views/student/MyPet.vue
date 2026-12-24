<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { useUserStore } from '../../stores/user'
import { studentApi } from '../../api/student'
import { DEFAULT_PET_IMAGE, DEFAULT_STUDENT_AVATAR, setImageFallback } from '../../utils/images'

const router = useRouter()
const userStore = useUserStore()

const pet = ref({
  name: '',
  type: DEFAULT_PET_IMAGE,
  level: '',
  exp: 0,
  maxExp: 0,
  adoptDate: '',
})

// 成长来源：由后端在同一请求里汇总，不再单独拉整条学习路径
const growth = ref({ masteredCount: 0, streakDays: 0, quizBest: 0, bookMade: 0 })

const expPercent = computed(() => {
  if (!pet.value.maxExp) return 0
  return Math.min(100, (pet.value.exp / pet.value.maxExp) * 100)
})
const expToNext = computed(() => Math.max(0, pet.value.maxExp - pet.value.exp))
const maxed = computed(() => pet.value.maxExp > 0 && expToNext.value === 0)

// 等级由低到高：这里只用来定位「上一级 / 下一级」，升级门槛仍以后端给的 maxExp 为准
const LEVEL_ORDER = ['C', 'B', 'A', 'S']
const levelIndex = computed(() => {
  const i = LEVEL_ORDER.indexOf(pet.value.level)
  return i < 0 ? 0 : i
})
const nextLevel = computed(() => LEVEL_ORDER[levelIndex.value + 1] || '')

// 领养日到今天的陪伴天数；日期不合法时不显示，避免出现负数
const daysTogether = computed(() => {
  if (!pet.value.adoptDate) return 0
  const start = new Date(pet.value.adoptDate.replace(/-/g, '/'))
  if (Number.isNaN(start.getTime())) return 0
  return Math.max(1, Math.floor((Date.now() - start.getTime()) / 86400000) + 1)
})

const levelSteps = computed(() =>
  LEVEL_ORDER.map((level, i) => ({
    level,
    state: i < levelIndex.value ? 'done' : i === levelIndex.value ? 'now' : 'todo',
    word: i < levelIndex.value ? '已走过' : i === levelIndex.value ? (maxed.value ? '已达最高' : '现在在这里') : '待解锁',
  })),
)

const goToChat = () => { router.push('/student/ai-companion') }

onMounted(async () => {
  const data: any = await studentApi.getMyPet().catch(() => null)
  if (!data) return
  userStore.applyMyPet(data)
  if (data.pet) {
    const p = data.pet
    pet.value = {
      name: p.name ?? '',
      type: p.type || DEFAULT_PET_IMAGE,
      level: p.level ?? '',
      exp: p.exp ?? 0,
      maxExp: p.maxExp ?? 0,
      adoptDate: p.adoptDate ?? '',
    }
  }
  if (data.growth) growth.value = { ...growth.value, ...data.growth }
})
</script>

<template>
<div class="my-pet">
  <div class="content-wrapper">
    <!-- 主区：左边是宠物本体，右边是唯一的经验进度 + 它的档案 + 主操作 -->
    <section class="stage-card">
      <header class="stage-head">
        <h2 class="pet-name">{{ pet.name }}</h2>
        <span class="level-chip">{{ pet.level }} 级</span>
      </header>

      <div class="stage">
        <div class="stage-glow" aria-hidden="true"></div>
        <div class="pet-frame">
          <span class="lv-badge">{{ pet.level }}</span>
          <img class="pet-sprite" :src="pet.type" alt="pet" @error="setImageFallback($event, DEFAULT_PET_IMAGE)" />
        </div>
      </div>

      <div class="pet-info">
        <div class="info-exp">
          <p class="info-kicker">成长经验</p>
          <p class="info-num"><strong>{{ pet.exp }}</strong><span>/ {{ pet.maxExp }}</span></p>
          <div class="exp-track"><div class="exp-fill" :style="{ width: expPercent + '%' }"></div></div>
          <p class="exp-hint" v-if="maxed">经验已满，已达最高等级</p>
          <p class="exp-hint" v-else>还差 <strong>{{ expToNext }}</strong> 经验升到 {{ nextLevel }} 级</p>
        </div>

        <dl class="facts">
          <div class="fact">
            <dt>领养日期</dt>
            <dd>{{ pet.adoptDate }}</dd>
          </div>
          <div class="fact">
            <dt>已经相伴</dt>
            <dd>{{ daysTogether }} <i>天</i></dd>
          </div>
        </dl>

        <button class="chat-btn" @click="goToChat">
          和 {{ pet.name }} 聊聊天<i class="chat-arrow" aria-hidden="true">→</i>
        </button>
      </div>
    </section>

    <!-- 侧栏：主人身份 / 成长来源 / 等级之路，合成一张档案卡，避免右侧留大块空白 -->
    <aside class="side">
      <div class="profile-card">
        <div class="owner-head">
          <img class="avatar" :src="userStore.studentInfo.avatar" alt="avatar"
               @error="setImageFallback($event, DEFAULT_STUDENT_AVATAR)" />
          <div class="owner-text">
            <span class="owner-name">{{ userStore.studentInfo.name }}</span>
            <span class="owner-class">{{ userStore.studentInfo.class }}</span>
          </div>
        </div>
        <div class="owner-stats">
          <div class="stat">
            <strong>{{ userStore.completedTasks }}<i>%</i></strong>
            <span>任务完成率</span>
          </div>
          <div class="stat">
            <strong>{{ userStore.rank }}</strong>
            <span>班级排名</span>
          </div>
        </div>

        <section class="sec sec-source">
          <p class="sec-label">它的成长，来自你学的每一课</p>
          <div class="tiles">
            <div class="tile"><strong>{{ growth.masteredCount }}</strong><span>点亮课程</span></div>
            <div class="tile"><strong>{{ growth.streakDays }}<i>天</i></strong><span>连续学习</span></div>
            <div class="tile"><strong>{{ growth.quizBest }}<i>分</i></strong><span>小试最高</span></div>
            <div class="tile"><strong>{{ growth.bookMade }}<i>本</i></strong><span>做的绘本</span></div>
          </div>
          <p class="sec-note">以上数字由你的学习记录自动汇总</p>
        </section>

        <section class="sec sec-ladder">
          <p class="sec-label">等级之路</p>
          <ol class="ladder">
            <li v-for="s in levelSteps" :key="s.level" :class="s.state">
              <span class="ladder-dot" aria-hidden="true"></span>
              <span class="ladder-lv">{{ s.level }} 级</span>
              <span class="ladder-word">{{ s.word }}</span>
            </li>
          </ol>
        </section>
      </div>
    </aside>
  </div>
</div>
</template>

<style scoped>
.my-pet {
  /* 顶部栏 68 + 内容区上下 padding 18×2：撑满首屏，不产生整页滚动 */
  height: calc(100vh - var(--header-height) - 36px);
  min-height: 560px;
  padding: 4px;
}
.content-wrapper {
  display: grid; grid-template-columns: minmax(0, 1fr) 348px; gap: 16px;
  height: 100%; align-items: stretch;
}

/* ---------- 通用卡片：沿用低饱和毛玻璃变量 ---------- */
.stage-card, .profile-card {
  background: var(--stu-card);
  border: 1px solid var(--stu-card-line);
  border-radius: 24px;
  box-shadow: var(--stu-shadow), inset 0 1px 0 var(--stu-card-highlight);
  backdrop-filter: blur(24px) saturate(150%);
  -webkit-backdrop-filter: blur(24px) saturate(150%);
}

/* ---------- 主舞台：左侧宠物、右侧信息，横向铺满，避免大片空白 ---------- */
.stage-card {
  display: grid;
  grid-template-columns: minmax(0, 1.02fr) minmax(300px, 0.92fr);
  grid-template-rows: auto minmax(0, 1fr);
  gap: 0 30px;
  overflow: hidden;
  padding: 22px 26px;
}
.stage-head { grid-column: 1 / -1; grid-row: 1; display: flex; align-items: center; gap: 12px; min-width: 0; }
.pet-name {
  font-size: 22px; font-weight: 700; color: var(--stu-ink);
  letter-spacing: 0.01em; white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}
.level-chip {
  flex-shrink: 0;
  padding: 4px 13px; border-radius: 999px;
  background: var(--stu-accent-soft); border: 1px solid rgba(184, 111, 92, 0.24);
  color: var(--stu-accent-deep); font-size: 12.5px; font-weight: 700;
}

.stage {
  grid-column: 1; grid-row: 2;
  position: relative; min-height: 0; min-width: 0;
  display: flex; align-items: center; justify-content: center;
  padding: 16px 0;
}
.stage-glow {
  position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%);
  width: min(96%, 560px); aspect-ratio: 1 / 1; border-radius: 50%;
  background: radial-gradient(circle, rgba(246, 196, 84, 0.3) 0%, rgba(246, 158, 118, 0.14) 48%, rgba(255, 255, 255, 0) 72%);
}
.pet-frame { position: relative; z-index: 1; display: flex; }
.pet-sprite {
  /* 宠物素材是白底 JPG：用白色圆角相纸把它收成一张「写真」，不留生硬方框 */
  width: clamp(220px, 26vw, 460px); height: auto; max-height: 54vh; object-fit: contain;
  padding: 16px; background: #fff;
  border-radius: 30px;
  box-shadow: 0 30px 60px -42px rgba(60, 45, 32, 0.55), 0 0 0 1px rgba(255, 255, 255, 0.9);
}
.lv-badge {
  position: absolute; z-index: 2; right: -10px; top: -10px;
  display: inline-flex; align-items: center; justify-content: center;
  min-width: 40px; padding: 5px 12px; border-radius: 999px;
  background: var(--stu-ink); color: #f7f1e7;
  font-size: 12.5px; font-weight: 700; letter-spacing: 0.02em;
  box-shadow: 0 12px 24px -14px rgba(60, 45, 32, 0.7);
}

/* ---------- 右侧信息列：经验（全页唯一一处数字）+ 档案 + 主操作 ---------- */
.pet-info {
  grid-column: 2; grid-row: 2;
  display: flex; flex-direction: column; justify-content: center; gap: 26px;
  min-width: 0; padding-left: 30px;
  border-left: 1px solid var(--stu-line);
}
.info-kicker {
  font-size: 11px; font-weight: 700; letter-spacing: 0.16em; color: var(--stu-ink-mute);
}
.info-num {
  display: flex; align-items: baseline; gap: 8px; margin: 10px 0 16px;
  font-variant-numeric: tabular-nums;
}
.info-num strong { font-size: 46px; line-height: 1; font-weight: 700; color: var(--stu-accent-deep); }
.info-num span { font-size: 14.5px; font-weight: 600; color: var(--stu-ink-mute); }
.exp-track {
  height: 12px; border-radius: 999px; overflow: hidden;
  background: rgba(28, 42, 34, 0.08);
  box-shadow: inset 0 1px 3px rgba(60, 45, 32, 0.08);
}
.exp-fill {
  height: 100%; border-radius: 999px;
  background: linear-gradient(90deg, var(--stu-accent) 0%, var(--stu-gold) 100%);
  transition: width 0.6s ease;
}
.exp-hint { margin-top: 10px; font-size: 12.5px; color: var(--stu-ink-soft); }
.exp-hint strong { font-size: 14px; font-weight: 700; color: var(--stu-accent-deep); font-variant-numeric: tabular-nums; }

.facts { display: flex; gap: 12px; margin: 0; }
.fact {
  flex: 1; min-width: 0;
  padding: 15px 16px; border-radius: 18px;
  background: rgba(255, 255, 255, 0.5);
  border: 1px solid var(--stu-line);
}
.fact dt { font-size: 11.5px; color: var(--stu-ink-mute); }
.fact dd {
  margin: 6px 0 0; font-size: 16px; font-weight: 700; color: var(--stu-ink);
  font-variant-numeric: tabular-nums;
}
.fact dd i { font-size: 12px; font-style: normal; font-weight: 600; color: var(--stu-ink-mute); margin-left: 3px; }

/* 主操作：加高加宽、做成一颗饱满的胶囊，不做横贯整列的细长条 */
.chat-btn {
  align-self: flex-start;
  display: inline-flex; align-items: center; justify-content: center; gap: 10px;
  height: 56px; padding: 0 40px;
  background: var(--stu-accent); color: #fff; border: none; border-radius: 999px;
  font-size: 15.5px; font-weight: 600; font-family: inherit; cursor: pointer;
  box-shadow: 0 20px 38px -22px rgba(152, 82, 63, 0.85);
  transition: background 0.22s ease, transform 0.22s ease, box-shadow 0.22s ease;
}
.chat-btn:hover {
  background: var(--stu-accent-deep); transform: translateY(-2px);
  box-shadow: 0 26px 44px -22px rgba(152, 82, 63, 0.9);
}
.chat-btn:focus-visible {
  outline: none;
  box-shadow: 0 0 0 2px rgba(255, 253, 249, 1), 0 0 0 4px rgba(184, 111, 92, 0.55);
}
.chat-arrow { font-style: normal; transition: transform 0.22s ease; }
.chat-btn:hover .chat-arrow { transform: translateX(4px); }

/* ---------- 侧栏 ---------- */
.side { display: flex; min-height: 0; }
.profile-card {
  flex: 1; display: flex; flex-direction: column; justify-content: space-between; min-height: 0;
  padding: 22px;
}
.owner-head { display: flex; align-items: center; gap: 13px; }
.avatar {
  width: 56px; height: 56px; border-radius: 50%; object-fit: cover; flex-shrink: 0;
  border: 2px solid rgba(184, 111, 92, 0.28);
  box-shadow: var(--stu-shadow-soft);
}
.owner-text { display: flex; flex-direction: column; gap: 4px; min-width: 0; }
.owner-name {
  font-size: 17px; font-weight: 700; color: var(--stu-ink);
  white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}
.owner-class { font-size: 12.5px; color: var(--stu-ink-mute); }
.owner-stats {
  display: grid; grid-template-columns: 1fr 1fr;
  margin-top: 16px; padding-top: 14px; border-top: 1px solid var(--stu-line);
}
.owner-stats .stat { display: flex; flex-direction: column; gap: 4px; }
.owner-stats .stat + .stat { padding-left: 16px; border-left: 1px solid var(--stu-line); }
.owner-stats strong {
  font-size: 24px; font-weight: 700; color: var(--stu-accent-deep); line-height: 1.1;
  font-variant-numeric: tabular-nums;
}
.owner-stats strong i { font-size: 13px; font-style: normal; font-weight: 600; margin-left: 1px; }
.owner-stats span { font-size: 12px; color: var(--stu-ink-mute); }

/* 档案卡内的分区：细线分隔，成长来源吃掉多余高度，等级之路保持紧凑 */
.sec { display: flex; flex-direction: column; min-height: 0; margin-top: 18px; padding-top: 16px; border-top: 1px solid var(--stu-line); }
.sec-source { flex: 1 1 auto; max-height: 400px; }
.sec-ladder { flex: 0 0 auto; }
.sec-label {
  display: flex; align-items: center; gap: 8px; margin-bottom: 12px;
  font-size: 12.5px; font-weight: 700; color: var(--stu-ink);
}
.sec-label::before {
  content: ''; flex-shrink: 0; width: 3px; height: 12px; border-radius: 3px;
  background: linear-gradient(180deg, var(--stu-accent), var(--stu-gold));
}
.tiles { flex: 1; display: grid; grid-template-columns: 1fr 1fr; grid-auto-rows: minmax(88px, 1fr); gap: 10px; }
.tile {
  display: flex; flex-direction: column; justify-content: center; gap: 5px;
  padding: 12px 14px; border-radius: 16px;
  background: rgba(255, 255, 255, 0.5);
  border: 1px solid var(--stu-line);
}
.tile strong {
  font-size: 26px; font-weight: 700; color: var(--stu-accent-deep); line-height: 1.05;
  font-variant-numeric: tabular-nums;
}
.tile strong i {
  font-size: 12px; font-style: normal; font-weight: 600;
  margin-left: 3px; color: var(--stu-ink-mute);
}
.tile span { font-size: 12px; color: var(--stu-ink-mute); }
.sec-note { margin-top: 10px; font-size: 11.5px; line-height: 1.6; color: var(--stu-ink-mute); }

.ladder { display: flex; flex-direction: column; gap: 8px; margin: 0; padding: 0; list-style: none; }
.ladder li {
  display: flex; align-items: center; gap: 10px;
  min-height: 52px; padding: 0 14px; border-radius: 14px;
  background: rgba(255, 255, 255, 0.45); border: 1px solid var(--stu-line);
  font-size: 12.5px; color: var(--stu-ink-mute);
}
.ladder-dot {
  flex-shrink: 0; width: 7px; height: 7px; border-radius: 50%;
  border: 1px solid rgba(28, 42, 34, 0.22);
}
.ladder-lv { font-weight: 600; color: var(--stu-ink-soft); font-variant-numeric: tabular-nums; }
.ladder-word { margin-left: auto; font-size: 11.5px; }
.ladder li.done .ladder-dot { background: var(--stu-accent); border-color: var(--stu-accent); }
.ladder li.now { background: var(--stu-accent-soft); border-color: rgba(184, 111, 92, 0.26); }
.ladder li.now .ladder-dot {
  background: var(--stu-accent-deep); border-color: var(--stu-accent-deep);
  box-shadow: 0 0 0 3px rgba(184, 111, 92, 0.18);
}
.ladder li.now .ladder-lv { color: var(--stu-accent-deep); font-weight: 700; }
.ladder li.now .ladder-word { color: var(--stu-accent-deep); font-weight: 700; }

/* ---------- 窄屏：主卡改为上下排布 ---------- */
@media (max-width: 1180px) {
  .my-pet { height: auto; min-height: 0; }
  .content-wrapper { grid-template-columns: 1fr; height: auto; }
  .stage-card { grid-template-columns: minmax(0, 1fr); grid-template-rows: auto auto auto; gap: 0; }
  .stage-head { grid-column: 1; grid-row: 1; }
  .stage { grid-column: 1; grid-row: 2; min-height: 340px; padding: 10px 0 4px; }
  .pet-info {
    grid-column: 1; grid-row: 3;
    padding: 20px 0 0; border-left: none; border-top: 1px solid var(--stu-line);
    justify-content: flex-start; gap: 18px;
  }
  .sec-source { flex: 0 0 auto; max-height: none; }
  .tiles { flex: 0 0 auto; }
  .ladder { gap: 10px; }
}
/* 屏幕不够高时不再强行撑满首屏：两栏按较高一侧排布并保持拉齐，页面自然滚动 */
@media (max-height: 900px) {
  .my-pet { height: auto; }
  .content-wrapper { height: auto; }
  .sec-source { flex: 0 0 auto; max-height: none; }
  .tiles { flex: 0 0 auto; }
}
@media (max-width: 760px) {
  .stage-card, .profile-card { padding: 18px 16px; }
  .stage-head { flex-wrap: wrap; row-gap: 8px; }
  .stage { min-height: 260px; }
  .pet-sprite { width: min(70vw, 260px); }
  .facts { flex-direction: column; gap: 10px; }
  .chat-btn { align-self: stretch; width: 100%; padding: 0 24px; }
}
</style>
