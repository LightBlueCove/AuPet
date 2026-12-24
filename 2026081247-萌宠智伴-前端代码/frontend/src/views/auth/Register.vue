<template>
  <div class="poster" @mousemove="trackPointer">
    <!-- 柔和背景：雾面光斑 + 极淡点阵 -->
    <div ref="backdropRef" class="deco">
      <div class="blob blob-a"></div>
      <div class="blob blob-b"></div>
      <div class="blob blob-c"></div>
      <div class="grain"></div>
      <div class="cursor-glow"></div>
    </div>

    <!-- 顶栏：毛玻璃胶囊 -->
    <AuthTopbar active="register" @logo="focusUsername" />

    <main class="stage">
      <section class="copy">
        <p class="kicker rise" style="--d: 0.04s">JOIN PET COMPANION / 2026</p>

        <div class="rise" style="--d: 0.1s">
          <h1 class="title">萌宠<span>智伴</span></h1>
        </div>

        <p class="tagline rise" style="--d: 0.18s">
          从今天起，有个小家伙陪你一起长大。
        </p>

        <p class="lead rise" style="--d: 0.24s">
          给自己起个名字，选好身份，就能领养属于你的学习伙伴。
          每天陪它答题、读课文，它会记得你的每一次进步。
        </p>

        <div class="rise" style="--d: 0.3s">
          <div class="pet-say">
            <span class="pet-face">
              <img src="/images/pets/cat1.jpg" alt="宠物" />
            </span>
            <span class="pet-tag">它说：很高兴认识你！</span>
          </div>
        </div>
      </section>

      <div class="card-slot rise" style="--d: 0.22s">
        <section class="panel">
          <img class="panel-mark" src="/images/brand/logo-mark-512.webp" alt="萌宠智伴" />
          <p class="panel-eyebrow">GET STARTED</p>
          <h2 class="panel-title">注册账号</h2>
          <p class="panel-sub">加入宠物养成系统，开启成长之旅</p>

          <div class="form">
            <div class="field">
              <label for="reg-username">用户名</label>
              <input
                id="reg-username"
                ref="usernameRef"
                v-model="form.username"
                type="text"
                placeholder="请输入用户名"
              />
            </div>

            <div class="field">
              <label for="reg-name">姓名</label>
              <input
                id="reg-name"
                v-model="form.name"
                type="text"
                placeholder="请输入真实姓名"
              />
            </div>

            <div class="field">
              <label>身份</label>
              <div class="role-options">
                <label v-for="role in roles" :key="role.value" class="role-label">
                  <input
                    type="radio"
                    v-model="form.role"
                    :value="role.value"
                    name="role"
                  />
                  <span class="role-body">
                    <span class="role-icon" aria-hidden="true">
                      <svg v-if="role.value === 'student'" viewBox="0 0 24 24">
                        <path d="M3 9l9-4 9 4-9 4-9-4Z" />
                        <path d="M7 11.5V16c0 1.2 2.2 2.5 5 2.5s5-1.3 5-2.5v-4.5" />
                      </svg>
                      <svg v-else-if="role.value === 'teacher'" viewBox="0 0 24 24">
                        <path d="M4 5h7a2 2 0 0 1 2 2v12a2 2 0 0 0-2-2H4V5Z" />
                        <path d="M20 5h-7a2 2 0 0 0-2 2v12a2 2 0 0 1 2-2h7V5Z" />
                      </svg>
                      <svg v-else viewBox="0 0 24 24">
                        <path d="M12 3l7 3v5c0 4.4-3 7.6-7 9-4-1.4-7-4.6-7-9V6l7-3Z" />
                        <path d="M9 12l2 2 4-4" />
                      </svg>
                    </span>
                    <span class="role-text">{{ role.label }}</span>
                    <span class="role-check" aria-hidden="true">✓</span>
                  </span>
                </label>
              </div>
            </div>

            <div class="field">
              <label for="reg-password">密码</label>
              <input
                id="reg-password"
                v-model="form.password"
                type="password"
                placeholder="请输入密码"
              />
            </div>

            <div class="field">
              <label for="reg-confirm">确认密码</label>
              <input
                id="reg-confirm"
                v-model="form.confirmPassword"
                type="password"
                placeholder="请确认密码"
              />
            </div>

            <div class="field checkbox-group">
              <label class="consent">
                <input type="checkbox" v-model="parentConsent" />
                <span>我已阅读并同意学生心理健康检测相关说明，作业需要家长知情与授权</span>
              </label>
            </div>

            <button
              class="btn-solid"
              type="button"
              :disabled="loading"
              @click="handleRegister"
            >
              {{ loading ? '注册中...' : '立即注册' }}
            </button>

            <p class="login-link">
              已有账号？ <router-link to="/login">立即登录</router-link>
            </p>

            <p class="legal">
              点击注册，视为您同意我们的 <a href="#">《使用条款》</a> 与
              <a href="#">《隐私政策》</a>。
            </p>
          </div>
        </section>
      </div>
    </main>
  </div>
