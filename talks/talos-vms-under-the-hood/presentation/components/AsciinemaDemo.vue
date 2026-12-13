<script setup lang="ts">
import { onBeforeUnmount, ref, watch } from 'vue'
import { useIsSlideActive, useSlideContext } from '@slidev/client'
import * as AsciinemaPlayer from 'asciinema-player'
import 'asciinema-player/dist/bundle/asciinema-player.css'

// Plays public/<src> when the slide is shown and pauses at every marker in the cast.
// Each slide click resumes to the next marker; stepping back seeks to the previous one.
// The slide's `clicks` must equal the number of markers (demo.sh: one per `mark`).
const props = withDefaults(defineProps<{ src?: string }>(), { src: 'demo.cast' })

const isActive = useIsSlideActive()
const { $clicks, $renderContext } = useSlideContext()
const el = ref<HTMLElement>()
let player: AsciinemaPlayer.Player | undefined

function mount() {
  if (player || !el.value)
    return
  player = AsciinemaPlayer.create(`${import.meta.env.BASE_URL}${props.src}`, el.value, {
    // only the live presentation plays; overview, notes and export show the first frame
    autoPlay: $renderContext.value === 'slide',
    pauseOnMarkers: true,
    idleTimeLimit: 1.5,
    fit: 'both',
    controls: false,
    terminalFontFamily: 'var(--tc-font-mono)',
  })
}

function unmount() {
  player?.dispose()
  player = undefined
}

watch(isActive, active => (active ? mount() : unmount()), { flush: 'post' })
watch(el, () => isActive.value && mount())

watch($clicks, (now, before) => {
  if (!player)
    return
  if (now > before) {
    player.play()
  }
  else {
    player.seek(now === 0 ? 0 : { marker: now - 1 }).then(() => player?.pause())
  }
})

onBeforeUnmount(unmount)
</script>

<template>
  <div ref="el" class="ad" />
</template>

<style scoped>
.ad {
  width: 100%;
  height: 100%;
  border-radius: 8px;
  overflow: hidden;
}
</style>
