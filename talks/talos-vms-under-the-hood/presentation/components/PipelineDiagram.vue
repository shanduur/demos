<script setup lang="ts">
import { computed } from 'vue'
import { useSlideContext } from '@slidev/client'
import './diagram.css'

// Driven by the slide's click counter; the slide sets `clicks: 4`.
//   1  config is validated and projected into VirtualMachineSpec      (F01-F05)
//   2  pure translation into VirtualMachineDomainSpec XML             (F06)
//   3  the boundary: only VirtualMachineController touches virtqemud (F07, F09, F40)
//   4  what the libvirt client injects at start                       (F08)
const { $clicks } = useSlideContext()
const s = computed(() => $clicks.value)

const W = 150
const H = 74
const Y = 62
// controller names live in the speaker notes; titles are split to fit the boxes
const nodes = [
  { x: 0, title: ['VirtualMachine', 'Config'], sub: 'machine config doc', cls: 'purple', at: 0 },
  { x: 180, title: ['VirtualMachine', 'Spec'], sub: 'typed desired state', cls: 'teal', at: 1 },
  { x: 360, title: ['VirtualMachine', 'DomainSpec'], sub: 'rendered XML', cls: 'teal', at: 2 },
  { x: 545, title: ['VirtualMachine', 'Controller'], sub: 'no outputs', cls: 'pink', at: 3 },
  { x: 725, title: ['virtqemud'], sub: 'qemu:///system', cls: 'pink', at: 3 },
]
const edges = [
  { from: 0, label: 'Validate()', at: 1 },
  { from: 1, label: '', at: 2 },
  { from: 2, label: '', at: 3 },
  { from: 3, label: 'DomainCreateXML', at: 3 },
]
</script>

<template>
  <div class="dg">
    <svg viewBox="0 0 875 330" aria-label="From VirtualMachineConfig to a running libvirt domain">
      <defs>
        <marker id="pd-head" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto">
          <path d="M0,0 L10,5 L0,10 z" fill="#9a9a9a" />
        </marker>
      </defs>

      <g class="step" :class="{ on: s >= 3 }">
        <rect x="-8" y="20" width="528" height="140" rx="10" class="fill-teal" />
        <text x="4" y="40" class="teal-t bold">pure translation: no libvirt calls</text>
        <rect x="530" y="20" width="353" height="140" rx="10" class="fill-pink" />
        <text x="542" y="40" class="pink-t bold">side effects</text>
        <line x1="525" y1="14" x2="525" y2="170" stroke="var(--tc-pink)" stroke-width="2" stroke-dasharray="6 5" />
      </g>

      <g v-for="(e, i) in edges" :key="`e${i}`" class="step" :class="{ on: s >= e.at }">
        <line
          :x1="nodes[e.from].x + W" :y1="Y + H / 2" :x2="nodes[e.from + 1].x - 2" :y2="Y + H / 2"
          class="edge" marker-end="url(#pd-head)"
        />
        <text :x="(nodes[e.from].x + W + nodes[e.from + 1].x) / 2" :y="Y + H + 22" text-anchor="middle" class="mono muted">
          {{ e.label }}
        </text>
      </g>

      <g v-for="n in nodes" :key="n.title" class="step" :class="{ on: s >= n.at }">
        <rect :x="n.x" :y="Y" :width="W" :height="H" rx="8" class="box hl" :class="n.cls" />
        <text v-for="(t, j) in n.title" :key="j" :x="n.x + W / 2" :y="Y + 22 + j * 17" text-anchor="middle" class="mono bold">{{ t }}</text>
        <text :x="n.x + W / 2" :y="Y + 62" text-anchor="middle" class="muted" style="font-size: 13px">{{ n.sub }}</text>
      </g>

      <g class="step" :class="{ on: s >= 4 }">
        <rect x="360" y="195" width="515" height="128" rx="8" class="box fill-grey" />
        <text x="376" y="218" class="bold">injected by the libvirt client, never by the renderer</text>
        <text x="376" y="246" class="mono">&lt;uuid&gt;hash(machine UUID, name)&lt;/uuid&gt;</text>
        <text x="376" y="270" class="mono">&lt;log file="/var/log/vm-&lt;uuid&gt;-serial0.log" append="on"/&gt;</text>
        <text x="376" y="294" class="mono">&lt;talos:definition configuration="..."&gt;full&lt;/talos:definition&gt;</text>
        <line x1="620" y1="195" x2="620" y2="136" class="edge" stroke-dasharray="4 4" />
      </g>
    </svg>
  </div>
</template>
