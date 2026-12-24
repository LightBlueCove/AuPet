<template>
  <header class="topbar">
    <div class="topbar-inner">
      <button class="logo" type="button" aria-label="萌宠智伴" @click="emit('logo')">
        <img src="/images/brand/logo-mark-128.webp" alt="" />
      </button>
      <span class="top-meta">PET COMPANION — 2026</span>
      <nav class="top-links" aria-label="账号入口">
        <div class="segment" :class="{ 'is-sliding': slideFrom !== null }" :style="segmentStyle">
          <span class="segment-thumb" aria-hidden="true"></span>
          <router-link
            class="segment-item"
            :class="{ active: active === 'login' }"
            :aria-current="active === 'login' ? 'page' : undefined"
            to="/login"
          >
            登录
          </router-link>
          <router-link
            class="segment-item"
            :class="{ active: active === 'register' }"
            :aria-current="active === 'register' ? 'page' : undefined"
            to="/register"
          >
            注册
          </router-link>
        </div>
      </nav>
    </div>
  </header>
</template>

<script lang="ts">
/* 记录上一次停留的页签：登录/注册两个页面各自持有顶栏实例，
   跳转时新实例据此让高亮块从旧位置滑到新位置，形成连续过渡。 */
let previousActive: 'login' | 'register' | null = null
</script>

<script setup lang="ts">
import { computed } from 'vue'

const props = defineProps<{ active: 'login' | 'register' }>()

const emit = defineEmits<{
  (event: 'logo'): void
}>()

const slideFrom =
  previousActive !== null && previousActive !== props.active ? previousActive : null
previousActive = props.active

const segmentStyle = computed(() => ({
  '--to-x': props.active === 'login' ? '0%' : '100%',
  '--from-x': slideFrom === 'login' ? '0%' : '100%',
}))
</script>

<style scoped>
.topbar {
  position: relative;
  z-index: 30;
  display: flex;
  justify-content: center;
  padding: 20px 40px 0;
}
.topbar-inner {
  display: flex;
  align-items: center;
  gap: 14px;
  width: 100%;
  max-width: 1200px;
  padding: 8px 10px 8px 8px;
  border-radius: 999px;
  background: var(--glass);
  border: 1px solid var(--glass-line);
  backdrop-filter: blur(20px) saturate(150%);
  -webkit-backdrop-filter: blur(20px) saturate(150%);
  box-shadow: 0 18px 40px -30px var(--glass-shadow),
    inset 0 1px 0 var(--glass-highlight);
}
.logo {
  width: 34px;
  height: 34px;
  padding: 0;
  border: none;
  border-radius: 50%;
  background: #fffdf9;
  overflow: hidden;
  cursor: pointer;
  transition: transform 0.3s ease, box-shadow 0.3s ease;
  box-shadow: 0 6px 16px -8px var(--accent);
}
.logo img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
}
.logo:hover {
  transform: scale(1.06);
}
.top-meta {
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.28em;
  text-transform: uppercase;
  color: var(--text-soft);
}
.top-links {
  margin-left: auto;
}

/* ---------- 两段式切换控件 ---------- */
.segment {
  position: relative;
  display: flex;
  align-items: center;
  /* 3px + 28px + 3px = 34px，与 logo 同高，顶栏高度不变 */
  padding: 3px;
  border-radius: 999px;
  background: rgba(28, 42, 34, 0.075);
  box-shadow: inset 0 0 0 1px var(--input-line);
}
.segment-thumb {
  position: absolute;
  top: 3px;
  left: 3px;
  width: calc(50% - 3px);
  height: calc(100% - 6px);
  border-radius: 999px;
  background: #fff;
  box-shadow: 0 6px 16px -10px var(--glass-shadow),
    0 1px 2px rgba(60, 45, 32, 0.08), inset 0 1px 0 var(--glass-highlight);
  transform: translateX(var(--to-x, 0%));
  will-change: transform;
}
.segment.is-sliding .segment-thumb {
  animation: thumb-slide 0.42s cubic-bezier(0.22, 1, 0.36, 1) both;
}
.segment-item {
  position: relative;
  z-index: 1;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  height: 28px;
  padding: 0 16px;
  border-radius: 999px;
  font-size: 13px;
  font-weight: 600;
  line-height: 1;
  letter-spacing: 0.06em;
  /* 写死灰度：两个页面的 --text-soft 不同，会让切换时次要文字颜色跳一下 */
  color: rgba(28, 42, 34, 0.58);
  text-decoration: none;
  transition: color 0.22s ease;
}
.segment-item:hover {
  color: var(--text);
}
.segment-item.active {
  color: var(--text);
}
.segment-item:focus-visible {
  outline: 2px solid var(--accent);
  outline-offset: 2px;
}

@keyframes thumb-slide {
  from {
    transform: translateX(var(--from-x, 0%));
  }
  to {
    transform: translateX(var(--to-x, 0%));
  }
}

@media (max-width: 1080px) {
  .topbar {
    padding: 16px 28px 0;
  }
}

@media (max-width: 720px) {
  .topbar {
    padding: 12px 14px 0;
  }
  .topbar-inner {
    gap: 8px;
    padding: 6px 8px 6px 6px;
  }
  .top-meta {
    display: none;
  }
  .segment-item {
    padding: 0 12px;
  }
}

@media (prefers-reduced-motion: reduce) {
  .logo {
    transition: none;
  }
  .segment.is-sliding .segment-thumb {
    animation: none;
  }
  .segment-item {
    transition: none;
  }
}
</style>
