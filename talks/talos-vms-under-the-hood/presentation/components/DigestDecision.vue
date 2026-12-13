<script setup lang="ts">
import { computed } from 'vue'
import { useSlideContext } from '@slidev/client'
import './diagram.css'

// Driven by the slide's click counter; the slide sets `clicks: 4`.
//   1  two digests stored in the domain metadata               (F08, F61)
//   2  profile edit: Full changes, Configuration doesn't => keep (F62)
//   3  memory edit: both change => destroy + create             (F60, F62)
//   4  the catch: status still Ready, graceful reboot won't apply (F64, F66)
const { $clicks } = useSlideContext()
const s = computed(() => $clicks.value)

const cases = [
  { at: 2, edit: 'profile: host -> legacy', full: '!=', conf: '=', verdict: 'keep running; applies at next stop/start', cls: 'teal' },
  { at: 3, edit: 'memory: 512MiB -> 1GiB', full: '!=', conf: '!=', verdict: 'DomainDestroy + DomainCreateXML', cls: 'pink' },
]
</script>

<template>
  <div class="dg">
    <svg viewBox="0 0 875 330" aria-label="Which edits restart a running guest">
      <g class="step" :class="{ on: s >= 1 }">
        <rect x="0" y="0" width="425" height="70" rx="8" class="box blue hl" />
        <text x="16" y="26" class="mono bold">Full</text>
        <text x="16" y="52" class="muted" style="font-size: 14px">sha256 of the whole domain XML</text>
        <rect x="450" y="0" width="425" height="70" rx="8" class="box blue hl" />
        <text x="466" y="26" class="mono bold">Configuration</text>
        <text x="466" y="52" class="muted" style="font-size: 14px">same, minus machine type, CPU model, clock</text>
      </g>

      <g class="step" :class="{ on: s >= 2 }">
        <text x="0" y="104" class="muted bold">edit</text>
        <text x="330" y="104" text-anchor="middle" class="muted bold">Full</text>
        <text x="420" y="104" text-anchor="middle" class="muted bold">Conf.</text>
        <text x="470" y="104" class="muted bold">running guest</text>
      </g>
      <g v-for="(c, i) in cases" :key="c.edit" class="step" :class="{ on: s >= c.at }">
        <rect x="0" :y="116 + i * 60" width="875" height="48" rx="8" class="box hl" :class="[c.cls, `fill-${c.cls}`]" />
        <text x="16" :y="146 + i * 60" class="mono">{{ c.edit }}</text>
        <text x="330" :y="146 + i * 60" text-anchor="middle" class="bold">{{ c.full }}</text>
        <text x="420" :y="146 + i * 60" text-anchor="middle" class="bold">{{ c.conf }}</text>
        <text x="470" :y="146 + i * 60" class="bold" :class="`${c.cls}-t`">{{ c.verdict }}</text>
      </g>

      <g class="step" :class="{ on: s >= 4 }">
        <rect x="0" y="256" width="875" height="66" rx="8" class="box fill-grey" />
        <text x="16" y="282" class="bold">the catch: a deferred profile shows Stage=ready</text>
        <text x="16" y="306" class="muted" style="font-size: 14px">
          graceful reboot keeps the domain ⇒ still old profile · forced reboot or stop/start ⇒ new profile
        </text>
      </g>
    </svg>
  </div>
</template>
