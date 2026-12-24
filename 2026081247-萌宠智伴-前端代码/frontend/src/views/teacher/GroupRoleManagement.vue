<template>
  <div class="evaluate-page">
    <div class="filter-bar">
      <div class="filter-left">
        <el-select v-model="selectedClassId" placeholder="请选择班级" style="width: 150px" @change="load">
          <el-option v-for="cls in classes" :key="cls.id" :label="cls.name" :value="cls.id" />
        </el-select>
        <el-input v-model="searchText" placeholder="搜索学生姓名" clearable style="width: 180px; margin-left: 12px">
          <template #prefix><el-icon><Search /></el-icon></template>
        </el-input>
      </div>
      <router-link to="/teacher/role-network" class="net-link">查看群体智能角色网络 →</router-link>
    </div>

    <div class="content-card">
      <div class="card-header">
        <div>
          <h3 class="card-title">学生评价与角色</h3>
          <p class="card-sub">性格档案、积分、研习次数来自数据库；评价会写入 evaluations，并成为角色网络的依据之一。</p>
        </div>
        <span class="student-count">共 {{ filteredStudents.length }} 名学生</span>
      </div>

      <el-table :data="filteredStudents" stripe style="width: 100%" empty-text="这个班还没有学生">
        <el-table-column prop="name" label="姓名" width="100" />
        <el-table-column label="最近评价" width="110">
          <template #default="{ row }">
            <span class="last-eval" :class="getEvalClass(row.lastEvaluation)">{{ row.lastEvaluation }}</span>
          </template>
        </el-table-column>
        <el-table-column label="评价时间" width="120">
          <template #default="{ row }">
            <span class="eval-time">{{ row.lastEvalTime || '—' }}</span>
          </template>
        </el-table-column>
        <el-table-column label="性格档案" min-width="210">
          <template #default="{ row }">
            <div class="trait-tags">
              <el-tag v-for="trait in splitPersonality(row.personality)" :key="trait" size="small" type="info" effect="plain">
                {{ trait }}
              </el-tag>
              <span v-if="!splitPersonality(row.personality).length" class="muted">未填写</span>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="近 30 天研习" width="120">
          <template #default="{ row }">
            <span class="learn-count">{{ row.learnCount }} 条</span>
          </template>
        </el-table-column>
        <el-table-column label="任务完成度" width="150">
          <template #default="{ row }">
            <div class="rate-cell">
              <el-progress :percentage="row.completion" :stroke-width="6" :show-text="false" color="#8985cf" />
              <span class="rate-text">{{ row.completion }}%</span>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="90" fixed="right">
          <template #default="{ row }">
            <el-button type="primary" link @click="openEvaluate(row)">评价</el-button>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog v-model="showDialog" :title="'评价 - ' + currentStudent?.name" width="560px" class="custom-dialog">
      <div v-if="currentStudent" class="evaluate-form">
        <div class="student-header">
          <el-avatar :size="48" src="https://cube.elemecdn.com/0/88/03b0d39583f48206768a7534e55bcpng.png" />
          <div class="student-info">
            <span class="name">{{ currentStudent.name }}</span>
            <span class="class-name">{{ currentStudent.className }}</span>
          </div>
        </div>

        <div class="profile-box">
          <div class="profile-item">
            <span class="label">性格档案</span>
            <div class="trait-tags">
              <el-tag v-for="trait in splitPersonality(currentStudent.personality)" :key="trait" size="small" effect="plain">
                {{ trait }}
              </el-tag>
              <span v-if="!splitPersonality(currentStudent.personality).length" class="muted">未填写</span>
            </div>
          </div>
          <div class="profile-grid">
            <div><span class="label">积分</span><b>{{ currentStudent.points }}</b></div>
            <div><span class="label">任务完成度</span><b>{{ currentStudent.completion }}%</b></div>
            <div><span class="label">近 30 天研习</span><b>{{ currentStudent.learnCount }} 条</b></div>
            <div><span class="label">最近评价</span><b>{{ currentStudent.lastEvaluation }}</b></div>
          </div>
        </div>

        <el-divider />

        <el-form label-position="top">
          <el-form-item label="综合评分">
            <el-rate v-model="evaluateForm.score" :max="5" show-text :texts="['很差', '较差', '一般', '良好', '优秀']" />
          </el-form-item>

          <el-form-item label="选择标签">
            <el-checkbox-group v-model="evaluateForm.tags">
              <el-checkbox label="积极主动" />
              <el-checkbox label="思维活跃" />
              <el-checkbox label="遵守纪律" />
              <el-checkbox label="乐于助人" />
              <el-checkbox label="内敛害羞" />
              <el-checkbox label="调皮捣蛋" />
              <el-checkbox label="注意力分散" />
              <el-checkbox label="缺乏自信" />
            </el-checkbox-group>
          </el-form-item>

          <el-form-item label="教师评语">
            <el-input v-model="evaluateForm.comment" type="textarea" :rows="3" placeholder="请输入评语..." />
          </el-form-item>
        </el-form>
      </div>

      <template #footer>
        <el-button @click="showDialog = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="submitEvaluate">提交评价</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { ElMessage } from 'element-plus'
