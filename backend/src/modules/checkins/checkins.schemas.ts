import { z } from "zod";
import { paginationSchema } from "../../common/pagination.js";

/**
 * Frontend sends `{ qrToken }`; internal clients send `{ token }`.
 */
export const verifyCheckinSchema = z.preprocess((raw) => {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return raw;
  const body = raw as Record<string, unknown>;
  return {
    token: body.token ?? body.qrToken,
    gateNumber: body.gateNumber,
  };
}, z.object({
  token: z.string().min(1, "QR token is required"),
  gateNumber: z.string().max(20, "Gate number cannot exceed 20 characters").optional(),
}));

export type VerifyCheckinInput = z.infer<typeof verifyCheckinSchema>;

export const listCheckinsQuerySchema = paginationSchema;
export type ListCheckinsQuery = z.infer<typeof listCheckinsQuerySchema>;
