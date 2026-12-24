<template>
  <div class="visual-page">
    <div class="header-banner">
      <div class="user-box">
        <div class="avatar-icon">
          <el-icon :size="40"><User /></el-icon>
        </div>
        <div>
          <div class="greeting">早上好</div>
          <div class="username">管理员</div>
        </div>
      </div>

      <div class="center-title">
        <div class="big-text">数据看板</div>
        <div class="subtitle">数据可视化分析平台</div>
      </div>

      <div class="wallet-box">
        <div class="stat-box">
          <div class="stat-label">总经验</div>
          <div class="stat-value">{{ totalScore.toLocaleString() }}</div>
        </div>
        <div class="stat-icon">
          <el-icon :size="28"><Coin /></el-icon>
        </div>
      </div>
    </div>

    <div class="dashboard-container">
      <div class="row">
        <el-card shadow="never" class="card card-violet">
          <template #header>
            <div class="card-title">论坛问题分布（日常 / 学科）</div>
          </template>
          <div ref="questionChartRef" class="chart-full"></div>
        </el-card>

        <el-card shadow="never" class="card card-purple">
          <template #header>
            <div class="card-title">AI 内容审核合规率 · 共 {{ reviewedCount }} 条审核</div>
          </template>
          <div ref="gaugeChartRef" class="chart-full"></div>
        </el-card>

        <el-card shadow="never" class="card card-lavender">
          <template #header>
            <div class="card-title">各班级近 30 天活跃率</div>
          </template>
          <div ref="radarChartRef" class="chart-full"></div>
        </el-card>
      </div>

      <div class="row">
        <el-card shadow="never" class="card card-indigo">
          <template #header>
            <div class="card-title">近 7 天学习记录分布（按类型）</div>
          </template>
          <div ref="progressChartRef" class="chart-full"></div>
        </el-card>

        <el-card shadow="never" class="card card-large card-blue heatmap-card">
          <template #header>
            <div class="card-title">近 30 天活跃时段分布（对话 + 学习记录）</div>
          </template>
          <div ref="heatmapAllChartRef" class="chart-heatmap"></div>
        </el-card>
      </div>

      <div class="row full-row">
        <el-card shadow="never" class="card score-card">
          <template #header>
            <div class="card-title" style="text-align: center; display: flex; align-items: center; justify-content: center; gap: 8px;">
              <img class="wavyline" src="/images/Admin_Icons/wavyline1.jpg" />
              <img class="wavyline" src="/images/Admin_Icons/wavyline1.jpg" />
              <span style="margin: 0 4px;">班风概览</span>
              <img class="wavyline" src="/images/Admin_Icons/wavyline1.jpg" />
              <img class="wavyline" src="/images/Admin_Icons/wavyline1.jpg" />
            </div>
          </template>
          <div class="score-grid">
            <div v-for="item in classScores" :key="item.class" class="score-item" :class="{ topScore: item.score === maxScore }">
              <div class="score-name">{{ item.class }}</div>
              <el-progress :percentage="maxScore ? Math.round(item.score / maxScore * 100) : 0" :color="getScoreColor(maxScore ? item.score / maxScore * 100 : 0)" :stroke-width="14" />
              <div class="score-num">{{ item.score }}经验</div>
            </div>
          </div>
        </el-card>
      </div>

      <div class="row">
        <el-card shadow="never" class="card card-sky">
          <template #header>
            <div class="card-title">经验总趋势（近 7 天净变化）</div>
          </template>
          <div ref="trendChartRef" class="chart-full"></div>
        </el-card>

        <el-card shadow="never" class="card card-orange-grad">
          <template #header>
            <div class="card-title">班级总经验排名</div>
          </template>
          <div ref="classRankChartRef" class="chart-full"></div>
        </el-card>
      </div>

      <div class="row full-row">
        <el-card shadow="never" class="card score-card rule-card">
          <template #header>
            <div class="card-title">经验加减规则（原「经验概览」并入本页）</div>
          </template>
          <div class="rule-grid">
            <div v-for="r in rules" :key="r.id" class="rule-item">
              <span class="rule-name">{{ r.name }}</span>
              <span class="rule-pts" :class="r.type === 'add' ? 'is-add' : 'is-cut'">
                {{ r.type === 'add' ? (r.points === 0 ? '按需加' : '+' + r.points) : '-' + r.points }}
              </span>
            </div>
            <p v-if="!rules.length" class="rule-empty">还没有配置经验规则。</p>
          </div>
        </el-card>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, nextTick, onUnmounted } from 'vue'
