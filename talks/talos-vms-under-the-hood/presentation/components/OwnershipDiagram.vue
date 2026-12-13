<script setup lang="ts">
import { computed } from 'vue'
import { useSlideContext } from '@slidev/client'
import './diagram.css'

// Driven by the slide's click counter; the slide sets `clicks: 5`.
//   1  identity: UUID = hash(machine UUID, name)                 (F42)
//   2  ownership needs the metadata too                          (F43)
//   3  a domain someone else made is never touched               (F44)
//   4  teardown: finalizers released in order                    (F45, F46)
//   5  what survives: volumes yes, seed ISO no                   (F49-F51)
const { $clicks } = useSlideContext()
const s = computed(() => $clicks.value)

const holds = [
  { name: 'domain destroyed', sub: 'DomainDestroy' },
  { name: 'disk + volume holds', sub: 'one finalizer per disk' },
  { name: 'seed hold', sub: 'CloudInitStatus' },
  { name: 'DomainSpec claim', sub: 'spec can be destroyed' },
]
</script>

<template>
  <div class="dg">
    <svg viewBox="0 0 875 330" aria-label="Domain identity, ownership and ordered teardown">
      <defs>
        <marker id="od-head" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto">
          <path d="M0,0 L10,5 L0,10 z" fill="#9a9a9a" />
        </marker>
      </defs>

      <text x="0" y="16" class="muted bold">is it ours?</text>
      <g class="step" :class="{ on: s >= 1 }">
        <rect x="0" y="30" width="400" height="58" rx="8" class="box teal hl" />
        <text x="16" y="54" class="mono">uuid == hash(machine UUID, name)</text>
        <text x="16" y="76" class="muted" style="font-size: 13px">same name on another node ⇒ different UUID</text>
      </g>
      <g class="step" :class="{ on: s >= 2 }">
        <text x="200" y="110" text-anchor="middle" class="bold teal-t">AND</text>
        <rect x="0" y="120" width="400" height="58" rx="8" class="box teal hl" />
        <text x="16" y="144" class="mono">&lt;talos:definition&gt; in metadata</text>
        <text x="16" y="166" class="muted" style="font-size: 13px">the name prefix proves nothing</text>
      </g>
      <g class="step" :class="{ on: s >= 3 }">
        <rect x="0" y="200" width="400" height="58" rx="8" class="box fill-grey" />
        <text x="16" y="224" class="mono">someone-else's domain</text>
        <text x="16" y="246" class="muted" style="font-size: 13px">"refusing to adopt unclaimed domain": left alone</text>
      </g>

      <text x="470" y="16" class="muted bold">teardown order</text>
      <g v-for="(h, i) in holds" :key="h.name" class="step" :class="{ on: s >= 4 }" :style="{ transitionDelay: `${i * 200}ms` }">
        <rect x="470" :y="30 + i * 58" width="405" height="44" rx="8" class="box pink" />
        <text x="486" :y="57 + i * 58" class="bold">{{ i + 1 }}. {{ h.name }}</text>
        <text x="860" :y="57 + i * 58" text-anchor="end" class="mono muted">{{ h.sub }}</text>
      </g>

      <g class="step" :class="{ on: s >= 5 }">
        <rect x="0" y="276" width="875" height="48" rx="8" class="box fill-pink" />
        <text x="16" y="306" class="bold">volumes: never deleted (no StorageVolDelete anywhere)</text>
        <text x="860" y="306" text-anchor="end" class="bold pink-t">seed ISOs: deleted</text>
      </g>
    </svg>
  </div>
</template>
