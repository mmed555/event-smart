# Chapter 6 Revision & Verification Log (`CHAPTER_6_final_v2.docx`)

## 1. University Format Assumptions
No university thesis guideline or template file was found in `docs/` or `assets/` (existing chapters use A4 with 1-inch margins or US Letter). The following standard academic format was applied:
- **Page Setup:** A4 (`21.0 cm × 29.7 cm`), margins `2.5 cm` top/bottom/right, `3.0 cm` left (binding side).
- **Typography & Layout:** Times New Roman `12 pt` body text, `1.5` line spacing, justified alignment, black-only text (no colored text), consistent numbered headings (`6`, `6.1`, `6.1.1`), centered footer `PAGE` numbers.
- **Captions & Lists:** Word's native `Caption` style (`10.5 pt` bold) with `SEQ` fields (`Table 6.{SEQ Table \* ARABIC}` above tables; `Figure 6.{SEQ Figure \* ARABIC}` below figures); bulleted lists per subsection instead of continuous 1–18 numbering; centered uniform-width figures (`14.5 cm` web/architecture, `5.2 cm` portrait mobile); non-splitting table rows (`cantSplit`) with repeating header rows (`tblHeader`).
- **Project Naming:** `"Smart Event (branded Eviq)"` on first mention only; `"Smart Event"` thereafter, matching Chapters 1–4 and `README.md`.

---

## 2. Numbers & Test Inventory Changes (Old → New)
| Item | Old Chapter | New Chapter (`v2`) | Notes |
|---|---|---|---|
| Unit test counts | 6 + 9 + 72 + 290 = 377 (33 files) | **6 + 9 + 72 + 290 = 377 (33 files)** | Re-verified by running all 4 test suites (`npm test`, `vitest run`, `pytest -v`, `flutter test --no-pub`). |
| Mobile test files listed in 6.1.4 | 16 files listed (claimed 21) | **All 21 files listed** | Added the 5 missing files: `account_test.dart`, `demo_accounts_test.dart`, `notification_test.dart`, `public_screens_test.dart`, `widget_test.dart`. |
| Backend integration script results (6.2.1) | Prose summary only, no table | **New Table 6.3 (13 scripts)** | Real run results: 5 passed (`verify:marketplace` 109, `verify:security` 94, `verify:admin` 33, `verify:disputes` 18, `api:breaking` 6); 8 halted on post-refactor script regressions (`PrismaClientValidationError` on string IDs / `startAt` in `verify:compat`). |
| Representative integration cases (Table 6.4) | 6 rows (`IT-01`–`IT-06`) | **12 rows (`IT-01`–`IT-12`)** | Added KYC gate, disputes, checkout/payment, RFQ-to-contract award, notifications, duplicate QR scan, and expired/invalid token. |
| Ticket-code format consistency | Mixed `TCK-2026-0001`, `EVQ-1-`, `SE-2EE34F57` without explanation | **Clarified in 6.1.4 / Table 6.2** | Production tickets use `SE-<8 hex>` (`bookings.service.ts`); `TCK-2026-0001` is the `core.unit.test.ts` sample; `EVQ-1-` is the frontend mock-fallback token. |
| Code coverage | Not mentioned | **6.3 Testing Limitations** | Verified `@vitest/coverage-v8` and `pytest-cov` are not installed; documented honestly as unmeasured/future work. |

---

## 3. Figures Replaced, Added, and Left as Placeholders
| Figure | Old Chapter | New Chapter (`v2`) | Reason |
|---|---|---|---|
| **Fig 6.1** | Multi-Layer Testing Architecture | Preserved (`docs/figures/fig-6-1.png`) | Embedded cleanly with `Caption` + `SEQ` field. |
| **Fig 6.2 – 6.6** | Embedded old terminal screenshots | **Bordered `[INSERT FIGURE 6.x HERE]` placeholders** + exact commands | Left for manual terminal capture; exact commands documented in `docs/FIGURES_TO_CAPTURE.md`. |
| **Fig 6.7 (a, b)** | Invalid login only | **Two-panel negative figure** (`fig-6-7a.png`, `fig-6-7b.png`) | Added second negative scenario: invalid QR token rejected at gate scanner. |
| **Fig 6.8** | Organizer dashboard | Re-captured (`fig-6-8.png`) | Consistent live dataset (`Mona Adel`, `26` events, `6` tickets, `1,700 EGP`). |
| **Fig 6.9** | Showed AI chat instead of logistics planner | Replaced (`fig-6-9.png`) | Real Smart Logistics Planner showing equipment cards, `4,500 EGP` estimate, and "Convert Plan to RFQ" button; text updated to match actual 2-item output. |
| **Fig 6.10** | Showed single quotation | Replaced (`fig-6-10.png`) | Seeded 2nd verified vendor (`Lumina Stage & Lighting`) + `OPEN` `RFQ-2` so 2 quotations appear side by side with Award buttons. |
| **Fig 6.11** | Showed `≥ 500` RTL bug, broken image, and claimed exact matches | Replaced (`fig-6-11.png`) | Fixed RTL `≤` bug in frontend; zero broken images; text updated to "closest matching" events. |
| **Fig 6.12** | Dated `2027-01-08` for a `2026` event | Replaced (`fig-6-12.png`) | Consistent `2026-12-25` date, `ملتقى الهندسة السحابية والبيانات 2026`, filled venue (`The GrEEK Campus Downtown, Cairo`), `SE-5E25633A`. |
| **Fig 6.13 – 6.15** | *(Not present)* | **Added Mobile Figures** (`fig-6-13.png` – `fig-6-15.png`) | Captured via `adb` from Android 12 device: Attendee QR Wallet (`SE-231568DE`), Organizer Live Gate QR Scanner, and Vendor KYC Gate. |

---

## 4. Bugs Found and Source-Code Fixes
- **`DEF-01` (Fixed):** `frontend/src/features/attendee/AIAssistantView.tsx:222` used the Unicode `≤` (`U+2264`) character, which the Unicode Bidirectional Algorithm mirrored to `≥` in Arabic RTL mode (`الميزانية: ≥ 500 ج.م`). Replaced with localized `"أقل من"` in Arabic and `"<"` in English. Verified with `npx tsc -b` (exit 0) and live Playwright screenshot (`fig-6-11.png`).
- **`DEF-02` (Documented Open):** `backend/scripts/run-test.ts` fails on Windows with `spawnSync ENOENT` without `shell: true`, and 8 `verify-*.ts` scripts halt on `PrismaClientValidationError` (string user/organizer IDs passed to Prisma `Int` queries) or `startAt` field mismatch (`verify-compat.ts`). Documented in Table 6.3 and Table 6.6.
