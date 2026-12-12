import type { Festival } from "@/lib/festivals";

/**
 * Gentle falling decoration for the festival in season: snow at Christmas, and the festival's own
 * emoji for the rest (diyas, hearts, leaves...). Pure CSS, and off for people who ask for less motion.
 * It only shows when the site is dressed for the festival (the classic look hides it).
 */
export function FestivalFx({ festival }: { festival: Festival | null }) {
  if (!festival) return null;
  if (festival.effects.includes("snow")) return <div className="snow" aria-hidden="true" />;
  const pieces = Array.from({ length: 16 }, (_, i) => ({
    glyph: festival.particles[i % festival.particles.length],
    x: `${(i * 37 + 11) % 97}%`,
    size: `${14 + ((i * 7) % 14)}px`,
    duration: `${14 + ((i * 5) % 12)}s`,
    delay: `${-((i * 3) % 14)}s`,
    spin: `${((i * 53) % 240) - 120}deg`,
  }));
  return (
    <div className="fx" aria-hidden="true">
      {pieces.map((p, i) => (
        <span key={i} style={{ left: p.x, fontSize: p.size, animationDuration: p.duration, animationDelay: p.delay, ["--r" as string]: p.spin }}>
          {p.glyph}
        </span>
      ))}
    </div>
  );
}
