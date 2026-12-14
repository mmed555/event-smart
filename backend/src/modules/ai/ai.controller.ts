import type { Request, Response } from "express";
import { ok } from "../../common/response.js";
import { aiService } from "./ai.service.js";
import {
  chatInputSchema,
  conversationsQuerySchema,
  recommendationsQuerySchema,
  logisticsSuggestInputSchema,
} from "./ai.schemas.js";

function getStubMode(req: Request): string | undefined {
  if (
    process.env.NODE_ENV === "production" ||
    process.env.AI_STUB_MODE_PASSTHROUGH !== "true"
  ) {
    return undefined;
  }
  const mode = req.headers["x-stub-mode"];
  return typeof mode === "string" ? mode : undefined;
}

export async function chatHandler(req: Request, res: Response) {
  const input = chatInputSchema.parse(req.body);
  // Unauthenticated callers are treated as ATTENDEE discovery guests.
  const result = await aiService.chat(
    req.user?.id,
    input,
    getStubMode(req),
    req.user?.role ?? "ATTENDEE"
  );
  res.status(200).json(ok(result));
}

export async function listConversationsHandler(req: Request, res: Response) {
  const query = conversationsQuerySchema.parse(req.query);
  const result = await aiService.listConversations(req.user!.id, query);
  res.status(200).json(ok(result));
}

export async function getConversationHandler(req: Request, res: Response) {
  const result = await aiService.getConversation(req.user!.id, String(req.params.id));
  res.status(200).json(ok(result));
}

export async function closeConversationHandler(req: Request, res: Response) {
  const result = await aiService.closeConversation(req.user!.id, String(req.params.id));
  res.status(200).json(ok(result));
}

export async function deleteConversationHandler(req: Request, res: Response) {
  const result = await aiService.deleteConversation(req.user!.id, String(req.params.id));
  res.status(200).json(ok(result));
}

export async function getRecommendationsHandler(req: Request, res: Response) {
  const query = recommendationsQuerySchema.parse(req.query);
  const result = await aiService.getRecommendations(req.user!.id, query.limit, getStubMode(req));
  res.status(200).json(ok(result));
}

export async function suggestLogisticsHandler(req: Request, res: Response) {
  const input = logisticsSuggestInputSchema.parse(req.body);
  const result = await aiService.suggestLogistics(req.user!.id, input, getStubMode(req));
  res.status(200).json(ok(result));
}

import { z } from "zod";

const applyLogisticsSchema = z.object({
  eventId: z.coerce.number().int().positive(),
  items: z
    .array(
      z.object({
        serviceId: z.coerce.number().int().positive().optional(),
        serviceName: z.string().trim().min(1).max(150),
        category: z.string().trim().max(80).optional(),
        quantity: z.coerce.number().int().positive().max(1000),
        estimatedCost: z.coerce.number().min(0).max(10000000),
      })
    )
    .min(1)
    .max(20),
});

export async function applyLogisticsActionHandler(req: Request, res: Response) {
  const input = applyLogisticsSchema.parse(req.body);
  const result = await aiService.applyLogisticsAction(req.user!.id, req.user!.role, input);
  res.status(201).json(ok(result));
}

export async function matchVendorsForRfqHandler(req: Request, res: Response) {
  const rfqId = Number(req.params.id);
  const result = await aiService.matchVendorsForRfq(req.user!.id, rfqId, getStubMode(req));
  res.status(200).json(ok(result));
}
