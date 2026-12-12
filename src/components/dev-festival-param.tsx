"use client";

import { useEffect } from "react";
import { DEV_FESTIVAL_COOKIE } from "@/lib/look";

/**
 * Developer preview: open any page with ?festival=diwali (or none, or auto) to dress the site for that festival on
 * this browser. It saves a cookie, removes the parameter from the address, and reloads. The layout only renders this
 * where dev tools are on, and the server ignores the cookie everywhere else, so a visitor can never change what
 * others see.
 */
export function DevFestivalParam() {
  useEffect(() => {
    const url = new URL(window.location.href);
    const value = url.searchParams.get("festival");
    if (value === null) return;
    url.searchParams.delete("festival");
    const v = value.toLowerCase();
    if (/^[a-z]{1,20}$/.test(v) && v !== "auto") document.cookie = `${DEV_FESTIVAL_COOKIE}=${v}; path=/; max-age=${7 * 86400}; samesite=lax`;
    else document.cookie = `${DEV_FESTIVAL_COOKIE}=; path=/; max-age=0; samesite=lax`;
    window.location.replace(url.toString());
  }, []);
  return null;
}
