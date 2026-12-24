<template>
  <div class="points-container">
    <div class="filter-bar">
      <div class="filter-left">
        <el-select v-model="selectedClass" placeholder="请选择班级" @change="handleClassChange" style="width: 140px">
          <el-option v-for="cls in classList" :key="cls" :label="cls" :value="cls" />
        </el-select>
        <el-input v-model="searchText" placeholder="搜索学生姓名" clearable style="width: 160px; margin-left: 12px">
          <template #prefix><el-icon><Search /></el-icon></template>
        </el-input>
      </div>
      <div class="filter-right">
        <el-button @click="showGroupDialog = true">查看小组</el-button>
      </div>
    </div>

    <div class="main-content">
      <aside class="group-sidebar">
        <div class="sidebar-header">
          <span>学习小组</span>
          <el-button link @click="showGroupDialog = true"><el-icon><Setting /></el-icon></el-button>
        </div>
        <div class="group-list">
          <div class="group-item" :class="{ active: selectedGroupId === null }" @click="selectGroup(null)">
            <span class="group-name">全部学生</span>
          </div>
          <div v-for="group in groups" :key="group.id" class="group-item" :class="{ active: selectedGroupId === group.id }" @click="selectGroup(group.id)">
            <span class="group-name">{{ group.name }}</span>
            <span class="group-count">{{ group.memberCount }}</span>
          </div>
        </div>
      </aside>

      <div class="student-panel">
        <div class="panel-header">
          <div class="panel-title">
            <span>{{ currentGroupName }}</span>
            <span class="student-count">共 {{ filteredStudents.length }} 人</span>
          </div>
          <el-button type="primary" link @click="handleGroupPoints" :disabled="!selectedGroupId">
            <el-icon><Edit /></el-icon>小组加减分
          </el-button>
        </div>

        <el-table :data="displayedStudents" border stripe style="width: 100%">
          <el-table-column type="index" label="排名" width="60" />
          <el-table-column prop="name" label="姓名" min-width="80" />
          <el-table-column prop="class" label="班级" min-width="100" />
          <el-table-column prop="points" label="经验" min-width="80">
            <template #default="{ row }">
              <span class="points-value">{{ row.points }}</span>
            </template>
          </el-table-column>
          <el-table-column prop="petLevel" label="宠物等级" min-width="90">
            <template #default="{ row }">
              <el-tag :type="getPetLevelType(row.petLevel)" size="small">{{ row.petLevel }}</el-tag>
            </template>
          </el-table-column>
          <el-table-column prop="taskCompletionRate" label="任务完成率" min-width="120">
            <template #default="{ row }">
              <div class="rate-cell">
                <el-progress :percentage="row.taskCompletionRate" :stroke-width="6" :show-text="false" :color="getRateColor(row.taskCompletionRate)" />
                <span class="rate-text">{{ row.taskCompletionRate }}%</span>
              </div>
            </template>
          </el-table-column>
          <el-table-column prop="moodIndex" label="心情指数" min-width="120">
            <template #default="{ row }">
              <div class="rate-cell">
                <el-progress :percentage="row.moodIndex" :stroke-width="6" :show-text="false" :color="getMoodColor(row.moodIndex)" />
                <span class="rate-text">{{ row.moodIndex }}</span>
              </div>
            </template>
          </el-table-column>
          <el-table-column prop="personality" label="性格档案" min-width="180">
            <template #default="{ row }">
              <span class="personality-text">{{ row.personality || '未填写' }}</span>
            </template>
          </el-table-column>
          <el-table-column label="操作" width="190" fixed="right">
            <template #default="{ row }">
              <el-button type="primary" link @click="handleViewDetail(row)">详情</el-button>
              <el-button type="primary" link @click="handleEditPoints(row)">经验</el-button>
              <el-button type="primary" link @click="handleChangeGroup(row)">调组</el-button>
            </template>
          </el-table-column>
        </el-table>

        <div class="pagination-wrapper">
          <el-pagination
            v-model:current-page="currentPage"
            v-model:page-size="pageSize"
            :total="filteredStudents.length"
            :page-sizes="[10, 20, 50]"
            layout="total, prev, pager, next"
            background
          />
        </div>
      </div>
    </div>

    <el-dialog v-model="showGroupDialog" title="学习小组" width="500px" class="custom-dialog">
      <div class="group-manage">
        <div class="group-list-edit">
          <div v-for="group in groups" :key="group.id" class="group-edit-item">
            <div class="group-info">
              <el-tag size="large">{{ group.name }}</el-tag>
              <span class="group-meta">{{ group.memberCount }}人 · {{ group.totalPoints }}分</span>
            </div>
          </div>
        </div>
        <div class="group-fixed-tip">小组来自班级真实分组；学生的归属可在表格「调组」中调整，调整会写入小组名册。</div>
      </div>
      <template #footer>
        <el-button @click="showGroupDialog = false">关闭</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="showChangeGroupDialog" title="调整小组" width="420px" class="custom-dialog">
      <el-form label-position="top">
        <el-form-item label="学生">
          <el-tag size="large">{{ changeGroupForm.studentName }}</el-tag>
        </el-form-item>
        <el-form-item label="调整到">
          <el-select v-model="changeGroupForm.newGroupId" placeholder="选择小组" style="width: 100%">
            <el-option label="不分组" :value="0" />
            <el-option v-for="g in availableGroups" :key="g.id" :label="`${g.name} (${g.memberCount}人)`" :value="g.id" />
          </el-select>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="showChangeGroupDialog = false">取消</el-button>
        <el-button type="primary" @click="saveGroupChange">确定</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="showGroupPointsDialog" title="小组加减分" width="500px" class="custom-dialog">
      <div class="group-points-form">
        <div class="selected-group center">
          <el-tag type="warning" size="large">{{ currentGroupName }}</el-tag>
        </div>
        <div class="points-rules-grid">
          <div v-for="rule in groupPointRules" :key="rule.id" class="rule-card" :class="{ selected: selectedGroupRuleId === rule.id }" @click="selectGroupRule(rule)">
            <span class="rule-name">{{ rule.name }}</span>
            <span class="rule-points" :class="rule.points > 0 ? 'add' : 'sub'">{{ rule.points > 0 ? '+' : '' }}{{ rule.points }}</span>
          </div>
        </div>
        <el-form label-position="top" style="margin-top: 20px">
          <el-form-item label="经验变动">
            <el-input-number v-model="groupPointsForm.points" :min="-200" :max="200" />
            <span class="points-range">范围: -200 ~ 200</span>
          </el-form-item>
          <el-form-item label="变动原因">
            <el-input v-model="groupPointsForm.reason" placeholder="如：课堂表现优秀" />
          </el-form-item>
        </el-form>
      </div>
      <template #footer>
        <el-button @click="showGroupPointsDialog = false; selectedGroupRuleId = null">取消</el-button>
        <el-button type="primary" @click="submitGroupPoints">确认</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="showEditPointsDialog" title="调整经验" width="420px" class="custom-dialog">
      <div class="add-points-header">
        <el-avatar :size="48" src="https://cube.elemecdn.com/0/88/03b0d39583f48206768a7534e55bcpng.png" />
        <div class="student-info">
          <span class="name">{{ editPointsForm.name }}</span>
          <span class="current-points">当前经验: {{ editPointsForm.currentPoints }}</span>
        </div>
      </div>
      <el-form label-position="top" style="margin-top: 20px">
        <el-form-item label="经验变动">
          <div class="points-adjust">
            <el-input-number v-model="editPointsForm.points" :min="-100" :max="100" />
            <span class="points-hint">正数为加经验，负数为扣经验</span>
          </div>
        </el-form-item>
        <el-form-item label="变动原因">
          <el-input v-model="editPointsForm.reason" placeholder="请输入原因" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="showEditPointsDialog = false">取消</el-button>
        <el-button type="primary" @click="savePoints">确认</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="showDetailDialog" title="学生详情" width="600px" class="custom-dialog">
      <div v-if="selectedStudent" class="student-detail">
        <div class="detail-top">
          <el-avatar :size="64" src="https://cube.elemecdn.com/0/88/03b0d39583f48206768a7534e55bcpng.png" />
          <div class="detail-info">
            <h3>{{ selectedStudent.name }}</h3>
            <p>{{ selectedStudent.class }} · {{ selectedStudent.groupName || '未分组' }}</p>
          </div>
          <div class="detail-points">
            <span class="points-num">{{ selectedStudent.points }}</span>
            <span class="points-label">当前经验</span>
          </div>
        </div>
        <el-divider />
        <div class="detail-stats">
          <div class="stat-item">
            <span class="stat-label">宠物等级</span>
            <el-tag :type="getPetLevelType(selectedStudent.petLevel)" size="large">{{ selectedStudent.petLevel }}</el-tag>
          </div>
          <div class="stat-item">
            <span class="stat-label">任务完成率</span>
            <div class="stat-progress">
              <el-progress :percentage="selectedStudent.taskCompletionRate" :stroke-width="10" :color="getRateColor(selectedStudent.taskCompletionRate)" />
              <span>{{ selectedStudent.taskCompletionRate }}%</span>
            </div>
          </div>
          <div class="stat-item">
            <span class="stat-label">心情指数</span>
            <div class="stat-progress">
              <el-progress :percentage="selectedStudent.moodIndex" :stroke-width="10" :color="getMoodColor(selectedStudent.moodIndex)" />
              <span>{{ selectedStudent.moodIndex }}</span>
            </div>
          </div>
        </div>
        <el-divider />
        <div class="detail-records">
          <h4>经验记录</h4>
          <div class="records-list">
            <div v-for="(record, idx) in studentRecords" :key="idx" class="record-item">
              <span class="record-name">{{ record.name }}</span>
              <span class="record-points" :class="record.points > 0 ? 'add' : 'sub'">{{ record.points > 0 ? '+' : '' }}{{ record.points }}</span>
              <span class="record-time">{{ record.time }}</span>
            </div>
          </div>
        </div>
      </div>
      <template #footer>
        <el-button @click="showDetailDialog = false">关闭</el-button>
      </template>
    </el-dialog>


  </div>