import * as echarts from 'echarts'
import { User, Coin } from '@element-plus/icons-vue'
import { adminApi } from '../../api/admin'

const totalScore = ref(0)

const trendChartRef = ref<HTMLElement | null>(null)
const questionChartRef = ref<HTMLElement | null>(null)
const classRankChartRef = ref<HTMLElement | null>(null)
const progressChartRef = ref<HTMLElement | null>(null)
const radarChartRef = ref<HTMLElement | null>(null)
const gaugeChartRef = ref<HTMLElement | null>(null)
const heatmapAllChartRef = ref<HTMLElement | null>(null)

let chartsInstance: echarts.ECharts[] = []

const classScores = ref<{ class: string; score: number }[]>([])

const questionDistribution = ref<Record<string, number>>({})
const behaviorCompliance = ref(0)
const reviewedCount = ref(0)
const classActivity = ref<{ name: string; value: number; students: number; active: number }[]>([])
const recordSeries = ref<{ days: string[]; series: { name: string; data: number[] }[] }>({ days: [], series: [] })
const activeHours = ref<{ hours: string[]; days: string[]; data: number[][] }>({ hours: [], days: [], data: [] })
const rules = ref<{ id: number; name: string; type: string; points: number }[]>([])
const trendData = ref<{ day: string; value: number }[]>([])
const classRankData = ref<{ class: string; points: number }[]>([])

const questionColorMap: Record<string, string> = {
  'daily': '#9575cd',
  'subject': '#f48d45',
}
const questionNameMap: Record<string, string> = {
  'daily': '日常问题',
  'subject': '学科问题',
}

const getScoreColor = (score: number) => {
  if (score >= 90) return '#7b1fa2'
  if (score >= 80) return '#ce93d8'
  return '#e1bee7'
}

const maxScore = computed(() => classScores.value.length ? Math.max(...classScores.value.map(s => s.score)) : 0)

const initCharts = () => {
  nextTick(() => {
    chartsInstance.forEach(chart => chart.dispose())
    chartsInstance = []
    initTrendChart()
    initQuestionChart()
    initClassRankChart()
    initDailyPostChart()
    initRadarChart()
    initGaugeChart()
    initHeatmapAllChart()
  })
}

const initTrendChart = () => {
  if (!trendChartRef.value) return
  const chart = echarts.init(trendChartRef.value)
  chartsInstance.push(chart)
  const hasData = trendData.value.some(d => d.value !== 0)
  chart.setOption({
    tooltip: { trigger: 'axis' },
    graphic: hasData ? [] : [{
      type: 'text', left: 'center', top: 'middle',
      style: { text: '近 7 天没有经验流水', fill: '#9a94b8', fontSize: 13 }
    }],
    grid: { left: 40, right: 20, bottom: 30, top: 20 },
    xAxis: { type: 'category', data: trendData.value.map(d => d.day), axisLine: { lineStyle: { color: '#8985cf' } }, axisLabel: { color: '#8985cf', fontSize: 10 } },
    yAxis: { type: 'value', axisLine: { lineStyle: { color: '#8985cf' } }, axisLabel: { color: '#8985cf' }, splitLine: { lineStyle: { color: 'rgba(137,133,207,0.2)' } } },
    series: [{ name: '经验净变化', type: 'line', smooth: true, data: trendData.value.map(d => d.value), lineStyle: { color: '#8985cf', width: 3 }, areaStyle: { color: 'rgba(137,133,207,0.2)' } }]
  })
}

const initQuestionChart = () => {
  if (!questionChartRef.value) return
  const chart = echarts.init(questionChartRef.value)
  chartsInstance.push(chart)
  const data = Object.entries(questionDistribution.value).map(([key, value]) => ({
    value: Number(value) || 0,
    name: questionNameMap[key] || key,
    itemStyle: { color: questionColorMap[key] || '#b9b2d8' }
  }))
  chart.setOption({
    tooltip: { trigger: 'item', formatter: '{b}: {c} 条 ({d}%)' },
    legend: { bottom: 0, textStyle: { color: '#5b5473', fontSize: 12 }, itemWidth: 10, itemHeight: 10 },
    series: [{
      type: 'pie', radius: ['40%', '64%'], center: ['50%', '44%'],
      label: { show: true, position: 'inside', fontSize: 12, fontWeight: 'bold', color: '#fff', formatter: '{d}%' },
      labelLine: { show: false },
      data: data.length ? data : [{ value: 1, name: '暂无帖子', itemStyle: { color: '#ded8ea' } }]
    }]
  })
}

