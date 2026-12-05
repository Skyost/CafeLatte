<script setup lang="ts">
const props = defineProps<{ now: Date, seconds?: boolean, label: string }>()
/** Keep the hour hand between hour marks as the minute hand advances. */
const minute = computed(() => props.now.getMinutes() + props.now.getSeconds() / 60)
</script>

<template>
  <svg
    class="clock-face"
    viewBox="-50 -50 100 100"
    role="img"
    :aria-label="label"
  >
    <circle
      r="48"
      class="rim"
    />
    <line
      v-for="tick in 60"
      :key="tick"
      y1="-44"
      :y2="tick % 5 === 0 ? -39 : -42.5"
      :transform="'rotate(' + tick * 6 + ')'"
      :class="{ hour: tick % 5 === 0 }"
    />
    <text y="-30">12</text>
    <text x="32">3</text>
    <text y="32">6</text>
    <text x="-32">9</text>
    <path
      d="M0 3 V-23"
      class="hand"
      :transform="'rotate(' + (now.getHours() * 30 + minute / 2) + ')'"
    />
    <path
      d="M0 4 V-35"
      class="hand minute"
      :transform="'rotate(' + minute * 6 + ')'"
    />
    <path
      v-if="seconds"
      d="M0 8 V-38"
      class="second"
      :transform="'rotate(' + now.getSeconds() * 6 + ')'"
    />
    <circle
      r="2.4"
      class="pin"
    />
  </svg>
</template>

<style scoped lang="scss">
.clock-face {
  display: block;
  width: min(94cqw, var(--clock-diameter, 8rem));
  flex: none;
  color: var(--module-label);

  .rim {
    fill: var(--page);
    stroke: currentcolor;
    stroke-width: 1;
  }

  line {
    stroke: var(--control-border);
    stroke-width: .8;
  }

  .hour,
  .hand {
    stroke: currentcolor;
    stroke-linecap: round;
  }

  .hour {
    stroke-width: 1.8;
  }

  text {
    fill: currentcolor;
    text-anchor: middle;
    dominant-baseline: central;
    font: 600 9px var(--sans);
  }

  .hand {
    stroke-width: 3.8;
  }

  .minute {
    stroke-width: 2.4;
  }

  .second {
    stroke: var(--roast);
    stroke-width: 1.2;
  }

  .pin {
    fill: var(--roast);
  }
}
</style>