import { Search } from '@element-plus/icons-vue'
import { teacherApi } from '../../api/teacher'

interface Student {
  id: number
  name: string
  className: string
  personality: string
  points: number
  completion: number
  moodStatus: string
  learnCount: number
  lastScore: number | null
  lastEvaluation: string
  lastEvalTime: string
}

const classes = ref<{ id: number; name: string }[]>([])
const selectedClassId = ref<number | null>(null)
const searchText = ref('')
const showDialog = ref(false)
const saving = ref(false)
const currentStudent = ref<Student | null>(null)
const students = ref<Student[]>([])

const evaluateForm = reactive({
  score: 3,
  tags: [] as string[],
  comment: '',
})

const splitPersonality = (text?: string) =>
  (text || '').split(/[，,、;；\s]+/).map(t => t.trim()).filter(Boolean)

const filteredStudents = computed(() =>
  students.value.filter(s => !searchText.value || s.name.includes(searchText.value)))

const getEvalClass = (label: string) => {
  if (label === '优秀') return 'eval-excellent'
  if (label === '良好') return 'eval-good'
  if (label === '一般') return 'eval-normal'
  if (label === '待提升') return 'eval-low'
  return 'eval-none'
}

const loadClasses = async () => {
  try {
    const data: any = await teacherApi.getClasses()
    if (Array.isArray(data)) {
      classes.value = data.map((c: any) => ({ id: c.id, name: c.name }))
      if (!selectedClassId.value && classes.value.length) selectedClassId.value = classes.value[0].id
    }
  } catch (e) {
    // 接口失败时保持页面可用
  }
}

const load = async () => {
  if (!selectedClassId.value) return
  try {
    const data: any = await teacherApi.getGroupRoles(selectedClassId.value)
    students.value = Array.isArray(data) ? data : []
  } catch (e) {
    students.value = []
  }
}

const openEvaluate = (student: Student) => {
  currentStudent.value = student
  evaluateForm.score = student.lastScore || 3
  evaluateForm.tags = []
  evaluateForm.comment = ''
  showDialog.value = true
}

const submitEvaluate = async () => {
  if (!currentStudent.value) return
  saving.value = true
  try {
    await teacherApi.evaluateStudent({
      studentId: currentStudent.value.id,
      score: evaluateForm.score,
      tags: evaluateForm.tags,
      comment: evaluateForm.comment,
    })
    ElMessage.success('评价已保存')
    showDialog.value = false
    await load()
  } catch (e) {
    // 错误已由拦截器提示
  } finally {
    saving.value = false
  }
}

onMounted(async () => {
  await loadClasses()
  await load()
})
</script>

<style scoped>
.evaluate-page { padding: 0; }

.filter-bar {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
}

.filter-left { display: flex; align-items: center; }
.net-link { font-size: 13px; color: #6c66b8; text-decoration: none; }
.net-link:hover { text-decoration: underline; }

.content-card {
  background: #fff;
  border-radius: 10px;
  border: 1px solid #E8E0F0;
  padding: 16px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 16px;
  margin-bottom: 14px;
}

.card-title { margin: 0; font-size: 15px; font-weight: 600; color: #3f3a6b; }
.card-sub { margin: 4px 0 0; font-size: 12px; color: #8b87a8; }

.student-count { font-size: 13px; color: #999; white-space: nowrap; }

.last-eval { font-size: 13px; }
.eval-excellent { color: #6c66b8; font-weight: 600; }
.eval-good { color: #4a7f5e; }
.eval-normal { color: #8a6d1f; }
.eval-low { color: #b5572f; }
.eval-none { color: #a8a4c0; }

.eval-time { font-size: 13px; color: #999; }
.learn-count { font-size: 13px; color: #4a4674; }

.trait-tags { display: flex; gap: 6px; flex-wrap: wrap; }
.muted { font-size: 12px; color: #a8a4c0; }

.rate-cell { display: flex; align-items: center; gap: 8px; }
.rate-cell :deep(.el-progress) { flex: 1; }
.rate-text { width: 38px; text-align: right; font-size: 12px; color: #4a4674; }

.student-header {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 14px;
}
.student-header .name { font-size: 16px; font-weight: 500; color: #333; }
.student-header .class-name { font-size: 13px; color: #999; }

.profile-box {
  background: #faf8ff;
  border: 1px solid #ece7f6;
  padding: 14px 16px;
  border-radius: 10px;
}
.profile-item { display: flex; flex-direction: column; gap: 8px; }
.profile-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 12px;
  margin-top: 12px;
  padding-top: 12px;
  border-top: 1px dashed #e4def2;
}
.profile-grid > div { display: flex; flex-direction: column; gap: 4px; }
.profile-grid b { font-size: 15px; color: #3f3a6b; }
.label { font-size: 12px; color: #8b87a8; }

@media (max-width: 1400px) {
  .profile-grid { grid-template-columns: repeat(2, 1fr); }
}
</style>