const initClassRankChart = () => {
  if (!classRankChartRef.value) return
  const chart = echarts.init(classRankChartRef.value)
  chartsInstance.push(chart)
  chart.setOption({
    tooltip: { trigger: 'axis' },
    grid: { left: 40, right: 20, bottom: 60, top: 20 },
    xAxis: { type: 'category', data: classRankData.value.map(d => d.class), axisLine: { lineStyle: { color: '#8985cf' } }, axisLabel: { color: '#8985cf', fontSize: 9, rotate: 45 } },
    yAxis: { type: 'value', axisLine: { lineStyle: { color: '#8985cf' } }, axisLabel: { color: '#8985cf' }, splitLine: { lineStyle: { color: 'rgba(137,133,207,0.2)' } } },
    series: [{ type: 'bar', data: classRankData.value.map(d => d.points), itemStyle: { color: { type: 'linear', x: 0, y: 0, x2: 0, y2: 1, colorStops: [{offset: 0, color: '#8985cf'}, {offset: 1, color: '#DDE3EC'}] }, borderRadius: [4, 4, 0, 0] } }]
  })
}

const initDailyPostChart = () => {
  if (!progressChartRef.value) return
  const chart = echarts.init(progressChartRef.value)
  chartsInstance.push(chart)
  const palette = ['#f48d45', '#f4bb6e', '#acb6f3', '#8985cf', '#7c6ccc', '#5a52b8']
  const series = recordSeries.value.series.map((s, i) => ({
    name: s.name, type: 'bar', stack: 'total', data: s.data,
    itemStyle: { color: palette[i % palette.length] },
  }))
  chart.setOption({
    tooltip: { trigger: 'axis' },
    legend: { data: series.map(s => s.name), top: 0, textStyle: { fontSize: 11 } },
    grid: { left: 40, right: 20, bottom: 30, top: 28 },
    xAxis: { type: 'category', data: recordSeries.value.days, axisLine: { lineStyle: { color: '#5c6bc0' } }, axisLabel: { color: '#283593' } },
    yAxis: { type: 'value', axisLine: { lineStyle: { color: '#5c6bc0' } }, axisLabel: { color: '#283593' }, splitLine: { lineStyle: { color: 'rgba(92,107,192,0.2)' } } },
    series: series.length ? series : [{ name: '暂无记录', type: 'bar', data: [0, 0, 0, 0, 0, 0, 0], itemStyle: { color: '#c9c4e6' } }]
  })
}

const initRadarChart = () => {
  if (!radarChartRef.value) return
  const chart = echarts.init(radarChartRef.value)
  chartsInstance.push(chart)
  const items = classActivity.value.length
    ? classActivity.value
    : [{ name: '暂无班级数据', value: 0, students: 0, active: 0 }]
  chart.setOption({
    tooltip: { trigger: 'item' },
    radar: {
      radius: '72%', center: ['50%', '52%'],
      indicator: items.map(c => ({ name: c.name, max: 100 })),
      axisName: { color: '#1565c0', fontSize: 11 },
      splitLine: { lineStyle: { color: 'rgba(21,101,192,0.3)' } },
      splitArea: { areaStyle: { color: ['rgba(21,101,192,0.05)', 'rgba(21,101,192,0.1)'] } }
    },
    series: [{
      type: 'radar',
      data: [{
        value: items.map(c => c.value),
        name: '近 30 天活跃率(%)',
        areaStyle: { color: 'rgba(21,101,192,0.3)' },
        lineStyle: { color: '#1565c0', width: 2 },
      }]
    }]
  })
}

const initGaugeChart = () => {
  if (!gaugeChartRef.value) return
  const chart = echarts.init(gaugeChartRef.value)
  chartsInstance.push(chart)
  chart.setOption({
    series: [{
      type: 'gauge', startAngle: 180, endAngle: 0, min: 0, max: 100, radius: '95%', center: ['50%', '55%'],
      axisLine: { lineStyle: { width: 16, color: [[0.3, '#f48d45'], [0.7, '#f4bb6e'], [1, '#7c6ccc']] } },
      pointer: { length: '60%', width: 8, itemStyle: { color: '#8985cf' } },
      axisTick: { show: true, length: 8, lineStyle: { color: '#8985cf', width: 2 } },
      splitLine: { show: true, length: 12, lineStyle: { color: '#8985cf', width: 3 } },
      axisLabel: { show: true, distance: 15, color: '#8985cf', fontSize: 11, formatter: '{value}' },
      detail: { show: true, color: '#8985cf', fontSize: 28, fontWeight: 'bold', offsetCenter: [0, '75%'], formatter: '{value}%' },
      title: { show: true, offsetCenter: [0, '40%'], color: '#8985cf', fontSize: 14 },
      data: [{ value: behaviorCompliance.value || 0, name: reviewedCount.value ? 'AI 内容审核通过率' : '暂无审核记录' }]
    }]
  })
}

