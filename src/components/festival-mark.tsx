import { SantaMark } from "@/components/santa-mark";
import type { Festival } from "@/lib/festivals";

/** The festival's badge: the drawn Santa at Christmas, the festival's emoji otherwise. */
export function FestivalMark({ festival, size = 32 }: { festival: Pick<Festival, "mark" | "emoji">; size?: number }) {
  if (festival.mark === "painter:santa") return <SantaMark size={size} />;
  return (
    <span aria-hidden="true" className="inline-grid place-items-center leading-none" style={{ width: size, height: size, fontSize: Math.round(size * 0.78) }}>
      {festival.emoji}
    </span>
  );
}

/** The soft disc the badge sits on in the header. */
export function FestivalDisc({ festival, size = 40 }: { festival: Pick<Festival, "mark" | "emoji">; size?: number }) {
  return (
    <span className="inline-grid shrink-0 place-items-center rounded-full border border-border bg-[#fffbf6] shadow-sm" style={{ width: size, height: size }}>
      <FestivalMark festival={festival} size={Math.round(size * 0.82)} />
    </span>
  );
}