</template>

<script setup lang="ts">
import { reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { authApi } from '../../api/auth'
import AuthTopbar from '../../components/AuthTopbar.vue'

const router = useRouter()

const form = reactive({
  username: '',
  name: '',
  password: '',
  confirmPassword: '',
  role: 'student',
})
const parentConsent = ref(false)
const loading = ref(false)

const roles = [
  { label: '学生', value: 'student' },
  { label: '教师', value: 'teacher' },
  { label: '管理员', value: 'admin' },
]

const usernameRef = ref<HTMLInputElement | null>(null)
const backdropRef = ref<HTMLElement | null>(null)
const prefersReduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches

let pointerFrame = 0

function focusUsername() {
  usernameRef.value?.focus()
}

function trackPointer(event: MouseEvent) {
  if (prefersReduced || !backdropRef.value) return
  const x = event.clientX
  const y = event.clientY
  if (pointerFrame) return
  pointerFrame = requestAnimationFrame(() => {
    backdropRef.value?.style.setProperty('--mx', `${x}px`)
    backdropRef.value?.style.setProperty('--my', `${y}px`)
    pointerFrame = 0
  })
}

async function handleRegister() {
  if (!form.username || !form.name || !form.password || !form.confirmPassword) {
    ElMessage.warning('请填写完整信息')
    return
  }
  if (form.password !== form.confirmPassword) {
    ElMessage.warning('两次输入的密码不一致')
    return
  }
  if (!parentConsent.value) {
    ElMessage.warning('请先勾选"我已阅读并同意学生心理健康检测相关说明，作业需要家长知情与授权"')
    return
  }
  loading.value = true
  try {
    await authApi.register({
      username: form.username,
      name: form.name,
      password: form.password,
      role: form.role,
    })
    ElMessage.success('注册成功，请登录')
    router.push('/login')
  } catch {
    // error handled by interceptor
  } finally {
    loading.value = false
  }
}
</script>

<style scoped>
.poster {
  --font-body: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', 'PingFang SC',
    'Microsoft YaHei', sans-serif;
  color-scheme: light;
  --bg: #f1eadf;
  --text: #1c2a22;
  --text-soft: rgba(28, 42, 34, 0.78);
  --rule: rgba(28, 42, 34, 0.12);
  --accent: #b86f5c;
  --accent-soft: rgba(184, 111, 92, 0.14);
  --blue: #3f708f;
  --gold: #bf9746;
  --glass: rgba(255, 252, 246, 0.6);
  --glass-line: rgba(255, 255, 255, 0.85);
  --glass-highlight: rgba(255, 255, 255, 0.95);
  --glass-shadow: rgba(60, 45, 32, 0.34);
  --card: rgba(255, 252, 246, 0.64);
  --card-line: rgba(255, 255, 255, 0.88);
  --card-text: #1c2a22;
  --card-muted: #5c4f47;
  --label: #574a43;
  --role-accent: #a87468;
  --role-fill: #f0e7e2;
  --input-bg: rgba(255, 253, 249, 0.64);
  --input-line: rgba(28, 42, 34, 0.14);
  --placeholder: rgba(28, 42, 34, 0.48);
  --btn-bg: #1c2a22;
  --btn-text: #f7f1e7;
  --blob-a: rgba(246, 158, 118, 0.68);
  --blob-b: rgba(112, 170, 226, 0.56);
  --blob-c: rgba(246, 196, 84, 0.52);
  --dots: rgba(28, 42, 34, 0.055);
  --glow-cursor: rgba(184, 111, 92, 0.1);

  position: relative;
  display: flex;
  flex-direction: column;
  min-height: 100vh;
  background: var(--bg);
  color: var(--text);
  font-family: var(--font-body);
  overflow-x: hidden;
  isolation: isolate;
}

/* ---------- 背景层 ---------- */
.deco {
  position: absolute;
  inset: 0;
  z-index: 0;
  overflow: hidden;
  pointer-events: none;
}

.blob {
  position: absolute;
  border-radius: 50%;
  filter: blur(90px);
  will-change: transform;
}
.blob-a {
  width: 46vw;
  height: 46vw;
  top: -16vw;
  left: -10vw;
  background: var(--blob-a);
  animation: drift-a 30s ease-in-out infinite alternate;
}
.blob-b {
  width: 40vw;
  height: 40vw;
  right: -8vw;
  top: 6vh;
  background: var(--blob-b);
  animation: drift-b 36s ease-in-out infinite alternate;
}
.blob-c {
  width: 34vw;
  height: 34vw;
  left: 24vw;
  bottom: -14vw;
  background: var(--blob-c);
  animation: drift-a 42s ease-in-out infinite alternate-reverse;
}

.grain {
  position: absolute;
  inset: 0;
  background-image: radial-gradient(var(--dots) 1px, transparent 1px);
  background-size: 22px 22px;
  -webkit-mask-image: radial-gradient(ellipse 80% 70% at 50% 40%, #000 10%, transparent 78%);
  mask-image: radial-gradient(ellipse 80% 70% at 50% 40%, #000 10%, transparent 78%);
}

.cursor-glow {
  position: absolute;
  inset: 0;
  background: radial-gradient(
    520px circle at var(--mx, 50%) var(--my, 40%),
    var(--glow-cursor),
    transparent 68%
  );
}

/* ---------- 主舞台 ---------- */
.stage {
  position: relative;
  z-index: 10;
  flex: 1;
  display: grid;
  grid-template-columns: 1.02fr 0.98fr;
  align-items: center;
  gap: 58px;
  width: 100%;
  max-width: 1200px;
  margin: 0 auto;
  padding: 28px 40px 30px;
  animation: page-in 0.44s cubic-bezier(0.22, 1, 0.36, 1) both;
}

.copy {
  position: relative;
}

.kicker {
  display: flex;
  align-items: center;
  gap: 10px;
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.3em;
  text-transform: uppercase;
  color: var(--text-soft);
}
.kicker::before {
  content: '';
  width: 22px;
  height: 2px;
  border-radius: 2px;
  background: linear-gradient(90deg, var(--accent), var(--gold) 55%, var(--blue));
}

.title {
  margin: 16px 0 0 -4px;
  font-size: clamp(2.6rem, 6.6vw, 6.4rem);
  font-weight: 900;
  line-height: 1;
  letter-spacing: 0.02em;
  color: var(--text);
}
.title span {
  color: var(--accent);
}

.tagline {
  margin-top: 22px;
  font-size: 16px;
  line-height: 1.6;
  color: var(--text-soft);
}

.lead {
  max-width: 420px;
  margin-top: 12px;
  font-size: 14.5px;
  line-height: 1.9;
  color: var(--text-soft);
}

.pet-say {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-top: 28px;
}
.pet-face {
  flex: 0 0 auto;
  width: 46px;
  height: 46px;
  border: 1px solid var(--glass-line);
  border-radius: 50%;
  background: #fff;
  overflow: hidden;
  box-shadow: 0 10px 24px -14px var(--glass-shadow);
}
.pet-face img {
  display: block;
  width: 100%;
  height: 100%;
  border-radius: 50%;
  object-fit: cover;
  transform: scale(1.55);
  transform-origin: 42% 52%;
}
.pet-tag {
  font-size: 13.5px;
  color: var(--text-soft);
}

/* ---------- 毛玻璃注册卡 ---------- */
.card-slot {
  justify-self: end;
  width: 100%;
  max-width: 416px;
}

.panel {
  position: relative;
  padding: 24px 28px 18px;
  border-radius: 24px;
  background: var(--card);
  border: 1px solid var(--card-line);
  backdrop-filter: blur(28px) saturate(160%);
  -webkit-backdrop-filter: blur(28px) saturate(160%);
  box-shadow: 0 40px 80px -46px var(--glass-shadow),
    0 12px 32px -24px var(--glass-shadow), inset 0 1px 0 var(--glass-highlight);
}
.panel::before {
  content: '';
  position: absolute;
  top: 0;
  left: 15%;
  right: 15%;
  height: 2px;
  border-radius: 2px;
  background: linear-gradient(
    90deg,
    transparent,
    var(--accent) 22%,
    var(--gold) 52%,
    var(--blue) 78%,
    transparent
  );
  opacity: 0.85;
}
.panel-eyebrow {
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.28em;
  text-transform: uppercase;
  color: var(--card-muted);
}
.panel-mark {
  display: block;
  width: 72px;
  height: 72px;
  margin-bottom: 14px;
  border-radius: 16px;
  box-shadow: 0 16px 28px -22px var(--glass-shadow);
}
.panel-title {
  margin: 8px 0 0;
  font-size: 28px;
  font-weight: 700;
  letter-spacing: 0.01em;
  line-height: 1.2;
  color: var(--card-text);
}
.panel-sub {
  margin-top: 6px;
  font-size: 13.5px;
  line-height: 1.5;
  color: var(--card-muted);
}

.form {
  margin-top: 14px;
}
.field + .field {
  margin-top: 10px;
}
.field > label:not(.consent) {
  display: block;
  margin-bottom: 7px;
  font-size: 13px;
  font-weight: 600;
  line-height: 1.5;
  letter-spacing: 0.02em;
  color: var(--label);
}
.field input[type='text'],
.field input[type='password'] {
  width: 100%;
  padding: 12px 14px;
  border: 1px solid var(--input-line);
  border-radius: 12px;
  background: var(--input-bg);
  color: var(--card-text);
  font-family: inherit;
  font-size: 15.5px;
  line-height: 1.5;
  transition: border-color 0.2s ease, box-shadow 0.2s ease, background 0.2s ease;
}
.field input[type='text']::placeholder,
.field input[type='password']::placeholder {
  color: var(--placeholder);
}
.field input[type='text']:focus,
.field input[type='password']:focus {
  outline: none;
  border-color: var(--accent);
  background: var(--card);
  box-shadow: 0 0 0 3px var(--accent-soft);
}

.role-options {
  display: flex;
  gap: 12px;
}
.role-label {
  position: relative;
  flex: 1 1 0;
  min-width: 0;
  cursor: pointer;
}
.role-label input {
  position: absolute;
  inset: 0;
  z-index: 2;
  width: 100%;
  height: 100%;
  margin: 0;
  opacity: 0;
  cursor: pointer;
}
.role-body {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  min-height: 64px;
  padding: 10px 8px;
  border: 1px solid var(--input-line);
  border-radius: 14px;
  background: rgba(255, 255, 255, 0.16);
  transition: border-color 0.2s ease, background 0.2s ease, transform 0.2s ease,
    box-shadow 0.2s ease;
}
.role-icon {
  display: flex;
  flex: 0 0 auto;
  width: 17px;
  height: 17px;
  color: rgba(28, 42, 34, 0.7);
  transition: color 0.2s ease;
}
.role-icon svg {
  width: 100%;
  height: 100%;
  fill: none;
  stroke: currentColor;
  stroke-width: 1.6;
  stroke-linecap: round;
  stroke-linejoin: round;
}
.role-text {
  font-size: 14.5px;
  font-weight: 500;
  line-height: 1.4;
  color: rgba(28, 42, 34, 0.7);
  transition: color 0.2s ease, font-weight 0.2s ease;
}
.role-check {
  position: absolute;
  top: -8px;
  right: -8px;
  display: grid;
  place-items: center;
  width: 20px;
  height: 20px;
  border-radius: 50%;
  background: var(--role-accent);
  color: #fff;
  font-size: 11px;
  font-weight: 700;
  line-height: 1;
  opacity: 0;
  transform: scale(0.6);
  box-shadow: 0 4px 10px -4px rgba(168, 116, 104, 0.6);
  transition: opacity 0.2s ease, transform 0.2s ease;
}
.role-label:hover .role-body {
  background: rgba(168, 116, 104, 0.05);
  border-color: rgba(168, 116, 104, 0.32);
}
.role-label:hover .role-text {
  color: var(--card-text);
}
.role-label:hover .role-icon {
  color: var(--card-text);
}
.role-label input:checked + .role-body {
  padding: 9px 7px;
  border: 2px solid var(--role-accent);
  background: var(--role-fill);
  transform: translateY(-2px);
  box-shadow: 0 12px 24px -16px rgba(168, 116, 104, 0.55),
    0 0 0 4px rgba(168, 116, 104, 0.06);
}
.role-label input:checked + .role-body .role-text {
  color: var(--card-text);
  font-weight: 700;
}
.role-label input:checked + .role-body .role-icon {
  color: var(--card-text);
}
.role-label input:checked + .role-body .role-check {
  opacity: 1;
  transform: scale(1);
}
.role-label input:focus-visible + .role-body {
  box-shadow: 0 0 0 3px var(--accent-soft);
}

.checkbox-group {
  margin-top: 12px;
}
.consent {
  display: flex;
  gap: 9px;
  font-size: 12.5px;
  line-height: 1.6;
  color: var(--card-muted);
  cursor: pointer;
}
.consent input {
  appearance: none;
  -webkit-appearance: none;
  flex: 0 0 auto;
  width: 18px;
  height: 18px;
  margin-top: 1px;
  border: 1px solid var(--input-line);
  border-radius: 5px;
  background: var(--input-bg);
  cursor: pointer;
  position: relative;
  transition: background 0.2s ease, border-color 0.2s ease;
}
.consent input:checked {
  background: var(--accent);
  border-color: var(--accent);
}
.consent input:checked::after {
  content: '✓';
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
  font-size: 11px;
  font-weight: 700;
  color: #fff;
}

.btn-solid {
  width: 100%;
  margin-top: 14px;
  padding: 14px;
  border: none;
  border-radius: 12px;
  background: var(--btn-bg);
  color: var(--btn-text);
  font-family: inherit;
  font-size: 16px;
  font-weight: 600;
  letter-spacing: 0.03em;
  cursor: pointer;
  box-shadow: 0 18px 34px -22px var(--glass-shadow);
  transition: transform 0.25s ease, box-shadow 0.25s ease;
}
.btn-solid:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow: 0 22px 40px -20px var(--glass-shadow);
}
.btn-solid:active:not(:disabled) {
  transform: translateY(0);
}
.btn-solid:disabled {
  opacity: 0.6;
  cursor: not-allowed;
}

.login-link {
  margin-top: 10px;
  text-align: center;
  font-size: 12.5px;
  line-height: 1.5;
  color: var(--card-muted);
}
.login-link a {
  color: var(--accent);
  text-decoration: none;
  font-weight: 600;
}
.legal {
  margin-top: 6px;
  text-align: center;
  font-size: 12.5px;
  line-height: 1.6;
  color: var(--card-muted);
}
.legal a {
  color: var(--accent);
  text-decoration: none;
}

/* ---------- 动效 ---------- */
.rise {
  animation: rise-in 0.9s cubic-bezier(0.22, 1, 0.36, 1) both;
  animation-delay: var(--d, 0s);
}

@keyframes page-in {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}
@keyframes rise-in {
  from {
    opacity: 0;
    transform: translateY(18px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}
@keyframes drift-a {
  from {
    transform: translate3d(0, 0, 0) scale(1);
  }
  to {
    transform: translate3d(4vw, 4vh, 0) scale(1.1);
  }
}
@keyframes drift-b {
  from {
    transform: translate3d(0, 0, 0) scale(1.06);
  }
  to {
    transform: translate3d(-4vw, -3vh, 0) scale(1);
  }
}

/* ---------- 响应式 ---------- */
@media (max-width: 1080px) {
  .stage {
    grid-template-columns: 1fr;
    gap: 40px;
    padding: 40px 28px 52px;
    justify-items: stretch;
  }
  .card-slot {
    justify-self: start;
    max-width: 452px;
  }
}

@media (max-width: 720px) {
  .stage {
    padding: 28px 18px 40px;
    gap: 30px;
  }
  .title {
    margin-left: 0;
  }
  .tagline {
    margin-top: 18px;
  }
  .panel {
    padding: 24px 20px 20px;
    border-radius: 20px;
  }
}

@media (max-width: 420px) {
  .stage {
    padding: 24px 14px 36px;
  }
  .panel {
    padding: 22px 16px 18px;
  }
  .role-options {
    gap: 8px;
  }
  .role-body {
    padding: 9px 5px;
  }
  .role-label input:checked + .role-body {
    padding: 8px 4px;
  }
}

@media (prefers-reduced-motion: reduce) {
  .stage,
  .rise,
  .blob {
    animation: none;
  }
}
</style>
