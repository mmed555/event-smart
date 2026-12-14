import { describe, it } from "node:test";
import assert from "node:assert/strict";

// Provide deterministic test-only env defaults before importing env-backed modules (CI has no .env)
process.env.NODE_ENV ??= "test";
process.env.DATABASE_URL ??= "mysql://test:test@localhost:3306/smartevent_test";
process.env.JWT_SECRET ??= "unit-test-jwt-secret-at-least-32-chars";
process.env.QR_SIGNING_SECRET ??= "unit-test-qr-secret-at-least-32-chars";

const { validateProductionAdminPassword } = await import("../config/env.js");
const { signQrToken, verifyQrToken } = await import("../lib/qr.js");
const { canTransition, assertTransition, assertEventEditable } = await import(
  "../modules/events/events.stateMachine.js"
);

describe("env.validateProductionAdminPassword", () => {
  it("allows empty password outside production", () => {
    assert.doesNotThrow(() => validateProductionAdminPassword("development", undefined));
    assert.doesNotThrow(() => validateProductionAdminPassword("test", ""));
  });

  it("rejects missing, weak, or short passwords in production", () => {
    assert.throws(() => validateProductionAdminPassword("production", undefined));
    assert.throws(() => validateProductionAdminPassword("production", "admin1234!"));
    assert.throws(() => validateProductionAdminPassword("production", "short"));
    assert.doesNotThrow(() =>
      validateProductionAdminPassword("production", "Str0ng!Prod#Pass2026")
    );
  });
});

describe("qr token signing & verification", () => {
  it("round-trips a valid QR payload", () => {
    const token = signQrToken({ tid: 101, eid: 7, code: "TCK-2026-0001" });
    const decoded = verifyQrToken(token);
    assert.deepEqual(decoded, { tid: 101, eid: 7, code: "TCK-2026-0001" });
  });

  it("rejects tampered or malformed QR tokens", () => {
    const token = signQrToken({ tid: 101, eid: 7, code: "TCK-2026-0001" });
    const parts = token.split(".");
    const tampered = `${parts[0]}.${parts[1]}.invalidSig`;
    assert.throws(() => verifyQrToken(tampered));
    assert.throws(() => verifyQrToken("not-a-jwt"));
  });
});

describe("events.stateMachine", () => {
  it("enforces allowed lifecycle transitions", () => {
    assert.equal(canTransition("DRAFT", "PENDING_APPROVAL"), true);
    assert.equal(canTransition("DRAFT", "PUBLISHED"), false);
    assert.equal(canTransition("COMPLETED", "CANCELLED"), false);
    assert.doesNotThrow(() => assertTransition("APPROVED", "PUBLISHED"));
    assert.throws(() => assertTransition("DRAFT", "PUBLISHED"));
  });

  it("restricts full edits to DRAFT and REJECTED", () => {
    assert.doesNotThrow(() => assertEventEditable("DRAFT"));
    assert.doesNotThrow(() => assertEventEditable("REJECTED"));
    assert.throws(() => assertEventEditable("PUBLISHED"));
  });
});
