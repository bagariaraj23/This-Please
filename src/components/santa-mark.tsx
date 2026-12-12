/** A small vector Santa: hat, pom-pom, face and beard. Transparent background, so it sits on any disc. */
export function SantaMark({ size = 32, className }: { size?: number; className?: string }) {
  const line = "#c7bbae";
  return (
    <svg width={size} height={size} viewBox="0 0 100 100" aria-hidden="true" className={className} fill="none">
      <ellipse cx="50" cy="56" rx="21" ry="20" fill="#f6cdb0" />
      <path
        d="M26 52 C24 72 34 92 50 94 C66 92 76 72 74 52 C68 62 60 60 50 62 C40 60 32 62 26 52 Z"
        fill="#fffaf3"
        stroke={line}
        strokeWidth="2.2"
        strokeLinejoin="round"
      />
      <ellipse cx="42" cy="58.5" rx="9" ry="5.5" fill="#fffaf3" stroke={line} strokeWidth="1.8" />
      <ellipse cx="58" cy="58.5" rx="9" ry="5.5" fill="#fffaf3" stroke={line} strokeWidth="1.8" />
      <circle cx="36" cy="52" r="4.2" fill="#e0575e" opacity="0.2" />
      <circle cx="64" cy="52" r="4.2" fill="#e0575e" opacity="0.2" />
      <circle cx="50" cy="54" r="4.2" fill="#e88a7a" />
      <circle cx="41" cy="47" r="2.2" fill="#2a2a2a" />
      <circle cx="59" cy="47" r="2.2" fill="#2a2a2a" />
      <path d="M27 42 C28 20 44 8 64 12 C74 14 80 22 80 30 C68 22 58 30 73 42 Z" fill="#d93a44" />
      <path d="M52 14 C40 18 32 28 30 42 L38 42 C40 30 46 20 56 15 Z" fill="#b02530" />
      <rect x="23" y="36" width="54" height="13" rx="6.5" fill="#fffaf3" stroke={line} strokeWidth="1.6" />
      <circle cx="80" cy="28" r="7.5" fill="#fffaf3" stroke={line} strokeWidth="1.6" />
    </svg>
  );
}

/** The soft disc the Santa sits on in the header. */
export function SantaDisc({ size = 40 }: { size?: number }) {
  return (
    <span
      className="inline-grid shrink-0 place-items-center rounded-full border border-border bg-[#fffbf6] shadow-sm"
      style={{ width: size, height: size }}
    >
      <SantaMark size={Math.round(size * 0.82)} />
    </span>
  );
}
