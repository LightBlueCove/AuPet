import { createRouter, createWebHistory } from 'vue-router'
import { useAppStore } from '../stores/app'

const routes = [
  {
    path: '/',
    name: 'Landing',
    component: () => import('../components/ToonhubHero.vue'),
  },
  {
    path: '/login',
    name: 'Login',
    component: () => import('../views/auth/Login.vue'),
  },
  {
    path: '/register',
    name: 'Register',
    component: () => import('../views/auth/Register.vue'),
  },
  {
    path: '/student',
    component: () => import('../views/student/Layout.vue'),
    meta: { roles: ['student'] },
    children: [
      { path: '', name: 'StudentHome', component: () => import('../views/student/Home.vue') },
      { path: 'my-pet', name: 'MyPet', component: () => import('../views/student/MyPet.vue') },
      { path: 'ai-learning', name: 'AILearning', component: () => import('../views/student/AILearning.vue') },
      // 我的问题：侧栏「学习」分组里的独立入口，也可从研习台与首页进入
      { path: 'questions', name: 'StudentQuestions', component: () => import('../views/student/Questions.vue') },
      { path: 'ai-companion', name: 'AICompanion', component: () => import('../views/student/AICompanion.vue') },
      { path: 'growth-diary', name: 'GrowthDiary', component: () => import('../views/student/GrowthDiary.vue') },
      { path: 'tasks', name: 'StudentTasks', component: () => import('../views/student/Tasks.vue') },
      { path: 'settings', name: 'StudentSettings', component: () => import('../views/student/Settings.vue') },
    ],
  },
  {
    path: '/teacher',
    component: () => import('../views/teacher/Layout.vue'),
    meta: { roles: ['teacher'] },
    children: [
      { path: '', name: 'TeacherHome', meta: { title: '工作台', icon: 'DataBoard' }, component: () => import('../views/teacher/Home.vue') },
      { path: 'points', name: 'TeacherPoints', meta: { title: '经验管理', icon: 'Coin' }, component: () => import('../views/teacher/PointManagement.vue') },
      { path: 'classes', name: 'ClassManagement', meta: { title: '班级管理', icon: 'School' }, component: () => import('../views/teacher/ClassManagement.vue') },
      { path: 'group-roles', name: 'GroupRoleManagement', meta: { title: '群体智能角色管理', icon: 'UserFilled' }, component: () => import('../views/teacher/GroupRoleManagement.vue') },
      { path: 'role-network', name: 'RoleNetwork', meta: { title: '群体智能角色网络', icon: 'Connection' }, component: () => import('../views/teacher/RoleNetwork.vue') },
      { path: 'intervention', name: 'Intervention', meta: { title: '干预管理', icon: 'WarningFilled' }, component: () => import('../views/teacher/Intervention.vue') },
      { path: 'forum', name: 'TeacherForum', meta: { title: '交流论坛', icon: 'ChatDotRound' }, component: () => import('../views/teacher/Forum.vue') },
      { path: 'materials', name: 'TeacherMaterials', meta: { title: '资料管理', icon: 'FolderOpened' }, component: () => import('../views/teacher/MaterialUpload.vue') },
      { path: 'ai-board', name: 'TeacherAIBoard', meta: { title: 'AI 学习看板', icon: 'DataAnalysis' }, component: () => import('../views/teacher/AIBoard.vue') },
      { path: 'ai-chat-monitor', name: 'TeacherAIChatMonitor', meta: { title: '对话查看与关注', icon: 'ChatLineRound' }, component: () => import('../views/teacher/AIChatMonitor.vue') },
      { path: 'ai-course-content', name: 'TeacherAICourseContent', meta: { title: 'AI 课程内容', icon: 'Notebook' }, component: () => import('../views/teacher/AICourseContent.vue') },
    ],
  },
  {
    path: '/admin',
    component: () => import('../views/admin/Layout.vue'),
    meta: { roles: ['admin'] },
    children: [
      { path: '', name: 'AdminHome', meta: { title: '首页', icon: 'DataBoard' }, component: () => import('../views/admin/Home.vue') },
      { path: 'students', name: 'AdminStudents', meta: { title: '学生管理', icon: 'UserFilled' }, component: () => import('../views/admin/StudentManagement.vue') },
      { path: 'teachers', name: 'AdminTeachers', meta: { title: '教师管理', icon: 'Avatar' }, component: () => import('../views/admin/TeacherManagement.vue') },
      { path: 'daily-forum', name: 'DailyForum', meta: { title: '论坛管理', icon: 'ChatDotRound' }, component: () => import('../views/admin/DailyForum.vue') },
      // 学科论坛已并入日常论坛（同页双 tab），旧地址保留跳转
      { path: 'subject-forum', redirect: '/admin/daily-forum' },
      // 经验概览已并入管理首页，旧地址保留跳转
      { path: 'points', redirect: '/admin' },
      { path: 'ai-courses', name: 'AdminAICourses', meta: { title: 'AI 课程库', icon: 'Collection' }, component: () => import('../views/admin/AICourseLibrary.vue') },
      { path: 'ai-overview', name: 'AdminAIOverview', meta: { title: 'AI 使用总览', icon: 'TrendCharts' }, component: () => import('../views/admin/AIOverview.vue') },
      { path: 'ai-reviews', name: 'AdminAIReviews', meta: { title: 'AI 内容审核', icon: 'Checked' }, component: () => import('../views/admin/AIReview.vue') },
    ],
  },
  { path: '/:pathMatch(.*)*', redirect: '/login' },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

router.beforeEach((to, _from, next) => {
  const store = useAppStore()
  store.load()
  const token = store.token
  const user = store.user

  if (to.meta.roles && !token) {
    return next('/login')
  }

  if (to.meta.roles && user && !(to.meta.roles as string[]).includes(user.role)) {
    return next(`/${user.role}`)
  }

  if ((to.path === '/login' || to.path === '/register') && token && user) {
    return next(`/${user.role}`)
  }

  next()
})

export default router
