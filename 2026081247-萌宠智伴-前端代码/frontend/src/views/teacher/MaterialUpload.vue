<template>
  <div class="material-page">
    <el-card class="panel upload-panel" shadow="never">
      <template #header>
        <div class="panel-head">
          <el-icon class="panel-icon"><Upload /></el-icon>
          <span class="panel-title">添加学习资料</span>
        </div>
      </template>

      <el-radio-group v-model="mode" class="mode-switch">
        <el-radio-button value="link">
          <el-icon><Link /></el-icon>
          <span>添加网站</span>
        </el-radio-button>
        <el-radio-button value="file">
          <el-icon><UploadFilled /></el-icon>
          <span>上传文件</span>
        </el-radio-button>
      </el-radio-group>
      <p class="mode-hint">{{ modeHint }}</p>

      <el-form class="form-grid" :model="form" label-position="top" @submit.prevent="submit">
        <el-form-item label="标题">
          <el-input
            v-model="form.title"
            :placeholder="mode === 'link' ? '如：Python 入门教程' : '留空则使用文件名'"
          />
        </el-form-item>

        <el-form-item label="类型">
          <el-select v-model="form.type" placeholder="选择类型" style="width: 100%">
            <el-option label="视频" value="video" />
            <el-option label="文档" value="doc" />
            <el-option label="课件" value="ppt" />
            <el-option v-if="mode === 'link'" label="链接" value="link" />
          </el-select>
        </el-form-item>

        <el-form-item v-if="mode === 'link'" label="链接" class="span-2">
          <el-input v-model="form.url" placeholder="粘贴资料链接（B站视频、文档网址等）" />
        </el-form-item>

        <el-form-item v-else label="文件" class="span-2">
          <el-upload
            class="file-uploader"
            drag
            :auto-upload="false"
            :limit="1"
            :file-list="fileList"
            :on-change="handleFileChange"
            :on-remove="handleFileRemove"
            :on-exceed="handleExceed"
          >
            <el-icon class="upload-icon"><UploadFilled /></el-icon>
            <div class="upload-text">把文件拖到这里，或<em>点击选择文件</em></div>
            <template #tip>
              <div class="upload-tip">
                支持视频（mp4 / webm）、课件（ppt / pptx）、文档（pdf / word / 表格 / 文本），单个文件不超过 200MB
              </div>
            </template>
          </el-upload>
        </el-form-item>

        <el-form-item label="简介（选填）" class="span-2">
          <el-input v-model="form.description" type="textarea" :rows="3" placeholder="简要描述资料内容" />
        </el-form-item>

        <el-form-item class="span-2 submit-row">
          <el-button type="primary" :loading="uploading" @click="submit">
            <el-icon><UploadFilled /></el-icon>
            {{ mode === 'link' ? '添加网站' : '上传文件' }}
          </el-button>
          <el-button @click="resetForm">清空</el-button>
        </el-form-item>
      </el-form>
    </el-card>

    <el-card class="panel list-panel" shadow="never">
      <template #header>
        <div class="panel-head">
          <el-icon class="panel-icon"><FolderOpened /></el-icon>
          <span class="panel-title">已上传资料</span>
          <span class="count-badge">{{ materials.length }}</span>
          <el-button class="refresh-btn" text :loading="loading" @click="loadMaterials">
            <el-icon><Refresh /></el-icon>
            <span>刷新</span>
          </el-button>
        </div>
      </template>

      <el-table :data="materials" v-loading="loading" style="width: 100%">
        <el-table-column label="资料" min-width="180">
          <template #default="{ row }">
            <div class="cell-title" :title="row.title">{{ row.title }}</div>
            <div v-if="row.description" class="cell-sub" :title="row.description">{{ row.description }}</div>
          </template>
        </el-table-column>
        <el-table-column label="类型" width="76">
          <template #default="{ row }">
            <el-tag size="small" :type="typeTagMap[row.type] || 'info'">
              {{ typeLabelMap[row.type] || '链接' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="存放位置" width="100">
          <template #default="{ row }">
            <el-tag size="small" :type="isLocalFile(row.url) ? 'success' : 'info'" effect="plain">
              {{ isLocalFile(row.url) ? '本站文件' : '外部链接' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="createdAt" label="上传日期" width="104" />
        <el-table-column label="操作" width="132">
          <template #default="{ row }">
            <el-button text type="primary" @click="openUrl(row.url)">访问</el-button>
            <el-button text type="danger" @click="handleDelete(row)">删除</el-button>
          </template>
        </el-table-column>
        <template #empty>
          <div class="empty-state">
            <el-icon class="empty-icon"><FolderOpened /></el-icon>
            <p class="empty-title">还没有上传任何资料</p>
            <p class="empty-desc">在「添加学习资料」里添加网站或上传文件后，资料会显示在这里。</p>
          </div>
        </template>
      </el-table>
    </el-card>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, watch, onMounted } from 'vue'
import { teacherApi } from '../../api/teacher'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Upload, UploadFilled, FolderOpened, Link, Refresh } from '@element-plus/icons-vue'

const mode = ref<'link' | 'file'>('link')

const form = ref({
  title: '',
  type: 'link',
  url: '',
  description: '',
})
const uploading = ref(false)
const loading = ref(false)
const materials = ref<any[]>([])

// 待上传文件（未选类型时按扩展名自动判断）
const fileList = ref<any[]>([])
const selectedFile = ref<File | null>(null)

const modeHint = computed(() => mode.value === 'link'
  ? '适合 B 站、文档网站等在线资源，粘贴网址即可。'
  : '适合视频、课件等大文件，单个文件不超过 200MB。')

const typeLabelMap: Record<string, string> = {
  video: '视频',
  doc: '文档',
  ppt: '课件',
  link: '链接',
}
const typeTagMap: Record<string, string> = {
  video: 'danger',
  doc: 'warning',
  ppt: 'success',
  link: 'info',
}

const extTypeMap: Record<string, string> = {
  mp4: 'video', webm: 'video', mov: 'video', m4v: 'video', ogv: 'video',
  pdf: 'doc', doc: 'doc', docx: 'doc', txt: 'doc', md: 'doc', xls: 'doc', xlsx: 'doc',
  ppt: 'ppt', pptx: 'ppt',
}

const guessType = (fileName: string): string => {
  const ext = (fileName.split('.').pop() || '').toLowerCase()
  return extTypeMap[ext] || ''
}

const isLocalFile = (url: string): boolean => !!url && url.startsWith('/uploads/')

// 切到上传文件时，避免沿用只属于链接的类型
watch(mode, (value) => {
  if (value === 'file' && form.value.type === 'link') form.value.type = 'doc'
})

const handleFileChange = (file: any) => {
  selectedFile.value = file?.raw || null
  fileList.value = file ? [file] : []
  const guessed = guessType(file?.name || '')
  if (guessed) form.value.type = guessed
}

const handleFileRemove = () => {
  selectedFile.value = null
  fileList.value = []
}

// 只允许一个文件：超出时用新文件替换旧的
const handleExceed = (files: File[]) => {
  const file = files?.[0]
  if (!file) return
  handleFileChange({ name: file.name, raw: file })
}

const loadMaterials = async () => {
  loading.value = true
  try {
    const data: any = await teacherApi.getMaterials()
    materials.value = Array.isArray(data) ? data : []
  } catch (e) {
    materials.value = []
  } finally {
    loading.value = false
  }
}

const submit = () => {
  if (mode.value === 'link') {
    handleUploadLink()
  } else {
    handleUploadFile()
  }
}

const handleUploadLink = async () => {
  if (!form.value.title.trim() || !form.value.url.trim()) {
    ElMessage.warning('标题和链接不能为空')
    return
  }
  uploading.value = true
  try {
    await teacherApi.uploadMaterial({ ...form.value })
    ElMessage.success('添加成功！')
    resetForm()
    loadMaterials()
  } catch (e) {
    ElMessage.error('添加失败，请稍后重试')
  } finally {
    uploading.value = false
  }
}

const handleUploadFile = async () => {
  const file = selectedFile.value
  if (!file) {
    ElMessage.warning('请先选择要上传的文件')
    return
  }
  const type = form.value.type === 'link' ? (guessType(file.name) || 'doc') : form.value.type
  uploading.value = true
  try {
    const fd = new FormData()
    fd.append('file', file)
    fd.append('title', form.value.title.trim())
    fd.append('type', type)
    fd.append('description', form.value.description)
    await teacherApi.uploadMaterialFile(fd)
    ElMessage.success('文件已上传到服务器')
    resetForm()
    loadMaterials()
  } catch (e) {
    ElMessage.error('上传失败，请稍后重试')
  } finally {
    uploading.value = false
  }
}

const handleDelete = async (row: any) => {
  const tip = isLocalFile(row.url)
    ? `确定删除「${row.title}」吗？服务器上的文件也会一起删除。`
    : `确定删除「${row.title}」吗？`
  try {
    await ElMessageBox.confirm(tip, '提示', { type: 'warning' })
    await teacherApi.deleteMaterial(row.id)
    ElMessage.success('已删除')
    loadMaterials()
  } catch (e) { /* cancelled */ }
}

const resetForm = () => {
  form.value = { title: '', type: mode.value === 'link' ? 'link' : 'doc', url: '', description: '' }
  fileList.value = []
  selectedFile.value = null
}

const openUrl = (url: string) => {
  if (!url) return
  window.open(url, '_blank')
}

onMounted(() => {
  loadMaterials()
})
</script>

<style scoped>
/* 工作区布局：宽屏为「左侧表单 + 右侧资料库」，窄屏自动上下堆叠 */
.material-page {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: 20px;
  height: 100%;
}
@media (min-width: 1280px) {
  .material-page { grid-template-columns: 328px minmax(0, 1fr); }
}

.panel {
  border: 1px solid #E8E0F0;
  border-radius: 10px;
  display: flex;
  flex-direction: column;
  overflow: hidden;
}
.panel :deep(.el-card__header) {
  padding: 14px 18px;
  border-bottom: 1px solid #F0EDF7;
  flex-shrink: 0;
}
.panel :deep(.el-card__body) { padding: 18px; flex: 1; overflow: auto; }

/* 右侧资料库：表格填满剩余高度，空状态垂直居中 */
.list-panel :deep(.el-card__body) {
  display: flex;
  flex-direction: column;
  overflow: hidden;
}
.list-panel :deep(.el-table) { flex: 1; }
.list-panel :deep(.el-table__inner-wrapper) { height: 100%; }
.list-panel :deep(.el-table__empty-block) {
  height: 100% !important;
  display: flex;
  align-items: center;
  justify-content: center;
}

.panel-head { display: flex; align-items: center; gap: 8px; }
.panel-icon { font-size: 17px; color: #8985cf; }
.panel-title { font-size: 15px; font-weight: 600; color: #333; }
.count-badge {
  padding: 1px 8px;
  border-radius: 10px;
  background: #F5F3FF;
  color: #7d7ab8;
  font-size: 12px;
  font-weight: 500;
}
.refresh-btn { margin-left: auto; }

/* 模式开关：等宽分段控件，替代原来贴着标题的长提示标签 */
.mode-switch { display: flex; width: 100%; }
.mode-switch :deep(.el-radio-button) { flex: 1; }
.mode-switch :deep(.el-radio-button__inner) {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  width: 100%;
}
.mode-hint {
  margin: 10px 0 18px;
  min-height: 38px;
  font-size: 12px;
  line-height: 1.6;
  color: #8c8c99;
}

/* 字段网格：宽屏单列，窄屏两列铺满，避免表单被拉伸成一条长带 */
.form-grid { display: grid; grid-template-columns: minmax(0, 1fr); gap: 0 16px; }
.form-grid :deep(.el-form-item) { margin-bottom: 14px; }
.form-grid .span-2 { grid-column: 1 / -1; }
.submit-row { margin-top: 10px; margin-bottom: 0 !important; }
@media (max-width: 1279px) {
  .form-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}

.file-uploader { width: 100%; }
.file-uploader :deep(.el-upload),
.file-uploader :deep(.el-upload-dragger) { width: 100%; }
.file-uploader :deep(.el-upload-dragger) { padding: 20px 12px; border-radius: 8px; }
.upload-icon { margin-top: 2px; font-size: 30px; color: #b9b4d8; }
.upload-text { margin-top: 6px; font-size: 13px; line-height: 1.6; color: #666; }
.upload-text em { color: #8985cf; font-style: normal; font-weight: 600; }
.upload-tip { margin-top: 6px; font-size: 12px; line-height: 1.6; color: #909399; }

/* 表格：标题行承载简介，省掉一列，操作区不再被挤出屏幕 */
.cell-title { font-size: 14px; font-weight: 500; color: #333; }
.cell-sub {
  margin-top: 2px;
  overflow: hidden;
  color: #9a97a8;
  font-size: 12px;
  line-height: 1.5;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.empty-state { padding: 28px 16px; text-align: center; }
.empty-icon { font-size: 34px; color: #cfcbdf; }
.empty-title { margin: 10px 0 4px; font-size: 14px; color: #666; }
.empty-desc { font-size: 12px; color: #9a97a8; }
</style>