const initHeatmapAllChart = () => {
  if (!heatmapAllChartRef.value) return
  const chart = echarts.init(heatmapAllChartRef.value)
  chartsInstance.push(chart)
  const hours = activeHours.value.hours.length ? activeHours.value.hours
    : ['6时', '8时', '10时', '12时', '14时', '16时', '18时', '20时', '22时']
  const days = activeHours.value.days.length ? activeHours.value.days
    : ['周一', '周二', '周三', '周四', '周五', '周六', '周日']
  const data = activeHours.value.data
  const maxVal = Math.max(1, ...data.map((d: number[]) => d[2] || 0))
  chart.setOption({
    tooltip: { trigger: 'item', formatter: (p: any) => `${days[p.value[1]]} ${hours[p.value[0]]}：${p.value[2]} 条` },
    grid: { left: 50, right: 60, top: 20, bottom: 30 },
    xAxis: { type: 'category', data: hours, axisLine: { lineStyle: { color: '#0277bd' } }, axisLabel: { color: '#0277bd', fontSize: 11 } },
    yAxis: { type: 'category', data: days, axisLine: { lineStyle: { color: '#0277bd' } }, axisLabel: { color: '#0277bd', fontSize: 11 } },
    visualMap: { min: 0, max: maxVal, calculable: true, orient: 'vertical', right: 10, top: 'center', height: '70%', inRange: { color: ['#e3f2fd', '#64b5f6', '#1565c0'] }, textStyle: { color: '#0277bd', fontSize: 11 } },
    series: [{ type: 'heatmap', data: data as any, itemStyle: { borderRadius: 4, borderColor: '#fff' }, label: { show: true, color: '#fff', fontSize: 10 } }]
  })
}

const resizeCharts = () => chartsInstance.forEach(chart => chart.resize())

onMounted(async () => {
  try {
    const [dashRes, trendRes, pointsRes] = await Promise.all([
      adminApi.getDashboard(),
      adminApi.getPointTrend(),
      adminApi.getPointOverview().catch(() => null),
    ])
    if (dashRes) {
      totalScore.value = parseInt(String(dashRes.totalScore)) || 0
      if (Array.isArray(dashRes.classScores)) {
        classScores.value = dashRes.classScores.map((c: any) => ({
          class: c.class || c.className || '',
          score: Number(c.score) || 0
        }))
      }
      if (dashRes.questionDistribution) {
        questionDistribution.value = dashRes.questionDistribution
      }
      if (typeof dashRes.behaviorCompliance === 'number') {
        behaviorCompliance.value = dashRes.behaviorCompliance
      }
      reviewedCount.value = Number(dashRes.reviewedCount || 0)
      if (Array.isArray(dashRes.classActivity)) classActivity.value = dashRes.classActivity
      if (dashRes.recordSeries?.days) recordSeries.value = dashRes.recordSeries
      if (dashRes.activeHours?.hours) activeHours.value = dashRes.activeHours
    }
    if (trendRes) {
      if (Array.isArray(trendRes.trend)) {
        trendData.value = trendRes.trend.map((t: any) => ({
          day: t.day || '',
          value: Number(t.value) || 0
        }))
      }
      if (Array.isArray(trendRes.classRank)) {
        classRankData.value = trendRes.classRank.map((c: any) => ({
          class: c.class || c.className || '',
          points: Number(c.points) || 0
        }))
      }
    }
    // 经验概览并入本页：只取规则清单，随机图表不再使用
    if (Array.isArray(pointsRes?.rules)) rules.value = pointsRes.rules
  } catch (e) {
    console.error('获取看板数据失败:', e)
  } finally {
    initCharts()
    window.addEventListener('resize', resizeCharts)
  }
})

onUnmounted(() => {
  chartsInstance.forEach(chart => chart.dispose())
  window.removeEventListener('resize', resizeCharts)
})
</script>

<style scoped>
.visual-page {
  width: 100%;
  min-height: 100vh;
  background: #f5f3f0;
  padding: 12px;
  box-sizing: border-box;
}

