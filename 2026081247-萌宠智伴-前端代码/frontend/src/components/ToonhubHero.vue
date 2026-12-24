<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import type { CSSProperties } from 'vue'
import { ArrowRight, ChevronLeft, ChevronRight } from 'lucide-vue-next'

interface Figure {
  src: string
  bg: string
  panel: string
  alt: string
}

const IMAGES: Figure[] = [
  { src: '/images/characters/samoyed.webp', bg: '#F4845F', panel: '#F79B7F', alt: '白色萨摩耶幼犬' },
  { src: '/images/characters/pomeranian.webp', bg: '#6BBF7A', panel: '#85CC92', alt: '奶油色博美犬' },
  { src: '/images/characters/ginger-kitten.webp', bg: '#E882B4', panel: '#ED9DC4', alt: '橘色小猫' },
  { src: '/images/characters/black-puppy.webp', bg: '#6EB5FF', panel: '#8DC4FF', alt: '黑色幼犬' },
]

const DURATION = 650
const EASING = 'cubic-bezier(0.4,0,0.2,1)'

const activeIndex = ref(0)
const isAnimating = ref(false)
const isMobile = ref(false)

let lockTimer: number | undefined

const navigate = (direction: 'next' | 'prev') => {
  if (isAnimating.value) return
  isAnimating.value = true
  activeIndex.value =
    direction === 'next' ? (activeIndex.value + 1) % IMAGES.length : (activeIndex.value + IMAGES.length - 1) % IMAGES.length
  window.clearTimeout(lockTimer)
  lockTimer = window.setTimeout(() => {
    isAnimating.value = false
  }, DURATION)
}

const roleOf = (index: number) => {
  if (index === activeIndex.value) return 'center'
  if (index === (activeIndex.value + 3) % IMAGES.length) return 'left'
  if (index === (activeIndex.value + 1) % IMAGES.length) return 'right'
  return 'back'
}

const figureStyle = (index: number): CSSProperties => {
  const role = roleOf(index)
  const mobile = isMobile.value
  const base: CSSProperties = {
    position: 'absolute',
    aspectRatio: '0.6 / 1',
    transition: `transform ${DURATION}ms ${EASING}, filter ${DURATION}ms ${EASING}, opacity ${DURATION}ms ${EASING}, left ${DURATION}ms ${EASING}`,
    willChange: 'transform, filter, opacity',
  }

  if (role === 'center') {
    return {
      ...base,
      transform: `translateX(-50%) scale(${mobile ? 1.25 : 1.68})`,
      filter: 'none',
      opacity: 1,
      zIndex: 20,
      left: '50%',
      height: mobile ? '60%' : '92%',
      bottom: mobile ? '22%' : 0,
    }
  }

  if (role === 'back') {
    return {
      ...base,
      transform: 'translateX(-50%) scale(1)',
      filter: 'blur(4px)',
      opacity: 1,
      zIndex: 5,
      left: '50%',
      height: mobile ? '13%' : '22%',
      bottom: mobile ? '32%' : '12%',
    }
  }

  return {
    ...base,
    transform: 'translateX(-50%) scale(1)',
    filter: 'blur(2px)',
    opacity: 0.85,
    zIndex: 10,
    left: role === 'left' ? (mobile ? '20%' : '30%') : mobile ? '80%' : '70%',
    height: mobile ? '16%' : '28%',
    bottom: mobile ? '32%' : '12%',
  }
}

const rootStyle = computed<CSSProperties>(() => ({
  backgroundColor: IMAGES[activeIndex.value].bg,
  transition: `background-color ${DURATION}ms ${EASING}`,
  fontFamily: "'Inter', sans-serif",
}))

const haloStyle = computed<CSSProperties>(() => ({
  backgroundColor: IMAGES[activeIndex.value].panel,
  transition: `background-color ${DURATION}ms ${EASING}`,
}))

const grainStyle: CSSProperties = {
  position: 'absolute',
  inset: 0,
  zIndex: 50,
  pointerEvents: 'none',
  opacity: 0.4,
  backgroundImage:
    "url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 200 200'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='0.9' numOctaves='4' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='100%25' height='100%25' filter='url(%23n)' opacity='0.08'/%3E%3C/svg%3E\")",
  backgroundSize: '200px 200px',
  backgroundRepeat: 'repeat',
}

const syncViewport = () => {
  isMobile.value = window.innerWidth < 640
}

onMounted(() => {
  syncViewport()
  window.addEventListener('resize', syncViewport)
  IMAGES.forEach((item) => {
    const preloader = new Image()
    preloader.src = item.src
  })
})

onBeforeUnmount(() => {
  window.removeEventListener('resize', syncViewport)
  window.clearTimeout(lockTimer)
})
</script>

