<template>
  <div class="forum-daily">
    <!-- 日常/学科两个板块合并成一页双 tab（原「学科论坛管理」独立页已并入） -->
    <div class="forum-tabs">
      <button v-for="t in forumTabs" :key="t.key" class="forum-tab"
              :class="{ active: forumType === t.key }" @click="switchForum(t.key)">
        {{ t.label }}
        <em>{{ posts.filter(p => p.type === t.key).length }}</em>
      </button>
    </div>

    <div class="filter-bar">
      <div class="filter-group">
        <el-select v-model="statusFilter" placeholder="筛选审核状态">
          <el-option label="全部" value="" />
          <el-option label="待审核" value="pending" />
          <el-option label="已通过" value="approved" />
          <el-option label="已驳回" value="rejected" />
        </el-select>
      </div>

      <div class="filter-group">
        <el-button type="primary" @click="refreshList">确认查询</el-button>
        <el-button type="primary" @click="openDialog">发布帖子</el-button>
      </div>
    </div>

    <el-table :data="filterPosts" border max-height="calc(100vh - 240px)">
      <el-table-column prop="id" label="ID" width="70" />
      <el-table-column prop="title" label="标题" min-width="180" />
      <el-table-column prop="author" label="作者" width="90" />
      <el-table-column prop="createTime" label="发布时间" width="160" />
      <el-table-column prop="status" label="审核状态" width="90">
        <template #default="{ row }">
          <el-tag :type="row.status === 'approved' ? 'success' : row.status === 'rejected' ? 'danger' : 'warning'">
            {{ row.status === 'approved' ? '已通过' : row.status === 'rejected' ? '已驳回' : '待审核' }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column label="置顶" width="80">
        <template #default="{ row }">
          <el-switch :model-value="row.isTop" @change="handleToggleTop(row.id)" />
        </template>
      </el-table-column>
      <el-table-column label="操作" width="200" fixed="right">
        <template #default="{ row }">
          <el-button size="small" @click="viewPost(row)">查看</el-button>
          <el-button size="small" type="success" @click="auditPost(row.id, 'approved')">通过</el-button>
          <el-button size="small" type="danger" @click="auditPost(row.id, 'rejected')">驳回</el-button>
        </template>
      </el-table-column>
    </el-table>

    <el-dialog v-model="dialogVisible" :title="isView ? '帖子详情（只读）' : '发布帖子'" width="550px">
      <el-form :model="form">
        <el-form-item label="标题">
          <el-input v-model="form.title" :disabled="isView" />
        </el-form-item>
        <el-form-item label="内容">
          <el-input v-model="form.content" type="textarea" rows="5" :disabled="isView" />
        </el-form-item>
        <el-form-item label="作者">
          <el-input v-model="form.author" :disabled="isView" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dialogVisible = false">{{ isView ? '关闭' : '取消' }}</el-button>
        <el-button v-if="!isView" type="primary" @click="savePost">确定</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import { adminApi } from '../../api/admin'

interface Post {
  id: number
  title: string
  content: string
  author: string
  type: string
  status: string
  isTop: boolean
  createTime: string
}

const dialogVisible = ref(false)
const dialogMode = ref<'create' | 'view'>('create')
const isView = computed(() => dialogMode.value === 'view')
const statusFilter = ref('')
const loading = ref(false)

// 双板块：日常 / 学科（两页原本结构相同，合并后只切换数据源）
const forumTabs: Array<{ key: 'daily' | 'subject'; label: string }> = [
  { key: 'daily', label: '日常论坛' },
  { key: 'subject', label: '学科论坛' },
]
const forumType = ref<'daily' | 'subject'>('daily')

const form = ref<{ id?: number; title: string; content: string; author: string; type: string; status: string; isTop: boolean }>({
  title: '', content: '', author: '',
  type: 'daily', status: 'pending', isTop: false
})

const posts = ref<Post[]>([])

const fetchPosts = async () => {
  loading.value = true
  try {
    const [dailyRes, subjectRes] = await Promise.all([
      adminApi.getDailyForumPosts().catch(() => null),
      adminApi.getSubjectForumPosts().catch(() => null),
    ])
    const list: Post[] = []
    if (dailyRes?.success && Array.isArray(dailyRes.data)) {
      dailyRes.data.forEach((p: any) => list.push({
        id: p.id,
        title: p.title,
        content: p.content,
        author: p.authorName,
        type: 'daily',
        status: p.status || 'approved',
        isTop: p.isTop === 1 || p.isTop === true,
        createTime: p.createTime ? p.createTime.replace('T', ' ').slice(0, 16) : '',
      }))
    }
    if (subjectRes?.success && Array.isArray(subjectRes.data)) {
      subjectRes.data.forEach((p: any) => list.push({
        id: p.id,
        title: p.title,
        content: p.content,
        author: p.authorName,
        type: 'subject',
        status: p.status || 'approved',
        isTop: p.isTop === 1 || p.isTop === true,
        createTime: p.createTime ? p.createTime.replace('T', ' ').slice(0, 16) : '',
      }))
    }
    posts.value = list
  } catch (e) {
    console.error('获取论坛帖子列表失败:', e)
  } finally {
    loading.value = false
  }
}

onMounted(fetchPosts)

const switchForum = (key: 'daily' | 'subject') => {
  forumType.value = key
}

const filterPosts = computed(() => {
  let result = posts.value.filter(p => p.type === forumType.value)
  if (statusFilter.value) {
    result = result.filter(p => p.status === statusFilter.value)
  }
  return result.sort((a, b) => (b.isTop ? 1 : 0) - (a.isTop ? 1 : 0))
})

const refreshList = () => { fetchPosts() }

const openDialog = () => {
  dialogMode.value = 'create'
  form.value = { title: '', content: '', author: '', type: forumType.value, status: 'pending', isTop: false }
  dialogVisible.value = true
}

// 查看：仅回填数据供管理员核对，不允许修改帖子内容
const viewPost = (row: Post) => {
  dialogMode.value = 'view'
  form.value = { ...row }
  dialogVisible.value = true
}

const savePost = async () => {
  if (dialogMode.value === 'view') return
  try {
    await adminApi.createAnnouncement({
      title: form.value.title,
      content: form.value.content,
      authorName: form.value.author,
      type: forumType.value,
    })
    ElMessage.success('发布成功')
    fetchPosts()
    dialogVisible.value = false
  } catch (e) {
    ElMessage.error('操作失败')
  }
}

const deletePost = async (id: number) => {
  try {
    await adminApi.deletePost(id)
    ElMessage.success('已删除')
    fetchPosts()
  } catch (e) {
    ElMessage.error('删除失败')
  }
}

const handleToggleTop = async (id: number) => {
  try {
    await adminApi.toggleTop(id)
    const post = posts.value.find(p => p.id === id)
    if (post) post.isTop = !post.isTop
  } catch (e) {
    ElMessage.error('操作失败')
  }
}

const auditPost = async (id: number, status: 'approved' | 'rejected') => {
  try {
    await adminApi.reviewPost(id, { status })
    const post = posts.value.find(p => p.id === id)
    if (post) post.status = status
    ElMessage.success(status === 'approved' ? '已通过' : '已驳回')
  } catch (e) {
    ElMessage.error('审核失败')
  }
}
</script>

<style scoped>
.forum-daily {
  background: #fff;
  border-radius: 16px;
  padding: 24px;
}

.forum-tabs { display: flex; gap: 8px; margin-bottom: 16px; }
.forum-tab {
  display: inline-flex; align-items: center; gap: 7px;
  padding: 8px 18px; border-radius: 999px; cursor: pointer;
  border: 1px solid #ded8ea; background: #faf9fd;
  font-family: inherit; font-size: 13.5px; color: #5b5473;
  transition: all .18s ease;
}
.forum-tab em {
  font-style: normal; font-size: 11px; font-weight: 700;
  background: rgba(137, 133, 207, .16); color: #5b5473;
  border-radius: 999px; padding: 1px 7px;
}
.forum-tab:hover { border-color: #b9b2d8; }
.forum-tab.active { background: #8985cf; border-color: #8985cf; color: #fff; font-weight: 600; }
.forum-tab.active em { background: rgba(255, 255, 255, .26); color: #fff; }

.filter-bar {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin-bottom: 16px;
  align-items: center;
}

.filter-group {
  display: flex;
  gap: 8px;
  align-items: center;
}

.filter-group .el-select {
  width: 200px;
}

:deep(.filter-group .el-button) {
  background: #8985cf;
  border-color: #8985cf;
}

:deep(.el-table) {
  border-radius: 12px;
  overflow: hidden;
}

:deep(.el-table th) {
  background: #f5f3f0 !important;
  color: #333;
  font-weight: 600;
}
</style>
