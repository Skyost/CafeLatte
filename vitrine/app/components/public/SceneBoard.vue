<template>
  <svg
    class="scene-svg scene-board light-surface"
    viewBox="0 0 480 360"
    aria-hidden="true"
  >
    <!-- Chalkboard -->
    <rect
      x="24"
      y="34"
      width="432"
      height="256"
      rx="10"
      fill="color-mix(in srgb, var(--roast) 65%, var(--caramel))"
    />
    <rect
      x="34"
      y="44"
      width="412"
      height="236"
      rx="4"
      fill="var(--board-green)"
    />
    <path
      d="M60 70c40 20 90-6 140 12M300 250c40-10 80 6 120-8"
      stroke="color-mix(in srgb, var(--board-green) 85%, var(--foam))"
      stroke-width="10"
      stroke-linecap="round"
      fill="none"
      opacity="0.6"
    />
    <!-- Clock -->
    <g class="board-clock">
      <circle
        cx="132"
        cy="140"
        r="58"
        fill="color-mix(in srgb, var(--board-green) 90%, var(--caramel))"
        stroke="var(--foam)"
        stroke-width="3"
      />
      <g
        stroke="var(--foam)"
        stroke-width="3"
        stroke-linecap="round"
      >
        <path d="M132 89v9M132 182v9M81 140h9M174 140h9" />
      </g>
      <path
        class="hand hand-hour"
        d="M132 140l-24 -14"
        stroke="var(--foam)"
        stroke-width="5"
        stroke-linecap="round"
      />
      <path
        class="hand hand-minute"
        d="M132 140l38 -22"
        stroke="var(--accent-light)"
        stroke-width="3"
        stroke-linecap="round"
      />
      <circle
        cx="132"
        cy="140"
        r="5"
        fill="var(--accent-light)"
      />
    </g>
    <!-- Countdown -->
    <g class="board-timer">
      <circle
        cx="320"
        cy="140"
        r="52"
        fill="none"
        stroke="color-mix(in srgb, var(--board-green) 78%, var(--foam))"
        stroke-width="10"
      />
      <circle
        class="timer-ring"
        cx="320"
        cy="140"
        r="52"
        fill="none"
        stroke="var(--caramel)"
        stroke-width="10"
        stroke-linecap="round"
        pathLength="1"
        transform="rotate(-90 320 140)"
      />
      <text
        x="320"
        y="150"
        text-anchor="middle"
        class="svg-serif"
        font-size="28"
        fill="var(--foam)"
      >5 min</text>
    </g>
    <!-- Instruction written in chalk -->
    <clipPath id="board-chalk">
      <rect
        class="chalk-reveal"
        x="60"
        y="212"
        width="360"
        height="50"
      />
    </clipPath>
    <text
      x="240"
      y="246"
      text-anchor="middle"
      class="svg-serif"
      font-size="26"
      fill="var(--foam)"
      clip-path="url(#board-chalk)"
    >
      Exercice 3, page 42, par deux
    </text>
    <!-- Tray -->
    <rect
      x="70"
      y="290"
      width="340"
      height="12"
      rx="3"
      fill="var(--roast)"
    />
    <rect
      x="300"
      y="282"
      width="34"
      height="9"
      rx="4"
      fill="var(--paper)"
    />
    <rect
      x="344"
      y="284"
      width="22"
      height="7"
      rx="3"
      fill="var(--caramel)"
    />
    <ellipse
      cx="240"
      cy="332"
      rx="190"
      ry="12"
      fill="var(--ink)"
      opacity="0.08"
    />
  </svg>
</template>

<style scoped lang="scss">
@media (prefers-reduced-motion: no-preference) {
  .scene-board {
    .hand {
      transform-box: view-box;
      transform-origin: 132px 140px;
    }

    .timer-ring {
      stroke-dasharray: 1;
    }

    .chalk-reveal {
      transform-box: view-box;
      transform-origin: 60px 0;
      transform: scaleX(0);
    }
  }

  .is-playing .scene-board {
    .hand-minute {
      animation: spin 8s linear infinite;
    }

    .hand-hour {
      animation: spin 96s linear infinite;
    }

    .timer-ring {
      animation: countdown 12s linear 0.4s infinite;
    }

    .chalk-reveal {
      animation: chalk 1.8s steps(26) 0.6s forwards;
    }
  }
}

@keyframes spin {
  to {
    transform: rotate(360deg);
  }
}

@keyframes countdown {
  to {
    stroke-dashoffset: -1;
  }
}

@keyframes chalk {
  to {
    transform: scaleX(1);
  }
}
</style>
