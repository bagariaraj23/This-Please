export function BrandMark({ size = 28 }: { size?: number }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 64 64"
      fill="none"
      aria-hidden="true"
      className="shrink-0"
    >
      <rect width="64" height="64" rx="16" style={{ fill: "var(--brand-tile)" }} />
      <path
        d="M32 22 C27 22 22 19 22 15 C22 12 26 11 29 14 C30.5 16 31.5 19 32 22 Z"
        stroke="#FFFBF6"
        strokeWidth="3"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M32 22 C37 22 42 19 42 15 C42 12 38 11 35 14 C33.5 16 32.5 19 32 22 Z"
        stroke="#FFFBF6"
        strokeWidth="3"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <rect x="15" y="22" width="34" height="6.5" rx="2.5" fill="#FFFBF6" />
      <path
        d="M18 28.5 H46 V39 C46 47 39.8 52 32 52 C24.2 52 18 47 18 39 V28.5 Z"
        fill="#F7F3EC"
      />
      <rect x="29.5" y="22" width="5" height="30" style={{ fill: "var(--brand-tile)" }} />
      <circle cx="32" cy="37" r="3.5" fill="#F2CDB7" strokeWidth="1.5" style={{ stroke: "var(--brand-tile)" }} />
      <g className="brand-hat">
        <path d="M24 17 C25 6 36 2 46 5 C50 6 52 9 52 12 C46 9 40 12 46 17 Z" fill="#D93A44" />
        <rect x="21" y="13" width="28" height="6" rx="3" fill="#FFFBF6" />
        <circle cx="52" cy="11" r="3.6" fill="#FFFBF6" />
      </g>
    </svg>
  );
}
