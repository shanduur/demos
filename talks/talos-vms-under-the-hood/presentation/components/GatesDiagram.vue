<script setup lang="ts">
import { computed } from 'vue'
import { useSlideContext } from '@slidev/client'
import './diagram.css'

// Driven by the slide's click counter; the slide sets `clicks: 6`.
//   1..5  each gate turns green (F20-F24)
//   6     all gates open: the guest starts
const { $clicks } = useSlideContext()
const s = computed(() => $clicks.value)

const gates = [
  { name: 'virtqemud', detail: 'ext-virtqemud Running + Healthy', fact: 'F20' },
  { name: 'storage', detail: 'pool -> volume -> disk status Ready', fact: 'F21' },
  { name: 'content library', detail: 'backing volume mounted, image digest pinned', fact: 'F22' },
  { name: 'cloud-init seed', detail: 'only if guest.cloudInit is set', fact: 'F23' },
  { name: 'log volume', detail: 'LOG mount writable, for serial history', fact: 'F24' },
]
const ROW = 58
</script>

<template>
  <div class="dg">
    <svg viewBox="0 0 875 310" aria-label="Five gates before a guest starts">
      <defs>
        <marker id="gd-head" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto">
          <path d="M0,0 L10,5 L0,10 z" fill="#9a9a9a" />
        </marker>
      </defs>
      <g v-for="(g, i) in gates" :key="g.name">
        <rect
          x="0" :y="i * ROW + 6" width="520" height="46" rx="8"
          class="box" :class="s >= i + 1 ? 'teal hl fill-teal' : ''"
        />
        <circle cx="26" :cy="i * ROW + 29" r="9" :fill="s >= i + 1 ? 'var(--tc-teal)' : '#d4d4d4'" />
        <text x="48" :y="i * ROW + 34" class="bold">{{ g.name }}</text>
        <text x="200" :y="i * ROW + 34" class="muted" style="font-size: 14px">{{ g.detail }}</text>
        <path :d="`M520,${i * ROW + 29} C600,${i * ROW + 29} 600,150 660,150`" class="edge" />
      </g>
      <line x1="660" y1="150" x2="688" y2="150" class="edge" marker-end="url(#gd-head)" />

      <rect x="692" y="112" width="183" height="76" rx="10" class="box hl" :class="s >= 6 ? 'pink fill-pink' : ''" />
      <text x="783" y="142" text-anchor="middle" class="mono bold">Stage</text>
      <text x="783" y="168" text-anchor="middle" class="mono" :class="s >= 6 ? 'pink-t bold' : 'muted'">
        {{ s >= 6 ? 'ready' : 'pending' }}
      </text>
      <text x="783" y="215" text-anchor="middle" class="muted step" :class="{ on: s < 6 }" style="font-size: 13px">
        waits, never fails
      </text>
      <text x="783" y="215" text-anchor="middle" class="mono step pink-t" :class="{ on: s >= 6 }">DomainCreateXML</text>
    </svg>
  </div>
</template>
