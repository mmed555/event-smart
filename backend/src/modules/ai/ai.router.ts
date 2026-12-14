import { Router } from "express";
import type { RequestHandler } from "express";
import { authenticate, optionalAuthenticate } from "../../common/middleware/authenticate.js";
import { requirePermission } from "../../common/middleware/rbac.js";
import { chatRateLimiter } from "../../common/middleware/rateLimiter.js";
import {
  chatHandler,
  listConversationsHandler,
  getConversationHandler,
  closeConversationHandler,
  deleteConversationHandler,
  getRecommendationsHandler,
  suggestLogisticsHandler,
  applyLogisticsActionHandler,
} from "./ai.controller.js";

export const aiRouter = Router();

/** Guests may chat as ATTENDEE; authenticated callers still need `ai.chat`. */
const requireAiChatIfAuthenticated: RequestHandler = (req, res, next) => {
  if (!req.user) {
    next();
    return;
  }
  void requirePermission("ai.chat")(req, res, next);
};

// 1. Public discovery chat (optional JWT). Guests → ATTENDEE. Role never trusted from body.
aiRouter.post(
  "/chat",
  optionalAuthenticate,
  requireAiChatIfAuthenticated,
  chatRateLimiter,
  chatHandler
);

// 2–4 remain authenticated (history / recs / logistics)
aiRouter.use(authenticate);

aiRouter.get("/conversations", requirePermission("ai.chat"), listConversationsHandler);
aiRouter.get("/conversations/:id", requirePermission("ai.chat"), getConversationHandler);
aiRouter.post("/conversations/:id/close", requirePermission("ai.chat"), closeConversationHandler);
aiRouter.delete("/conversations/:id", requirePermission("ai.chat"), deleteConversationHandler);

aiRouter.get("/recommendations", requirePermission("ai.chat"), getRecommendationsHandler);

aiRouter.post("/logistics/suggest", requirePermission("events.create"), suggestLogisticsHandler);
aiRouter.post("/actions/apply-logistics", requirePermission("rfq.create"), applyLogisticsActionHandler);
