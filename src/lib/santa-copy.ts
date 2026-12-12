/** Words shared by the website and, in spirit, the app. */
export function santaStatusLabel(status: string) {
  switch (status) {
    case "OPEN":
      return "Open to join";
    case "DRAWN":
      return "Names drawn";
    case "REVEALED":
      return "Revealed";
    default:
      return "Cancelled";
  }
}

export function countdownText(days: number | null) {
  if (days === null) return null;
  if (days < 0) return "Past";
  if (days === 0) return "Today";
  if (days === 1) return "Tomorrow";
  return `${days} days to go`;
}

export function shortDate(iso: string) {
  const [y, m, d] = iso.split("-").map(Number);
  if (!y || !m || !d) return iso;
  const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  return `${d} ${months[m - 1]} ${y}`;
}

/** The message people paste into WhatsApp. The link opens the app when it is installed, and the website when it is not. */
export function inviteMessage(title: string, link: string, code: string, eventName = "Secret Santa", emoji = "🎅", tab = "Santa") {
  return `Join my ${eventName} "${title}" on Uphaar ${emoji}\n${link}\nOr open the app, tap the ${tab} tab, and enter the code ${code}.`;
}

/** The original Christmas prompts. Each festival now brings its own. */
export const CLUE_PROMPTS = [
  "I laughed at your joke last week",
  "We have shared a lift ride",
  "I know your coffee order",
  "Guess my favourite biscuit",
  "I am not who you think I am",
];
