/** Dev tools are on in development and wherever the host sets UPHAAR_DEV_TOOLS=1. Never on by default in production. */
export function devToolsEnabled(env: Record<string, string | undefined> = process.env): boolean {
  return env.UPHAAR_DEV_TOOLS === "1" || env.NODE_ENV !== "production";
}