</template>

<script setup lang="ts">
import { ref, computed, reactive, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import { Search, Setting, Edit } from '@element-plus/icons-vue'
import { teacherApi } from '../../api/teacher'

interface Student {
  id: number
  name: string
  class: string
  groupId: number | null
  groupName: string | null
  points: number
  status: string
  petLevel: string
  taskCompletionRate: number
  moodIndex: number
  moodStatus: string
  personality: string
}
interface Group { id: number; name: string; memberCount: number; totalPoints: number }

const classList = ref<string[]>([])
const students = ref<Student[]>([])
const selectedClass = ref('')
const selectedGroupId = ref<number | null>(null)
const searchText = ref('')
const currentPage = ref(1)
const pageSize = ref(10)

// 班级列表来自教师负责的真实班级，不再写死十八个班名
const loadClasses = async () => {
  try {
    const data: any = await teacherApi.getClasses()
    if (Array.isArray(data)) {
      classList.value = data.map((c: any) => c.name)
      if (!selectedClass.value && classList.value.length) selectedClass.value = classList.value[0]
    }
  } catch (e) {
    // 接口失败时保持页面可用
  }
}

const loadStudents = async () => {
  try {
    const data: any = await teacherApi.getPoints()
    if (Array.isArray(data)) students.value = data
  } catch (e) {
    // 接口失败时保持页面可用，使用默认空值
  }
}

// 侧边栏小组来自数据库里的真实分组；未分组学生单独一项
const groups = computed<Group[]>(() => {
  const scoped = students.value.filter(s =>
    (!selectedClass.value || s.class === selectedClass.value) && (!searchText.value || s.name.includes(searchText.value)))
  const map = new Map<number, Group>()
  scoped.forEach(s => {
    if (!s.groupId) return
    const group = map.get(s.groupId) || {
      id: s.groupId,
      name: s.groupName || `小组 ${s.groupId}`,
      memberCount: 0,
      totalPoints: 0,
    }
    group.memberCount += 1
    group.totalPoints += s.points
    map.set(s.groupId, group)
  })
  const list = Array.from(map.values()).sort((a, b) => a.id - b.id)
  const ungrouped = scoped.filter(s => !s.groupId)
  if (ungrouped.length) {
    list.push({
      id: 0,
      name: '未分组',
      memberCount: ungrouped.length,
      totalPoints: ungrouped.reduce((sum, s) => sum + s.points, 0),
    })
  }
  return list
})

const getPetLevelType = (level: string) => { if (level === 'S级') return 'danger'; if (level === 'A级') return 'warning'; if (level === 'B级') return 'success'; return 'info' }
const getRateColor = (rate: number) => { if (rate >= 90) return '#f48d45'; if (rate >= 70) return '#f4bb6e'; if (rate >= 50) return '#acb6f3'; return '#8985cf' }
const getMoodColor = (mood: number) => { if (mood >= 80) return '#f48d45'; if (mood >= 60) return '#f4bb6e'; if (mood >= 40) return '#acb6f3'; return '#8985cf' }

const filteredStudents = computed(() => students.value.filter(s => {
  const inClass = !selectedClass.value || s.class === selectedClass.value
  const inGroup = selectedGroupId.value === null
    ? true
    : selectedGroupId.value === 0 ? !s.groupId : s.groupId === selectedGroupId.value
  const matchName = !searchText.value || s.name.includes(searchText.value)
  return inClass && inGroup && matchName
}).sort((a, b) => b.points - a.points))

const displayedStudents = computed(() => { const start = (currentPage.value - 1) * pageSize.value; return filteredStudents.value.slice(start, start + pageSize.value) })

const currentGroupName = computed(() => {
  if (selectedGroupId.value === null) return '全部学生'
  return groups.value.find(g => g.id === selectedGroupId.value)?.name || '全部学生'
})
const availableGroups = computed(() => groups.value.filter(g => g.id !== 0))

const studentRecords = ref<any[]>([])

const showGroupDialog = ref(false)
const showChangeGroupDialog = ref(false)
const showGroupPointsDialog = ref(false)
const showEditPointsDialog = ref(false)
const showDetailDialog = ref(false)
const selectedStudent = ref<Student | null>(null)

const changeGroupForm = reactive({ studentId: 0, studentName: '', newGroupId: 0 })
const groupPointsForm = reactive({ points: 10, reason: '' })
const editPointsForm = reactive({ id: 0, name: '', currentPoints: 0, points: 10, reason: '' })

const groupPointRules = ref<any[]>([])

const loadPointRules = async () => {
  try {
    const data: any = await teacherApi.getPointRules()
    if (Array.isArray(data)) groupPointRules.value = data
  } catch (e) {
    // 接口失败时保持页面可用，使用默认空值
  }
}

const selectedGroupRuleId = ref<number | null>(null)

const handleClassChange = () => { selectedGroupId.value = null; currentPage.value = 1 }
const selectGroup = (id: number | null) => { selectedGroupId.value = id; currentPage.value = 1 }
const selectGroupRule = (rule: any) => { selectedGroupRuleId.value = rule.id; groupPointsForm.points = rule.points; groupPointsForm.reason = rule.name }

const handleChangeGroup = (row: Student) => {
  changeGroupForm.studentId = row.id
  changeGroupForm.studentName = row.name
  changeGroupForm.newGroupId = row.groupId || 0
  showChangeGroupDialog.value = true
}
const saveGroupChange = async () => {
  try {
    await teacherApi.moveStudentGroup(changeGroupForm.studentId, changeGroupForm.newGroupId || null)
    await loadStudents()
    ElMessage.success('小组已调整')
    showChangeGroupDialog.value = false
  } catch (e) {
    // 错误已由拦截器提示
  }
}

const handleGroupPoints = () => {
  if (!selectedGroupId.value) return
  groupPointsForm.points = 10
  groupPointsForm.reason = ''
  selectedGroupRuleId.value = null
  showGroupPointsDialog.value = true
}
const submitGroupPoints = async () => {
  if (!selectedGroupId.value || groupPointsForm.points === 0) return
  const groupStudents = students.value.filter(s => s.groupId === selectedGroupId.value)
  try {
    for (const s of groupStudents) {
      await teacherApi.awardPoints({ studentId: s.id, points: groupPointsForm.points, reason: groupPointsForm.reason })
      s.points += groupPointsForm.points
    }
    ElMessage.success('小组加经验成功')
  } catch (e) {
    // 错误已由拦截器提示
  }
  showGroupPointsDialog.value = false
  selectedGroupRuleId.value = null
}
const handleEditPoints = (row: Student) => {
  editPointsForm.id = row.id
  editPointsForm.name = row.name
  editPointsForm.currentPoints = row.points
  editPointsForm.points = 10
  editPointsForm.reason = ''
  showEditPointsDialog.value = true
}
const savePoints = async () => {
  const s = students.value.find(s => s.id === editPointsForm.id)
  if (s) {
    try {
      await teacherApi.awardPoints({ studentId: editPointsForm.id, points: editPointsForm.points, reason: editPointsForm.reason })
      s.points += editPointsForm.points
      ElMessage.success(`${editPointsForm.points > 0 ? '加经验' : '扣经验'}成功，当前经验: ${s.points}`)
    } catch (e) {
      // 错误已由拦截器提示
    }
  }
  showEditPointsDialog.value = false
}
const handleViewDetail = async (row: Student) => {
  selectedStudent.value = row
  studentRecords.value = []
  showDetailDialog.value = true
  try {
    const data: any = await teacherApi.getPointRecords(row.id)
    if (Array.isArray(data)) studentRecords.value = data
  } catch (e) {
    // 接口失败时保持弹窗可用，记录为空
  }
}

onMounted(async () => {
  await loadClasses()
  await loadStudents()
  loadPointRules()
})
</script>

<style scoped>
.points-container { height: 100%; display: flex; flex-direction: column; }
.filter-bar { display: flex; justify-content: space-between; align-items: center; padding: 12px 16px; background: #fff; border-radius: 10px; margin-bottom: 12px; border: 1px solid #E8E0F0; }
.filter-left, .filter-right { display: flex; align-items: center; }
.main-content { flex: 1; display: flex; gap: 12px; min-height: 0; }
.group-sidebar { width: 160px; background: #fff; border-radius: 10px; border: 1px solid #E8E0F0; display: flex; flex-direction: column; }
.sidebar-header { display: flex; justify-content: space-between; align-items: center; padding: 12px 14px; border-bottom: 1px solid #E8E0F0; font-weight: 600; color: #333; font-size: 13px; }
.group-list { flex: 1; overflow-y: auto; padding: 6px; }
.group-item { display: flex; align-items: center; padding: 8px 10px; border-radius: 6px; cursor: pointer; transition: all 0.2s; margin-bottom: 2px; }
.group-item:hover { background: #F5F3FF; }
.group-item.active { background: #F5F3FF; border-left: 3px solid #f48d45; }
.group-item .group-name { flex: 1; font-size: 12px; color: #333; }
.group-item .group-count { font-size: 11px; color: #999; }
.personality-text { font-size: 12.5px; color: #666; }
.student-panel { flex: 1; background: #fff; border-radius: 10px; border: 1px solid #E8E0F0; display: flex; flex-direction: column; min-width: 0; overflow: hidden; }
.panel-header { display: flex; justify-content: space-between; align-items: center; padding: 12px 14px; border-bottom: 1px solid #E8E0F0; }
.panel-title { font-weight: 600; color: #333; display: flex; align-items: center; gap: 8px; }
.panel-title .student-count { font-weight: 400; color: #999; font-size: 12px; }
.pagination-wrapper { padding: 12px; display: flex; justify-content: flex-end; border-top: 1px solid #E8E0F0; }
.points-value { color: #f48d45; font-weight: 600; font-size: 14px; }
.rate-cell { display: flex; align-items: center; gap: 8px; }
.rate-text { font-size: 12px; color: #666; min-width: 35px; }
.group-edit-item { display: flex; justify-content: space-between; align-items: center; padding: 10px 0; border-bottom: 1px solid #f0f0f0; }
.group-edit-item .group-info { display: flex; flex-direction: column; }
.group-edit-item .group-meta { font-size: 12px; color: #999; }
.group-fixed-tip { margin-top: 14px; font-size: 12px; color: #999; line-height: 1.6; }
.student-detail .detail-top { display: flex; align-items: center; gap: 16px; }
.student-detail .detail-info h3 { margin: 0; font-size: 18px; color: #333; }
.student-detail .detail-info p { margin: 4px 0 0; color: #999; font-size: 13px; }
.student-detail .detail-points { margin-left: auto; text-align: center; padding: 10px 16px; background: #F5F3FF; border-radius: 8px; }
.student-detail .detail-points .points-num { display: block; font-size: 22px; font-weight: 700; color: #f48d45; }
.student-detail .detail-points .points-label { font-size: 11px; color: #999; }
.student-detail .detail-stats { display: flex; justify-content: space-around; padding: 16px 0; }
.student-detail .stat-item { text-align: center; }
.student-detail .stat-label { display: block; font-size: 12px; color: #999; margin-bottom: 8px; }
.student-detail .stat-progress { display: flex; align-items: center; gap: 8px; }
.student-detail .stat-progress span { font-size: 14px; font-weight: 600; color: #f48d45; min-width: 40px; }
.student-detail .detail-records h4 { margin: 0 0 12px; font-size: 13px; color: #333; }
.student-detail .records-list .record-item { display: flex; align-items: center; padding: 8px 0; border-bottom: 1px solid #f5f5f5; }
.student-detail .records-list .record-name { flex: 1; color: #333; font-size: 13px; }
.student-detail .records-list .record-points { width: 50px; font-weight: 600; font-size: 13px; }
.student-detail .records-list .record-points.add { color: #f48d45; }
.student-detail .records-list .record-points.sub { color: #f44d45; }
.student-detail .records-list .record-time { color: #999; font-size: 11px; width: 100px; text-align: right; }
.add-points-header { display: flex; align-items: center; gap: 16px; padding: 16px; background: #F5F3FF; border-radius: 8px; }
.add-points-header .student-info { display: flex; flex-direction: column; }
.add-points-header .name { font-size: 16px; font-weight: 600; color: #333; }
.add-points-header .current-points { font-size: 14px; color: #8985cf; font-weight: 500; }
.group-points-form .selected-group { display: flex; align-items: center; gap: 12px; padding: 12px; background: #F5F3FF; border-radius: 8px; }
.group-points-form .selected-group.center { justify-content: center; }
.group-points-form .points-range { font-size: 12px; color: #999; margin-left: 12px; }
.group-points-form .points-rules-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; margin-top: 16px; }
.group-points-form .points-rules-grid .rule-card { display: flex; flex-direction: column; align-items: center; gap: 4px; padding: 12px 8px; background: #fafafa; border: 1px solid #eee; border-radius: 8px; cursor: pointer; transition: all 0.2s; }
.group-points-form .points-rules-grid .rule-card:hover { border-color: #f48d45; background: #fffaf5; }
.group-points-form .points-rules-grid .rule-card.selected { border-color: #f48d45; background: #fff5ee; }
.group-points-form .points-rules-grid .rule-card .rule-name { font-size: 12px; color: #333; text-align: center; }
.group-points-form .points-rules-grid .rule-card .rule-points { font-size: 14px; font-weight: 700; }
.group-points-form .points-rules-grid .rule-card .rule-points.add { color: #52c41a; }
.group-points-form .points-rules-grid .rule-card .rule-points.sub { color: #ff4d4f; }
.custom-dialog .el-divider { margin: 16px 0; }
</style>
