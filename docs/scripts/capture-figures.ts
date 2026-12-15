import { chromium, type Page } from 'playwright-core';
import path from 'node:path';
import fs from 'node:fs';

const BASE_URL = process.env.FRONTEND_URL || 'http://localhost:5173';
const OUT_DIR = path.resolve(process.cwd(), 'docs/figures');

async function loginThroughUi(page: Page, email: string, password: string) {
  await page.goto(`${BASE_URL}/auth`, { waitUntil: 'networkidle' });
  await page.locator('input[type="email"]').fill(email);
  await page.locator('input[type="password"]').fill(password);
  await page.locator('button[type="submit"]').click();
  await page.waitForTimeout(1800);
}

async function logout(page: Page) {
  if (page.url().startsWith('http')) {
    await page.evaluate(() => {
      localStorage.clear();
      sessionStorage.clear();
    });
  }
}

async function main() {
  fs.mkdirSync(OUT_DIR, { recursive: true });

  const browser = await chromium.launch({
    channel: 'chrome',
    headless: true,
  });

  const context = await browser.newContext({
    viewport: { width: 1852, height: 937 },
    deviceScaleFactor: 2,
  });

  const page = await context.newPage();

  // 1) Fig 6.7a — Negative: Invalid login rejected
  await logout(page);
  await page.goto(`${BASE_URL}/auth`, { waitUntil: 'networkidle' });
  await page.locator('input[type="email"]').fill('karim@soundwaeve.eg');
  await page.locator('input[type="password"]').fill('WrongPassword123!');
  await page.locator('button[type="submit"]').click();
  await page.waitForTimeout(1500);
  await page.screenshot({ path: path.join(OUT_DIR, 'fig-6-7a.png') });
  console.log('Captured fig-6-7a.png');

  // 2) Fig 6.12 — Signed QR Ticket modal for Booking 4 (consistent 2026 event + filled venue)
  await loginThroughUi(page, 'ahmed@attendee.eg', 'DemoPass2026!');
  await page.goto(`${BASE_URL}/`, { waitUntil: 'networkidle' });
  await page.waitForTimeout(1200);
  await page.goto(`${BASE_URL}/tickets`, { waitUntil: 'networkidle' });
  await page.waitForTimeout(1500);
  const ticketRow = page.locator('div', { hasText: 'SE-A2AA4B49' }).filter({ has: page.locator('button') }).last();
  const qrBtn = ticketRow.locator('button').last();
  await qrBtn.click();
  await page.waitForTimeout(1500);
  await page.screenshot({ path: path.join(OUT_DIR, 'fig-6-12.png') });
  console.log('Captured fig-6-12.png');

  // 3) Fig 6.11 — Arabic AI Assistant with category + city + budget (< 500 / أقل من 500)
  await logout(page);
  await page.goto(`${BASE_URL}/ai`, { waitUntil: 'networkidle' });
  await page.waitForTimeout(800);
  const arToggle = page.locator('button:has-text("العربية")');
  if (await arToggle.count()) {
    await arToggle.first().click();
    await page.waitForTimeout(500);
  }
  const chatInput = page.locator('input[type="text"], textarea').last();
  await chatInput.fill('عايز ورش عمل تك في القاهرة بميزانية أقل من 500 جنيه');
  await chatInput.press('Enter');
  await page.waitForTimeout(3000);
  await page.screenshot({ path: path.join(OUT_DIR, 'fig-6-11.png') });
  console.log('Captured fig-6-11.png');

  // 4) Fig 6.8 — Organizer Login and Live Dashboard
  await loginThroughUi(page, 'mona@techevents.eg', 'DemoPass2026!');
  await page.goto(`${BASE_URL}/organizer`, { waitUntil: 'networkidle' });
  await page.waitForTimeout(1500);
  await page.screenshot({ path: path.join(OUT_DIR, 'fig-6-8.png') });
  console.log('Captured fig-6-8.png');

  // 5) Fig 6.7b — Negative: Duplicate QR scan rejected at Gate Check-in
  const checkinNav = page.locator('aside button:has-text("ماسح وبوابات الدخول"), aside button:has-text("QR Gate Scanner")').first();
  await checkinNav.click();
  await page.waitForTimeout(1200);
  const manualInput = page.locator('input[placeholder*="رمز"], input[placeholder*="token"], input[placeholder*="code"], input[type="text"]').last();
  await manualInput.fill('SE-A69ECD70');
  const verifyBtn = page.locator('button:has-text("فحص"), button:has-text("Verify")').first();
  await verifyBtn.click();
  await page.waitForTimeout(1500);
  await page.screenshot({ path: path.join(OUT_DIR, 'fig-6-7b.png') });
  console.log('Captured fig-6-7b.png');

  // 6) Fig 6.9 — Smart Logistics Planner
  const logisticsNav = page.locator('aside button:has-text("المخطط اللوجستي الذكي"), aside button:has-text("AI Logistics Planner")').first();
  await logisticsNav.click();
  await page.waitForTimeout(1200);
  const numInputs = page.locator('input[type="number"]');
  if ((await numInputs.count()) >= 2) {
    await numInputs.nth(0).fill('800');
    await numInputs.nth(1).fill('250000');
  }
  const generateBtn = page.locator('button:has-text("توليد الخطة"), button:has-text("Generate Plan")').first();
  if (await generateBtn.count()) {
    await generateBtn.click();
    await page.waitForTimeout(2500);
  }
  await page.screenshot({ path: path.join(OUT_DIR, 'fig-6-9.png') });
  console.log('Captured fig-6-9.png');

  // 7) Fig 6.10 — B2B Marketplace RFQ & Side-by-Side Vendor Quotations
  const rfqCompNav = page.locator('aside button:has-text("مقارنة وترسية العروض"), aside button:has-text("Quote Comparison")').first();
  await rfqCompNav.click();
  await page.waitForTimeout(1500);
  const openRfqOption = page.locator('text=Full AV, Stage Lighting').first();
  if (await openRfqOption.count()) {
    await openRfqOption.click();
    await page.waitForTimeout(1000);
  }
  await page.screenshot({ path: path.join(OUT_DIR, 'fig-6-10.png') });
  console.log('Captured fig-6-10.png');

  await browser.close();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