<template>
  <div class="toonhub" :style="rootStyle">
    <div class="toonhub-stage">
      <div class="halo" :style="haloStyle" aria-hidden="true"></div>
      <div class="vignette" aria-hidden="true"></div>
      <div :style="grainStyle" aria-hidden="true"></div>

      <div class="ghost" aria-hidden="true">3D SHAPE</div>

      <div class="brand">TOONHUB</div>

      <div class="carousel">
        <div v-for="(item, index) in IMAGES" :key="item.src" class="figure" :style="figureStyle(index)">
          <img :src="item.src" :alt="item.alt" draggable="false" />
        </div>
      </div>

      <div class="copy">
        <p class="copy-title">TOONHUB FIGURINES</p>
        <p class="copy-desc">
          挑一只喜欢的萌宠带回家，让它陪你写字、读课文、算算题。答对问题就能喂饱它，还能给它换上新装扮，一起慢慢长大。
        </p>
        <div class="nav-buttons">
          <button class="nav-btn" type="button" aria-label="上一只萌宠" @click="navigate('prev')">
            <ChevronLeft :size="26" :stroke-width="2.25" />
          </button>
          <button class="nav-btn" type="button" aria-label="下一只萌宠" @click="navigate('next')">
            <ChevronRight :size="26" :stroke-width="2.25" />
          </button>
        </div>
      </div>

      <router-link class="discover" to="/login">
        <span>DISCOVER IT</span>
        <ArrowRight class="discover-icon" :stroke-width="2.25" />
      </router-link>
    </div>
  </div>
</template>

<style scoped>
.toonhub {
  position: relative;
  width: 100%;
  overflow: hidden;
}

.toonhub-stage {
  position: relative;
  width: 100%;
  height: 100vh;
  overflow: hidden;
}

.halo {
  position: absolute;
  inset: 0;
  z-index: 1;
  pointer-events: none;
  -webkit-mask-image: radial-gradient(ellipse 58% 52% at 50% 52%, #000 0%, rgba(0, 0, 0, 0) 74%);
  mask-image: radial-gradient(ellipse 58% 52% at 50% 52%, #000 0%, rgba(0, 0, 0, 0) 74%);
}

.vignette {
  position: absolute;
  inset: 0;
  z-index: 4;
  pointer-events: none;
  background: radial-gradient(120% 95% at 50% 44%, rgba(0, 0, 0, 0) 56%, rgba(0, 0, 0, 0.18) 100%);
}

.ghost {
  position: absolute;
  left: 0;
  right: 0;
  top: 18%;
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 2;
  pointer-events: none;
  user-select: none;
  font-family: 'Anton', sans-serif;
  font-size: clamp(90px, 28vw, 380px);
  font-weight: 900;
  color: #ffffff;
  opacity: 1;
  line-height: 1;
  text-transform: uppercase;
  letter-spacing: -0.02em;
  white-space: nowrap;
}

.brand {
  position: absolute;
  top: 24px;
  left: 16px;
  z-index: 60;
  font-size: 12px;
  font-weight: 600;
  text-transform: uppercase;
  color: #ffffff;
  opacity: 0.9;
  letter-spacing: 0.18em;
}

.carousel {
  position: absolute;
  inset: 0;
  z-index: 3;
}

.figure img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: contain;
  object-position: bottom center;
  user-select: none;
  -webkit-user-drag: none;
}

.copy {
  position: absolute;
  bottom: 24px;
  left: 16px;
  z-index: 60;
  max-width: 320px;
}

.copy-title {
  margin: 0 0 8px;
  font-weight: 700;
  text-transform: uppercase;
  font-size: 16px;
  color: #ffffff;
  opacity: 0.95;
  letter-spacing: 0.02em;
  text-shadow: 0 2px 16px rgba(0, 0, 0, 0.18);
}

.copy-desc {
  display: none;
  margin: 0 0 16px;
  font-size: 12px;
  color: #ffffff;
  opacity: 0.85;
  line-height: 1.6;
  text-shadow: 0 2px 14px rgba(0, 0, 0, 0.16);
}

.nav-buttons {
  display: flex;
  gap: 12px;
}

.nav-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 48px;
  height: 48px;
  padding: 0;
  background: transparent;
  border: 2px solid #ffffff;
  border-radius: 9999px;
  color: #ffffff;
  cursor: pointer;
  transition: transform 150ms, background-color 150ms;
  -webkit-tap-highlight-color: transparent;
}

.nav-btn:hover {
  transform: scale(1.08);
  background-color: rgba(255, 255, 255, 0.12);
}

.discover {
  position: absolute;
  bottom: 24px;
  right: 16px;
  z-index: 60;
  display: flex;
  align-items: center;
  gap: 10px;
  font-family: 'Anton', sans-serif;
  font-size: clamp(20px, 4vw, 56px);
  font-weight: 400;
  color: #ffffff;
  opacity: 0.95;
  letter-spacing: -0.02em;
  line-height: 1;
  text-transform: uppercase;
  text-decoration: none;
  text-shadow: 0 2px 18px rgba(0, 0, 0, 0.16);
  transition: opacity 200ms;
}

.discover:hover {
  opacity: 1;
}

.discover-icon {
  width: 20px;
  height: 20px;
}

@media (min-width: 640px) {
  .brand {
    left: 32px;
  }

  .copy {
    bottom: 80px;
    left: 96px;
  }

  .copy-title {
    margin-bottom: 12px;
    font-size: 22px;
  }

  .copy-desc {
    display: block;
    margin-bottom: 20px;
    font-size: 14px;
  }

  .nav-btn {
    width: 64px;
    height: 64px;
  }

  .discover {
    bottom: 80px;
    right: 40px;
    gap: 14px;
  }

  .discover-icon {
    width: 32px;
    height: 32px;
  }
}
</style>
