import api from './index'

const sGet = (url: string) => api.get(url, { _silent: true } as any)

export const studentApi = {
  requestLearningHelp: (kind: 'study' | 'mood') => api.post('/student/learning-support/help', { kind }),
  submitQuizRating: (data: { topic: string; question: string; stars: number; tags: string[] }) =>
    api.post('/student/learning-support/rating', data),
  getDashboard: () => sGet('/student/dashboard'),
  getMyPet: () => sGet('/student/mypet'),
  getChatHistory: () => sGet('/student/chat'),
  sendChat: (message: string) => api.post('/student/chat', { message }, { timeout: 90000 }),
  getEmotions: () => sGet('/student/emotions'),
  recordEmotion: (data: any) => api.post('/student/emotions', data),

  // ===== 我的问题（真表 inquiry_questions）：提出、改状态、验证小测 =====
  getQuestions: (params?: { status?: string; courseId?: number }) => {
    const qs = new URLSearchParams()
    if (params?.status) qs.set('status', params.status)
    if (params?.courseId) qs.set('courseId', String(params.courseId))
    const tail = qs.toString()
    return sGet(`/student/inquiry/questions${tail ? '?' + tail : ''}`)
  },
  createQuestion: (data: { question: string; guess?: string; courseId?: number }) =>
    api.post('/student/inquiry/questions', data, { _silent: true } as any),
  updateQuestion: (id: number, data: { status?: string; guess?: string }) =>
    api.put(`/student/inquiry/questions/${id}`, data, { _silent: true } as any),
  verifyQuestion: (id: number, data: { questions?: any[]; answers?: number[] }) =>
    api.post(`/student/inquiry/questions/${id}/verify`, data, { timeout: 120000 }),
  // 研习档案：只读聚合（问题／资料／对话／测验／编程／心情）
  getArchive: () => sGet('/student/inquiry/archive'),
  getTasks: () => sGet('/student/tasks'),
  updateTask: (id: number, data: any) => api.put(`/student/tasks/${id}`, data),
  getClassMates: () => sGet('/student/classmates'),
  getClassStats: () => sGet('/student/class-stats'),
  getPoints: () => sGet('/student/points'),

  // ===== 设置页：资料 / 密码 / 伙伴 / 学习偏好（全部落库，返回回读结果） =====
  getSettings: () => sGet('/student/settings'),
  saveProfile: (data: { nickname: string; avatar: string; email: string; phone: string }) =>
    api.put('/student/settings/profile', data, { _silent: true } as any),
  changePassword: (data: { oldPassword: string; newPassword: string }) =>
    api.post('/student/settings/password', data, { _silent: true } as any),
  savePartner: (data: { petName: string; callName: string; birthday: string; petId: number }) =>
    api.put('/student/settings/partner', data, { _silent: true } as any),
  savePreferences: (data: { dailyGoal: number; reminderEnabled: boolean; remindStart: string; remindEnd: string }) =>
    api.put('/student/settings/preferences', data, { _silent: true } as any),

  // ===== 家长知情同意：状态、撤回、条款 =====
  getConsentStatus: () => sGet('/consent/status'),
  revokeConsent: (reason: string) => api.post('/consent/revoke', { reason }, { _silent: true } as any),
  getConsentTerms: () => sGet('/consent/terms'),

  // ===== AI通识课教学助手 =====
  getAICourses: (grade: string) => sGet(`/student/ai/courses?grade=${grade}`),
  getGrade: () => sGet('/student/ai/grade'),
  setGrade: (grade: string) => api.post('/student/ai/grade', { grade }),
  generateQuiz: (data: { topic: string; count?: number; courseId?: number; group?: number }) =>
    api.post('/student/ai/quiz/generate', data, { timeout: 120000 }),
  gradeQuiz: (data: { questions: any[]; answers: number[]; topic?: string; courseId?: number }) =>
    api.post('/student/ai/quiz/grade', data),
  // 答题进度暂存：存后端，换设备也能接着做
  getQuizProgress: () => sGet('/student/ai/quiz/progress'),
  saveQuizProgress: (data: any) => api.post('/student/ai/quiz/progress', data),
  clearQuizProgress: () => api.delete('/student/ai/quiz/progress'),
  generateBook: (data: { topic: string; courseId?: number }) =>
    api.post('/student/ai/picture-book/generate', data),
  getBooks: () => sGet('/student/ai/picture-books'),
  getFavoriteBooks: () => sGet('/student/ai/picture-books?favorite=1'),
  getBook: (id: number) => sGet(`/student/ai/picture-books/${id}`),
  toggleBookFavorite: (id: number) => api.post(`/student/ai/picture-books/${id}/favorite`),
  getLearningPath: () => sGet('/student/ai/learning-path'),
  getAIChatHistory: () => sGet('/student/ai/chat/history'),
  sendAIChat: (message: string, courseId?: number, topic?: string) =>
    api.post('/student/chat', { message, courseId, topic, scene: 'learning' }, { timeout: 90000 }),
  getCourseGuide: (courseId: number, topic?: string) =>
    api.post('/student/chat/guide', { courseId, topic }, { timeout: 90000 }),
  deleteChatMessage: (msgId: number) => api.delete(`/student/chat/${msgId}?scene=learning`),
  editChatMessage: (msgId: number, content: string) => api.put(`/student/chat/${msgId}?scene=learning`, { content }),
  clearChat: () => api.post('/student/chat/clear?scene=learning'),
  rollbackChat: () => api.post('/student/chat/rollback?scene=learning'),
  getMaterials: (courseId?: number) => sGet(`/student/ai/materials${courseId ? '?courseId=' + courseId : ''}`),
  getTeacherMaterials: () => sGet('/student/ai/teacher-materials'),
  getSuggestedQuestions: (courseId?: number, topic?: string) => {
    let url = '/student/ai/suggested-questions?'
    if (courseId) url += `courseId=${courseId}&`
    if (topic) url += `topic=${encodeURIComponent(topic)}`
    return sGet(url)
  },
}
