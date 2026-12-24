import { defineStore } from 'pinia'
import { ref, reactive } from 'vue'
import { DEFAULT_PET_IMAGE, DEFAULT_STUDENT_AVATAR } from '../utils/images'

export const useUserStore = defineStore('user', () => {

  // 初始值为空，由各页面在 onMounted 时从后端 API 填充
  const studentInfo = reactive({
    name: '',
    nickname: '',
    avatar: DEFAULT_STUDENT_AVATAR,
    class: '',
    email: '',
    phone: '',
    bio: '',
  })

  const petInfo = reactive({
    name: '',
    type: DEFAULT_PET_IMAGE,
    birthday: '',
    gender: '',
    bio: '',
  })

  const petExp = ref(0)
  const petMaxExp = ref(0)
  const petLevel = ref('')
  const userPoints = ref(0)
  const completedTasks = ref(0)
  const rank = ref(0)
  const educationStage = ref<'primary' | 'senior'>('primary')
  const grade = ref('')

  function updateStudentInfo(data: Partial<typeof studentInfo>) {
    Object.assign(studentInfo, data)
  }

  function updatePetInfo(data: Partial<typeof petInfo>) {
    Object.assign(petInfo, data)
  }

  // 从 /student/dashboard 响应填充学生与宠物基础信息（字段名适配映射）
  function applyDashboard(data: any) {
    if (!data) return
    if (data.studentName !== undefined) studentInfo.name = data.studentName
    if (data.nickname !== undefined) studentInfo.nickname = data.nickname
    if (data.avatar !== undefined) studentInfo.avatar = data.avatar
    if (data.className !== undefined) studentInfo.class = data.className
    if (data.petName !== undefined) petInfo.name = data.petName
    if (data.petImage !== undefined) petInfo.type = data.petImage
    if (data.points !== undefined) userPoints.value = data.points
    if (data.rank !== undefined) rank.value = data.rank
    if (data.completedTasks !== undefined) completedTasks.value = data.completedTasks
    if (data.educationStage === 'senior' || data.educationStage === 'primary') educationStage.value = data.educationStage
    if (data.grade !== undefined) grade.value = data.grade
  }

  // 从 /student/mypet 响应填充宠物档案与学生信息（字段名适配映射）
  function applyMyPet(data: any) {
    if (!data) return
    if (data.student) {
      const s = data.student
      if (s.name !== undefined) studentInfo.name = s.name
      if (s.avatar !== undefined) studentInfo.avatar = s.avatar
      if (s.className !== undefined) studentInfo.class = s.className
      if (s.points !== undefined) userPoints.value = s.points
      if (s.completedTasks !== undefined) completedTasks.value = s.completedTasks
      if (s.rank !== undefined) rank.value = s.rank
    }
    if (data.pet) {
      const p = data.pet
      if (p.name !== undefined) petInfo.name = p.name
      if (p.type !== undefined) petInfo.type = p.type
      if (p.adoptDate !== undefined) petInfo.birthday = p.adoptDate
      if (p.exp !== undefined) petExp.value = p.exp
      if (p.maxExp !== undefined) petMaxExp.value = p.maxExp
      if (p.level !== undefined) petLevel.value = p.level
    }
  }

  return {
    studentInfo, petInfo, petExp, petMaxExp, petLevel, userPoints, completedTasks, rank, educationStage, grade,
    updateStudentInfo, updatePetInfo, applyDashboard, applyMyPet,
  }
})
