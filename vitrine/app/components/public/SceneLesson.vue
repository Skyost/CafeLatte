<template>
  <svg
    class="scene-svg scene-lesson"
    viewBox="0 0 480 360"
    aria-hidden="true"
  >
    <!-- Desk shadow and notebook -->
    <ellipse
      cx="215"
      cy="330"
      rx="170"
      ry="14"
      fill="var(--ink)"
      opacity="0.08"
    />
    <g class="lesson-book">
      <rect
        x="58"
        y="42"
        width="270"
        height="276"
        rx="12"
        fill="var(--ink)"
      />
      <rect
        x="70"
        y="50"
        width="250"
        height="262"
        rx="8"
        fill="var(--page)"
      />
      <g
        fill="none"
        stroke="var(--control-border)"
        stroke-width="5"
        stroke-linecap="round"
      >
        <path d="M54 92h30M54 142h30M54 192h30M54 242h30" />
      </g>
      <text
        x="98"
        y="88"
        class="svg-serif"
        font-size="22"
        fill="var(--ink)"
      >Mardi 13</text>
      <text
        x="98"
        y="108"
        class="svg-sans"
        font-size="11"
        fill="var(--muted)"
      >5ᵉ B, mathématiques</text>
      <path
        d="M98 122h196"
        stroke="var(--foam)"
        stroke-width="2"
      />
      <g
        stroke="var(--line)"
        stroke-width="1"
      >
        <path d="M98 150h196M98 174h196M98 198h196" />
      </g>
      <!-- Handwritten lesson content -->
      <g
        fill="none"
        stroke="var(--espresso)"
        stroke-width="2.4"
        stroke-linecap="round"
        stroke-linejoin="round"
      >
        <path
          class="ink ink-1"
          pathLength="1"
          d="M100 146c8-6 14 4 22-2s12-6 18 0 14 2 20-3 12 4 18 1 10-4 16 0 12 2 20-2"
        />
        <path
          class="ink ink-2"
          pathLength="1"
          d="M100 170c6-5 12 3 18-1s10-5 16 0 12 3 18-2 10 2 16 0 14-4 20 1 10 1 14-2 12 2 20-1"
        />
        <path
          class="ink ink-3"
          pathLength="1"
          d="M100 194c8-4 12 3 18 0s12-5 18 0 10 2 16-2 12 3 16 0"
        />
      </g>
      <!-- Preparation checklist -->
      <g
        class="svg-sans"
        font-size="12"
        fill="var(--ink)"
      >
        <g class="todo todo-1">
          <rect
            x="98"
            y="222"
            width="16"
            height="16"
            rx="4"
            fill="var(--page)"
            stroke="var(--roast)"
            stroke-width="1.6"
          />
          <path
            class="tick"
            pathLength="1"
            d="M101.5 230l3.5 3.5 6-7"
            fill="none"
            stroke="var(--roast)"
            stroke-width="2.2"
            stroke-linecap="round"
            stroke-linejoin="round"
          />
          <text
            x="122"
            y="234"
          >Rapporteurs</text>
        </g>
        <g class="todo todo-2">
          <rect
            x="98"
            y="248"
            width="16"
            height="16"
            rx="4"
            fill="var(--page)"
            stroke="var(--roast)"
            stroke-width="1.6"
          />
          <path
            class="tick"
            pathLength="1"
            d="M101.5 256l3.5 3.5 6-7"
            fill="none"
            stroke="var(--roast)"
            stroke-width="2.2"
            stroke-linecap="round"
            stroke-linejoin="round"
          />
          <text
            x="122"
            y="260"
          >Photocopies de l’exercice</text>
        </g>
        <g class="todo todo-3">
          <rect
            x="98"
            y="274"
            width="16"
            height="16"
            rx="4"
            fill="var(--page)"
            stroke="var(--roast)"
            stroke-width="1.6"
          />
          <path
            class="tick"
            pathLength="1"
            d="M101.5 282l3.5 3.5 6-7"
            fill="none"
            stroke="var(--roast)"
            stroke-width="2.2"
            stroke-linecap="round"
            stroke-linejoin="round"
          />
          <text
            x="122"
            y="286"
          >Clé du vidéoprojecteur</text>
        </g>
      </g>
    </g>
    <!-- The same preparation can be opened on another device. -->
    <g class="lesson-sync">
      <path
        d="M330 120c18-10 32-12 46-8"
        fill="none"
        stroke="var(--caramel)"
        stroke-width="2"
        stroke-dasharray="4 6"
      />
      <circle
        cx="398"
        cy="128"
        r="44"
        fill="var(--ink)"
      />
      <g
        class="sync-arrows"
        fill="none"
        stroke="var(--accent-light)"
        stroke-width="3.2"
        stroke-linecap="round"
        stroke-linejoin="round"
      >
        <path d="M377 120a22 22 0 0 1 37-9" />
        <path d="M410 104l5 7-8 2" />
        <path d="M419 136a22 22 0 0 1-37 9" />
        <path d="M386 152l-5-7 8-2" />
      </g>
      <text
        x="398"
        y="194"
        text-anchor="middle"
        class="svg-sans"
        font-size="12"
        font-weight="700"
        fill="var(--ink)"
      >Synchronisation</text>
    </g>
    <!-- Pencil -->
    <g class="pencil-move">
      <g
        class="lesson-pencil"
        transform="rotate(-38 400 270)"
      >
        <rect
          x="330"
          y="262"
          width="120"
          height="14"
          rx="2"
          fill="var(--caramel)"
        />
        <rect
          x="330"
          y="262"
          width="14"
          height="14"
          fill="color-mix(in srgb, var(--crema) 45%, var(--latte))"
        />
        <path
          d="M450 262l18 7-18 7z"
          fill="var(--accent-tint)"
        />
        <path
          d="M462 266.6l6 2.4-6 2.4z"
          fill="var(--ink)"
        />
      </g>
    </g>
  </svg>
</template>

<style scoped lang="scss">
@media (prefers-reduced-motion: no-preference) {
  .scene-lesson {
    .ink,
    .tick {
      stroke-dasharray: 1;
      stroke-dashoffset: 1;
    }

    .sync-arrows {
      transform-box: view-box;
      transform-origin: 398px 128px;
    }
  }

  .is-playing .scene-lesson {
    .ink {
      animation: draw 0.8s ease-in-out forwards;
    }

    .ink-1 {
      animation-delay: 0.2s;
    }

    .ink-2 {
      animation-delay: 0.9s;
    }

    .ink-3 {
      animation-delay: 1.6s;
    }

    .tick {
      animation: draw 0.3s ease-out forwards;
    }

    .todo-1 .tick {
      animation-delay: 2.3s;
    }

    .todo-2 .tick {
      animation-delay: 2.6s;
    }

    .todo-3 .tick {
      animation-delay: 2.9s;
    }

    .pencil-move {
      animation: pencil-write 2.2s ease-in-out 0.2s;
    }

    .sync-arrows {
      animation: spin 1.1s cubic-bezier(0.6, 0, 0.3, 1) 3.3s 2;
    }
  }
}

@keyframes draw {
  to {
    stroke-dashoffset: 0;
  }
}

@keyframes pencil-write {
  0%, 100% {
    transform: none;
  }

  20% {
    transform: translate(-10px, 3px);
  }

  40% {
    transform: translate(-2px, -2px);
  }

  60% {
    transform: translate(-12px, 4px);
  }

  80% {
    transform: translate(-4px, 0);
  }
}

@keyframes spin {
  to {
    transform: rotate(360deg);
  }
}
</style>
