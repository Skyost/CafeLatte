<template>
  <svg
    class="scene-svg scene-phone"
    viewBox="0 0 480 360"
    aria-hidden="true"
  >
    <ellipse
      cx="240"
      cy="344"
      rx="120"
      ry="10"
      fill="var(--ink)"
      opacity="0.08"
    />
    <!-- Phone -->
    <rect
      x="150"
      y="14"
      width="180"
      height="326"
      rx="28"
      fill="var(--ink)"
    />
    <rect
      x="160"
      y="26"
      width="160"
      height="302"
      rx="20"
      fill="var(--page)"
    />
    <rect
      x="216"
      y="32"
      width="48"
      height="8"
      rx="4"
      fill="var(--ink)"
    />
    <text
      x="176"
      y="72"
      class="svg-serif"
      font-size="18"
      fill="var(--ink)"
    >Aujourd’hui</text>
    <g class="svg-sans">
      <g class="phone-row row-1">
        <rect
          x="174"
          y="86"
          width="132"
          height="44"
          rx="8"
          fill="var(--foam)"
        />
        <rect
          x="174"
          y="86"
          width="4"
          height="44"
          rx="2"
          fill="var(--roast)"
        />
        <text
          x="186"
          y="104"
          font-size="10"
          fill="var(--muted)"
        >08:00</text>
        <text
          x="186"
          y="120"
          font-size="12"
          font-weight="700"
          fill="var(--ink)"
        >Fractions, 6ᵉ B</text>
      </g>
      <g class="phone-row row-2">
        <rect
          x="174"
          y="138"
          width="132"
          height="44"
          rx="8"
          fill="var(--foam)"
        />
        <rect
          x="174"
          y="138"
          width="4"
          height="44"
          rx="2"
          fill="var(--roast)"
        />
        <text
          x="186"
          y="156"
          font-size="10"
          fill="var(--muted)"
        >11:00</text>
        <text
          x="186"
          y="172"
          font-size="12"
          font-weight="700"
          fill="var(--ink)"
        >Droites, 5ᵉ A</text>
      </g>
      <g class="phone-row row-3">
        <rect
          x="174"
          y="190"
          width="132"
          height="44"
          rx="8"
          fill="var(--accent-tint)"
        />
        <rect
          x="174"
          y="190"
          width="4"
          height="44"
          rx="2"
          fill="var(--caramel)"
        />
        <text
          x="186"
          y="208"
          font-size="10"
          fill="var(--crema)"
        >18:00</text>
        <text
          x="186"
          y="224"
          font-size="12"
          font-weight="700"
          fill="var(--ink)"
        >Conseil, 3ᵉ C</text>
      </g>
      <!-- Offline badge -->
      <g
        class="phone-offline"
        transform="translate(0 -40)"
      >
        <rect
          x="168"
          y="282"
          width="144"
          height="28"
          rx="14"
          fill="var(--paper)"
          stroke="var(--line)"
        />
        <path
          d="M180 300h12a5 5 0 0 0 0-10 7 7 0 0 0-13 2 4 4 0 0 0 1 8z"
          fill="none"
          stroke="var(--roast)"
          stroke-width="1.6"
        />
        <text
          x="202"
          y="300"
          font-size="10.5"
          fill="var(--roast)"
        >Disponible hors ligne</text>
      </g>
    </g>
    <!-- Reminder notification -->
    <g transform="translate(0 40)">
      <g class="phone-notice">
        <rect
          x="86"
          y="236"
          width="300"
          height="62"
          rx="16"
          fill="var(--ink)"
          opacity="0.12"
          transform="translate(0 4)"
        />
        <rect
          x="86"
          y="236"
          width="300"
          height="62"
          rx="16"
          fill="var(--page)"
          stroke="var(--line)"
        />
        <circle
          cx="118"
          cy="267"
          r="17"
          fill="var(--caramel)"
        />
        <path
          class="bell"
          d="M112 272h12l-1.6-2.4V264a4.4 4.4 0 0 0-8.8 0v5.6zM116.4 275a1.8 1.8 0 0 0 3.2 0"
          fill="none"
          stroke="var(--ink)"
          stroke-width="1.8"
          stroke-linejoin="round"
        />
        <text
          x="146"
          y="262"
          class="svg-sans"
          font-size="13"
          font-weight="700"
          fill="var(--ink)"
        >Conseil de classe, 3ᵉ C</text>
        <text
          x="146"
          y="281"
          class="svg-sans"
          font-size="12"
          fill="var(--muted)"
        >Dans 30 minutes, salle 12</text>
      </g>
    </g>
  </svg>
</template>

<style scoped lang="scss">
@media (prefers-reduced-motion: no-preference) {
  .scene-phone {
    .phone-row,
    .phone-offline {
      opacity: 0;
    }

    .phone-notice {
      opacity: 0;
      transform: translateY(-150px);
    }

    .bell {
      transform-box: view-box;
      transform-origin: 118px 260px;
    }
  }

  .is-playing .scene-phone {
    .phone-row {
      animation: write-in 0.45s ease-out forwards;
    }

    .row-1 {
      animation-delay: 0.2s;
    }

    .row-2 {
      animation-delay: 0.35s;
    }

    .row-3 {
      animation-delay: 0.5s;
    }

    .phone-notice {
      animation: notice 0.7s cubic-bezier(0.2, 1.3, 0.4, 1) 1.2s forwards;
    }

    .bell {
      animation: ring 0.6s ease-in-out 1.9s 2;
    }

    .phone-offline {
      animation: fade 0.5s ease-out 2.4s forwards;
    }
  }
}

@keyframes write-in {
  from {
    opacity: 0;
    transform: translateY(8px);
  }

  to {
    opacity: 1;
    transform: none;
  }
}

@keyframes notice {
  to {
    opacity: 1;
    transform: none;
  }
}

@keyframes ring {
  0%, 100% {
    transform: rotate(0);
  }

  25% {
    transform: rotate(14deg);
  }

  75% {
    transform: rotate(-14deg);
  }
}

@keyframes fade {
  to {
    opacity: 1;
  }
}
</style>
