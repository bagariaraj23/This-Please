import { z } from "zod";

export const plannerBody = z.object({
  title: z.string().trim().min(3).max(80),
  kind: z.string().min(2).max(20),
  startsAt: z.string().datetime({ offset: true }),
  endsAt: z.string().datetime({ offset: true }).nullable().optional(),
  venue: z.string().max(160).optional(),
  description: z.string().max(1000).optional(),
  capacity: z.number().int().min(1).max(100000).nullable().optional(),
  dressCode: z.string().max(80).optional(),
  showGuestList: z.boolean().optional(),
  giftListCode: z.string().max(80).optional(),
});