.header-banner {
  display: flex;
  justify-content: space-between;
  align-items: center;
  background: linear-gradient(135deg, #f48d45 0%, #f4bb6e 100%);
  color: #fff;
  padding: 28px 40px;
  border-radius: 20px;
  margin-bottom: 20px;
  box-shadow: 0 8px 30px rgba(244, 141, 69, 0.25);
}

.user-box { display: flex; align-items: center; gap: 16px; }
.avatar-icon {
  width: 56px; height: 56px;
  background: rgba(255, 255, 255, 0.2);
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
}
.greeting { font-size: 13px; opacity: 0.9; }
.username { font-size: 20px; font-weight: 600; }
.center-title { text-align: center; }
.big-text { font-size: 36px; font-weight: 700; }
.subtitle { font-size: 13px; opacity: 0.85; }
.wallet-box { display: flex; align-items: center; gap: 16px; }
.stat-label { font-size: 12px; opacity: 0.9; }
.stat-value { font-size: 28px; font-weight: 700; }
.stat-icon {
  width: 48px; height: 48px;
  background: rgba(255, 255, 255, 0.2);
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
}

.dashboard-container { display: flex; flex-direction: column; gap: 16px; }
.row { display: flex; gap: 16px; width: 100%; }
.full-row { width: 100%; }

.card {
  flex: 1;
  border-radius: 16px;
  overflow: hidden;
  transition: all 0.3s ease;
}
.card:hover { transform: translateY(-4px); }
.card-large { flex: 1.5; }

.card-header { padding: 16px 20px 12px; border-bottom: 1px solid rgba(255,255,255,0.2); }
.card-title { font-size: 15px; font-weight: 600; color: #fff; }

.card-violet { background: linear-gradient(135deg, #e1d5f3 0%, #d4c6eb 100%); }
.card-violet .card-title { color: #5e35b1; }
.card-purple { background: linear-gradient(135deg, #f3e5f5 0%, #e8d4ef 100%); }
.card-purple .card-title { color: #7b1fa2; }
.card-lavender { background: linear-gradient(135deg, #e3f2fd 0%, #bbdefb 100%); }
.card-lavender .card-title { color: #1565c0; }
.card-indigo { background: linear-gradient(135deg, #e8eaf6 0%, #c5cae9 100%); }
.card-indigo .card-title { color: #283593; }
.card-blue { background: linear-gradient(135deg, #e1f5fe 0%, #b3e5fc 100%); }
.card-blue .card-title { color: #0277bd; }
.card-sky { background: #DDE3EC; }
.card-sky .card-title { color: #333; }
.card-orange-grad { background: #DDE3EC; }
.card-orange-grad .card-title { color: #333; }

.chart-full { width: 100%; min-height: 280px; }
.card-large .chart-full { min-height: 380px; }
.chart-heatmap { width: 100%; height: 380px; }

.score-card { background: #fff; color: #333; border: 1px solid rgba(137,133,207,0.15); }
.score-card .card-header { border-bottom: 1px solid rgba(137,133,207,0.15); }
.score-card .card-title { color: #f4bb6e; font-size: 30px; text-align: center; font-weight: 700; }

.score-grid { display: grid; grid-template-columns: repeat(6, 1fr); gap: 16px; padding: 0px; }
.score-item {
  text-align: center;
  padding: 16px 12px;
  background: #f5f3f0;
  border-radius: 12px;
  box-shadow: 0 2px 12px rgba(137,133,207,0.1);
}
.score-item.topScore { background: #FFD89C; }
.score-name { font-size: 14px; font-weight: 600; color: #333; text-align: center; }
.score-num { margin-top: 10px; font-size: 16px; font-weight: 700; color: #444; }
:deep(.el-card__header) {
  padding: 8px 20px 8px;
  border-bottom: 1px solid rgba(255,255,255,0.2);
}
.wavyline { height: 40px; object-fit: contain; }

/* 经验规则（原「经验概览」并入） */
.rule-card .card-title { font-size: 18px; color: #7b6a3f; }
.rule-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 10px; }
.rule-item {
  display: flex; align-items: center; justify-content: space-between; gap: 10px;
  padding: 10px 14px; background: #f7f5f2; border-radius: 12px;
}
.rule-name { font-size: 13px; color: #444; }
.rule-pts { font-size: 12.5px; font-weight: 700; }
.rule-pts.is-add { color: #4f7a52; }
.rule-pts.is-cut { color: #b3402f; }
.rule-empty { margin: 0; font-size: 12.5px; color: #888; }
</style>
