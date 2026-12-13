# تقرير توافق الواجهة الأمامية ↔ الباك اند ↔ خدمة الذكاء الاصطناعي

> **الحالة:** إغلاق التكامل بعد PR-A…G. الفجوات المغلقة معلَّمة Closed في القسم 14.  
> **سياق الفرع:** تحقيق 2026-12-09 على `feat/backend-phase3`؛ الإغلاق موثّق في 2026-12-13  
> **التاريخ:** 2026-12-09 (تحديث توجيه: الباك يتبع الفرونت)
> **المصادر:** `frontend/src/services/*`، `frontend/src/types/*`، `backend/src/modules/*`، `backend/src/realtime/*`، `backend/prisma/schema.prisma`، `backend/ai-stub/*`، `ai-service/app/schemas/*`، `docs/backend/ai-contract.md`  
> **قرار معماري:** [`docs/adr/0003-frontend-led-api-and-role-scoped-ai.md`](./adr/0003-frontend-led-api-and-role-scoped-ai.md)  
> **خطة التنفيذ:** [`docs/INTEGRATION-PLAN.md`](./INTEGRATION-PLAN.md)

---

## 1. الملخص التنفيذي

الواجهة الأمامية (Frontend) عبارة عن نموذج أولي لمرحلة Phase 5: React مع Vite وAxios وSocket.IO. تتصل بـ `http://localhost:5000/api/v1`، وتستخدم Socket.IO لبوابة الحضور، وتمرّر محادثة الذكاء عبر الباك اند (`POST /ai/chat`). أغلب شاشات المنظم والمورد والإدارة ما زالت تعتمد بيانات `mock/`. المتغير `VITE_ENABLE_MOCK_FALLBACK` افتراضيًا `true`، لذلك تبدو التدفقات ناجحة حتى لو العقود غير متطابقة.

الباك اند (Modular Monolith) يعرض سطح `/api/v1` واسعًا، مع تعدادات Prisma بصيغة `SCREAMING_SNAKE_CASE`، وSocket.IO على المسار `/realtime`، وعميل AI داخلي نحو `/internal/v1`. **اليوم** ما زال كثير من مسارات التشغيل/التحقق يعتمد `ai-stub`، بينما **التوجيه المعتمد** أن خادم الذكاء = **`ai-service` (FastAPI)**.

**الحكم (محدَّث حسب توجيه المنتج)**

| الحد الفاصل | مصدر الحقيقة | اتجاه التعديل |
|---|---|---|
| العقد العام للويب (`/api/v1` + أحداث Socket التي يستخدمها العميل) | **الواجهة الأمامية** | **الباك اند** يقدّم presenters/parsers توافق أسماء الحقول ونماذج العرض |
| التخزين الداخلي (Prisma enums / جداول) | الباك اند | يبقى `SCREAMING_SNAKE`؛ التحويل على حدود HTTP/Socket فقط |
| خادم الذكاء التشغيلي | **`ai-service` FastAPI** | الباك يوجّه `AI_SERVICE_URL` إلى FastAPI؛ الـ stub غير معتمد |
| منطق المساعد والشات ودور كل Actor | منطق المنتج + RBAC | الباك يحقن الدور؛ **FastAPI** ينفّذ الاقتراح الواعي بالدور |
| عقد AI الداخلي HTTP | مخططات FastAPI + تنسيق الباك | تحديث `ai.contract`/التوثيق لتطابق FastAPI؛ fallback للطوارئ فقط |

**مساعد ذكي واعٍ بالدور (متطلب منتج)**

| الدور | ماذا يفعل المساعد |
|---|---|
| الحاضر (Attendee) | أسئلة عامة، ترشيح فعاليات، مساعدة الاكتشاف |
| المنظم (Organizer) | لوجستيات، مساعدة إنشاء/إدارة فعالية، تقارير وإحصائيات لفعالياته |
| المورد (Vendor) | مساعدة تخص الكتالوج وRFQ والعروض والطلبات الخاصة بالمورد |
| سوبر أدمن (Admin) | تقارير المنصة ومساعدة تشغيل/إشراف ضمن صلاحيات الأدمن |

الشات يجب أن يعرف نوع المستخدم من جلسة الباك اند (JWT/RBAC)، لا من اختيار حر في الواجهة alone.

---

## 2. الطوبولوجيا الحالية

```text
المتصفح (Vite :5173)
  ├── REST  → VITE_API_BASE_URL  → Backend Express :5000 /api/v1
  ├── WS    → VITE_SOCKET_URL    → Backend Socket.IO (الواجهة حاليًا: مسار/أحداث خاطئة)
  └── واجهة AI → POST /api/v1/ai/* → Backend aiClient → /internal/v1/*
                                                  ├── الهدف المعتمد: ai-service FastAPI (:8000)
                                                  ├── طوارئ: in-process fallback في الباك
                                                  └── تاريخي/اختبار فقط: ai-stub (غير معتمد للمنتج)
```

### متغيرات البيئة (الواجهة)

| المتغير | الافتراضي | ملاحظات |
|---|---|---|
| `VITE_API_BASE_URL` | `http://localhost:5000/api/v1` | يطابق API العام للباك اند |
| `VITE_SOCKET_URL` | `http://localhost:5000` | المضيف فقط؛ الواجهة لا تضبط مسار Socket |
| `VITE_AI_BASE_URL` | `http://localhost:8000/internal/v1` | موجود في `.env.example`؛ **`aiService.ts` لا يستخدمه** (وهذا صحيح معماريًا) |
| `VITE_ENABLE_MOCK_FALLBACK` | `true` ما لم يُضبط على `"false"` | يخفي فشل التوافق |

---

## 3. خريطة الواجهة الأمامية

### 3.1 التقنية والهيكل

| البند | المكان |
|---|---|
| التقنية | React 18، Vite 6، TypeScript، Tailwind، Axios، Socket.IO client، React Router 7 |
| المدخل | `frontend/src/main.tsx`، `frontend/src/App.tsx` |
| الميزات | `frontend/src/features/{attendee,organizer,vendor,admin,shared,system}` |
| خدمات API الفعلية | `authService`، `eventsService`، `ticketsService`، `aiService`، `socketService`، `apiClient` |
| الأنواع / التعدادات | `frontend/src/types/index.ts`، `organizer.ts`، `vendor.ts` |
| البيانات الوهمية | `frontend/src/mock/*` (مستخدمة بكثافة خارج طبقة الخدمات الرفيعة) |
| الترجمة | `frontend/src/i18n/` (RTL/LTR)؛ الذكاء يقبل `language?: 'ar' \| 'en'` |

### 3.2 غلاف الاستجابة الموحّد (متوافق)

نوع `ApiResponse<T>` في `apiClient.ts` يطابق فكرة غلاف الباك اند:

```ts
{ success: boolean; data?: T; meta?: {...}; error?: { code; message; details? } }
```

هذا الجزء متوافق. أسماء الحقول **داخل** `data` غير متوافقة.

### 3.3 توقعات عميل المصادقة

الملف: `frontend/src/services/authService.ts`

| الاستدعاء | ما ترسله / تتوقعه الواجهة |
|---|---|
| `POST /auth/login` | الجسم: `{ email, password?, role? }`. بيانات النجاح: `{ user, token, refreshToken }` |
| تخزين التوكن | `localStorage['eviq-jwt-token']`، `eviq-refresh-token`، `eviq-auth` |
| ترويسة Bearer | `Authorization: Bearer <token>` |
| `POST /auth/logout` | بأفضل جهد |
| `POST /auth/forgot-password` | `{ email }` |
| `POST /auth/verify-email` | `{ code }` |
| تدوير Refresh | **غير منفّذ** في خدمات الواجهة |

`UserProfile.role` اتحاد بحروف صغيرة: `'attendee' | 'organizer' | 'vendor' | 'admin'`.  
`UserProfile.id` معرّف في الواجهة كـ `string`.

### 3.4 توقعات عميل الفعاليات

الملف: `frontend/src/services/eventsService.ts`  
النوع: `EventItem` في `types/index.ts`

| الاستدعاء | افتراض الواجهة |
|---|---|
| `GET /events` | `data` من نوع `EventItem[]` |
| `GET /events/:id` | `data` من نوع `EventItem` |
| `POST /events` | الجسم `Partial<EventItem>` بشكل واجهة العرض |

حقول `EventItem` تشمل: `cat`، `left`، `img`، `venue` (نص)، `date`، `price`، `titleAr`، وحالة بصيغة Title-Case. هذا **نموذج عرض**، وليس DTO الفعالية في Prisma/OpenAPI.

### 3.5 الحجوزات / التذاكر / البوابة

الملف: `frontend/src/services/ticketsService.ts`

| الاستدعاء | افتراض الواجهة |
|---|---|
| `POST /bookings` | الجسم `{ eventId, tierId: string, quantity, attendees? }` → يرجع `{ booking, tickets }` مؤكَّدًا مباشرة |
| `POST /checkins/verify` | الجسم `{ qrToken }` → `{ valid, ticket?, message, code: 'ADMIT'\|'DUPLICATE'\|'INVALID'\|'REVOKED' }` |

حالات الحجز في الواجهة: `Pending | Confirmed | Cancelled | Completed` (بدون `Expired`).  
حالات التذكرة: `Reserved | Confirmed | Used | Cancelled`.

### 3.6 توقعات Socket.IO في الواجهة

الملف: `frontend/src/services/socketService.ts`

| البند | الواجهة اليوم |
|---|---|
| الاتصال | `io(SOCKET_URL)` بالمسار الافتراضي `/socket.io` |
| المصادقة | **لا يوجد** (`handshake.auth` غير مضبوط) |
| الانضمام | emit `join_gate_room` `{ eventId }` |
| المغادرة | emit `leave_gate_room` `{ eventId }` |
| الاستماع | `attendance_update` بالشكل `{ eventId, ticketId, attendeeName, admittedCount, totalCapacity, timestamp }` |

### 3.7 توقعات عميل الذكاء

الملف: `frontend/src/services/aiService.ts`

| البند | الواجهة اليوم |
|---|---|
| المسار | `POST /ai/chat` على **الباك اند** (صحيح؛ الدور من JWT فقط إن وُجد) |
| المصادقة | اختيارية: الزائر بدون JWT يُعامل كـ **ATTENDEE**؛ عند وجود JWT يلزم `ai.chat` |
| الطلب | `{ message, language?, currentSlots?, sessionId? }` |
| الاستجابة | `{ reply, extractedSlots?, suggestedEventIds?, sessionId?, assistantMode?, role? }` |
| شكل الـ slots | `category`، `city`، `dateRange?`، `budgetMax?`، `format?: 'In-Person'\|'Online'\|'Hybrid'` |
| داخليًا | الباك يحوّل إلى FastAPI `/nlp/chat` (`reply_text` / `extracted_slots`) ثم يقدّم DTO الفرونت |

### 3.8 نطاقات ما زالت على Mock (بدون خدمات API مخصصة بعد)

إدارة RFQ / السوق / عروض الأسعار / أوامر الخدمة للمنظم، وKYC / الكتالوج / عروض المورد، وطوابير الإدارة والمراجعات والنزاعات والبث والتصنيفات ولوحات التحليلات تعتمد غالبًا على `frontend/src/mock/*` وحالة الـ context. كثير من هذه المسارات موجود أصلًا في الباك اند.

---

## 4. خريطة الباك اند (ما يجب أن تطابقه الواجهة)

### 4.1 واقع المصادقة

الملف: `backend/src/modules/auth/auth.service.ts` + `auth.presenter.ts`

تسجيل الدخول/التجديد يُقدَّمان للفرونت كـ:

```ts
{
  token: string;          // عقد الفرونت (مع accessToken للتوافق)
  refreshToken: string;
  user: PublicAuthUser;   // role = attendee|organizer|vendor|admin
}
```

`AuthView` يستدعي `authService.login` / `register` ضد `/api/v1/auth/*` (مع mock fallback عند `VITE_ENABLE_MOCK_FALLBACK≠false`).  
التحقق من البريد يقبل `{ code }` أو `{ token }`. حسابات التجربة في الـ seed: `ahmed@attendee.eg` / `mona@techevents.eg` / `karim@soundwave.eg` / `admin@eviq.eg` بكلمة `DemoPass2026!`.

### 4.2 تعدادات Prisma (مصدر الحقيقة)

من `backend/prisma/schema.prisma`:

| النطاق | قيم الباك اند |
|---|---|
| الأدوار | `ATTENDEE`، `ORGANIZER`، `VENDOR`، `ADMIN` |
| حالة الفعالية | `DRAFT`، `PENDING_APPROVAL`، `APPROVED`، `REJECTED`، `PUBLISHED`، `ACTIVE`، `COMPLETED`، `CANCELLED` |
| حالة الحجز | `PENDING`، `CONFIRMED`، `CANCELLED`، `EXPIRED`، `COMPLETED` |
| حالة التذكرة | `RESERVED`، `CONFIRMED`، `USED`، `CANCELLED` |
| صيغة الفعالية (عقد AI) | `IN_PERSON`، `ONLINE`، `HYBRID` |

تسميات الواجهة بصيغة Title-Case / بمسافات هي للعرض فقط.

### 4.3 واقع الحجوزات

الملف: `backend/src/modules/bookings/bookings.schemas.ts`

```ts
POST /bookings
{
  eventId: number;
  items: [{ ticketTypeId: number; quantity: number }, ...];
}
```

التدفق:

1. إنشاء حجز → عادة `PENDING` (حجز مؤقت للمخزون).  
2. `POST /bookings/:id/pay` → الدفع + إصدار التذاكر/QR.  
3. المحفظة عبر `GET /tickets/me` (ومسارات القوائم ذات الصلة).

الواجهة حاليًا تدمج الإنشاء + الدفع + الإصدار في استدعاء واحد مناسب للـ mock.

### 4.4 واقع check-in

| البند | الباك اند |
|---|---|
| الجسم | `{ token: string }` (`checkins.schemas.ts`) |
| أكواد الفشل | تشمل `FORGED`، `ALREADY_USED`، … (وليست مجموعة عرض الواجهة `ADMIT`/`DUPLICATE`) |
| مقاييس النجاح | `checkedInCount`، `totalCapacity` |
| الصلاحية | `checkins.verify` |

### 4.5 واقع Socket.IO

الملفات: `backend/src/realtime/events.ts`، `socket.ts`

| البند | الباك اند |
|---|---|
| المسار | `/realtime` |
| المصادقة | `socket.handshake.auth.token` = JWT؛ المستخدم يجب أن يكون `ACTIVE` |
| الانضمام | العميل → `join_event` `{ eventId }` مع ack `{ success, error? }` |
| الغرفة | `event:<id>` (مالك المنظم أو `ADMIN` فقط) |
| البث | الخادم → `attendance_update` `{ eventId, checkedInCount, totalCapacity }` |
| غرفة المستخدم | انضمام تلقائي لـ `user:<id>` لأحداث `notification` |

**لا يوجد** في الباك اند `join_gate_room` / `leave_gate_room`.

### 4.6 واقع محادثة AI العامة

المخطط المواجه للواجهة (`ai.schemas.ts`):

```ts
POST /api/v1/ai/chat
{ message: string; sessionId?: uuid }
```

ثم يبني الباك اند طلب NLP **داخليًا** (`ai.contract.ts`) مع `language` و`history` و`currentSlots` و`reference.categories/cities`، ويتحقق من مخرجات الذكاء قبل البحث عن فعاليات. حقول الواجهة الإضافية (`language`، `currentSlots`) ليست ضمن مخطط Zod العام كما هو مكتوب.

---

## 5. خريطة خدمة الذكاء الاصطناعي

### 5.1 FastAPI الحقيقي (`ai-service`)

الملف: `ai-service/app/schemas/nlp.py`  
المسار: `POST /internal/v1/nlp/chat`

**الطلب**

```text
session_id, message, history[], locale
```

**بيانات الاستجابة**

```text
is_complete, missing_slots[], extracted_slots, reply_text, query_filters
```

أسماء الـ slots مثل `location`، `budget_min` / `budget_max`، `date_range`، إلخ.

### 5.2 العقد الداخلي للباك اند + الـ stub

الملفات: `backend/src/modules/ai/ai.contract.ts`، `backend/ai-stub/*`

**الطلب**

```text
message, language, history[], currentSlots, reference.{categories,cities}
```

**الاستجابة**

```text
reply, slots, intent (SEARCH|SMALLTALK|UNKNOWN)
```

الـ slots تستخدم `city`، `maxBudget`، `dateFrom`/`dateTo`، `format: IN_PERSON|ONLINE|HYBRID`.

### 5.3 النتيجة

توجيه `aiClient` في الباك اند إلى `ai-service:8000` الحقيقي **بدون محوّل (adapter)** سيفشل في التحقق من الطلب/الاستجابة. التوافق اليوم قائم فقط مع `ai-stub`.

قاعدة ADR-0002 ما زالت سارية: الذكاء يقترح، الباك اند يتحقق، المستخدم يؤكد، ثم يحدث التنفيذ التجاري.

---

## 6. جداول الفجوات

### 6.1 الواجهة ↔ الباك اند

| المعرّف | الموضوع | الواجهة تتوقع | الباك اند يوفّر | أين التغيير | التغيير المطلوب بالضبط |
|---|---|---|---|---|---|
| FE-BE-01 | حقل توكن الدخول | `data.token` | `data.accessToken` | **الواجهة** (مفضّل) | قراءة `accessToken` مع الإبقاء على التخزين في `eviq-jwt-token` |
| FE-BE-02 | حالة الأحرف في الدور | `attendee`… | `ATTENDEE`… | **الواجهة** | Mapper من `RoleName → Role` للتوجيه والواجهة |
| FE-BE-03 | نوع معرّف المستخدم | `string` | `number` | **الواجهة** | قبول الرقم أو `String(id)` مرة واحدة عند الحد |
| FE-BE-04 | حقل تحقق البريد | `{ code }` | `{ token }` | **الواجهة** أو **الباك اند** | توحيد الاسم؛ تغيير الواجهة أصغر إذا كانت الرسائل ترسل `token` أصلًا |
| FE-BE-05 | تجديد التوكن | ناقص | `POST /auth/refresh` | **الواجهة** | اعتراض refresh قبل تسجيل الخروج القسري عند 401 |
| FE-BE-06 | تعدادات الحالة | Title Case | SCREAMING_SNAKE | **الواجهة** | mappers ثنائية الاتجاه؛ إضافة `EXPIRED` لاتحاد الحجز |
| FE-BE-07 | تسميات صيغة الفعالية | `In-Person` | `IN_PERSON` | **الواجهة** | تحويل للعرض ولـ slots الذكاء |
| FE-BE-08 | DTO قائمة/تفاصيل الفعالية | نموذج `EventItem` | DTO علائقي (`startAt`، `coverImagePath`، كائن venue، slug التصنيف، الكميات…) | **الواجهة** | إضافة `toEventItem(dto)`؛ التوقف عن إرسال `EventItem` خام عند الإنشاء |
| FE-BE-09 | جسم إنشاء الفعالية | جزئي من الواجهة | مخطط Zod للإنشاء (venueId/format/startAt/…) | **الواجهة** | بناء payload من معالج الإنشاء مطابق لـ OpenAPI |
| FE-BE-10 | جسم إنشاء الحجز | `{ tierId, quantity }` | `{ items: [{ ticketTypeId, quantity }] }` | **الواجهة** | إرسال `items`؛ تحويل معرّف الفئة إلى رقم `ticketTypeId` |
| FE-BE-11 | دورة الحجز | الإنشاء يرجع تذاكر مؤكدة | إنشاء → دفع → تذاكر | **الواجهة** | بعد الإنشاء استدعاء `POST /bookings/:id/pay` ثم تحميل المحفظة |
| FE-BE-12 | جسم check-in | `{ qrToken }` | `{ token }` | **الواجهة** (مفضّل) | إعادة تسمية الحقل في `verifyGateQR` |
| FE-BE-13 | أكواد نتيجة check-in | `ADMIT` / `DUPLICATE` / … | `FORGED` / `ALREADY_USED` / … | **الواجهة** | تحويل أكواد الباك اند لحالات واجهة البوابة؛ أو DTO عرض رفيع في الباك اند |
| FE-BE-14 | مسار Socket | `/socket.io` الافتراضي | `/realtime` | **الواجهة** | `io(url, { path: '/realtime', auth: { token } })` |
| FE-BE-15 | أسماء انضمام/مغادرة Socket | `join_gate_room` / `leave_gate_room` | `join_event` (+ ack) | **الواجهة** | إعادة تسمية الـ emits؛ معالجة أخطاء الـ ack |
| FE-BE-16 | حمولة الحضور | `admittedCount`، `ticketId`، `attendeeName`، `timestamp` | `checkedInCount`، `totalCapacity`، `eventId` | **الواجهة** | مطابقة حمولة الباك اند؛ اشتقاق إضافات العرض محليًا إن لزم |
| FE-BE-17 | وحدات API ناقصة في الواجهة | mocks لـ RFQ/KYC/admin/… | وحدات `/api/v1` موجودة | **الواجهة** | خدمات جديدة حسب OpenAPI؛ إخراج الـ mocks خلف أعلام ميزات |
| FE-BE-18 | الـ mock fallback | مفعّل افتراضيًا | أخطاء حقيقية | إعداد **الواجهة** | ضبط `VITE_ENABLE_MOCK_FALLBACK=false` للتكامل |

تحسينات اختيارية في الباك اند (غير لازمة إذا عملت الواجهة التحويل بشكل صحيح):

- اسم بديل `token` بجانب `accessToken` في استجابة الدخول.  
- طبقة أكواد عرض لـ check-in.  
تجنّب تغيير تهجئة تعدادات Prisma إلى Title Case.

### 6.2 الباك اند ↔ خدمة الذكاء

| المعرّف | الموضوع | عقد الباك اند / الـ stub | `ai-service` الحقيقي | أين التغيير | التغيير المطلوب بالضبط |
|---|---|---|---|---|---|
| BE-AI-01 | شكل طلب NLP | `language`، `currentSlots`، `reference` | `session_id`، `locale` | **الباك اند + التوثيق** (مفضّل) | إعادة كتابة `ai.contract.ts` / stub / fallback لنماذج FastAPI **أو** إضافة محوّل بالاتجاهين |
| BE-AI-02 | شكل استجابة NLP | `reply`، `slots`، `intent` | `reply_text`، `extracted_slots`، `query_filters`، `is_complete`، `missing_slots` | نفس المكان | مخطط واحد رسمي؛ إعادة توليد `docs/backend/ai-contract.schemas.json` |
| BE-AI-03 | أسماء حقول الـ slots | `city`، `maxBudget`، `dateFrom`/`dateTo` | `location`، `budget_max`، `date_range` | نفس المكان | تسمية واحدة من الطرف إلى الطرف |
| BE-AI-04 | هدف التشغيل | يعمل مع `ai-stub` | ينكسر مع FastAPI كما هو | **إعداد الباك اند + المحوّل** | لا تبدّل `AI_BASE_URL` قبل توحيد العقد |
| BE-AI-05 | انحراف التوثيق | `docs/backend/ai-contract.md` يطابق الـ stub | FastAPI أقرب لأسلوب خارطة AI/PRD | **docs + ADR إن لزم** | تسجيل القرار: FastAPI هو API الداخلي الرسمي للذكاء |

### 6.3 الواجهة ↔ الذكاء (عبر الباك اند)

| المعرّف | الموضوع | الواجهة | الباك اند العام `/ai/chat` | أين التغيير |
|---|---|---|---|---|
| FE-AI-01 | حقول الطلب | ترسل `language`، `currentSlots` | Zod يسمح بـ `message` و`sessionId` اختياري | توسيع المخطط العام في الباك اند **أو** حذف الزوائد من الواجهة وترك كشف اللغة للخادم |
| FE-AI-02 | حقول الاستجابة | `reply`، `extractedSlots`، `suggestedEventIds` | تُركَّب بعد NLP + بحث قاعدة البيانات | توثيق DTO عام ثابت في OpenAPI؛ تطابق أنواع الواجهة معه حرفيًا |
| FE-AI-03 | عرض الـ slots | `budgetMax`، `In-Person` | تعدادات داخلية/AI بصيغ مختلفة | التحويل عند حد الواجهة بعد تحقق الباك اند |

---

## 7. ما الذي يتغير في الباك اند تحديدًا (قائمة تحقق)

استخدم هذه القائمة عند التنفيذ على `feat/backend-phase3` (أو فرع واجهة منفصل). البنود المذكورة كـ **إلزامي** تمنع التكامل الحقيقي.

### إلزامي (الباك اند)

1. **توحيد عقد AI الداخلي مع `ai-service`**  
   - تحديث `src/modules/ai/ai.contract.ts`  
   - تحديث `ai-stub/server.ts` ومنطق الـ stub  
   - تحديث الـ fallback داخل العملية  
   - تحديث `docs/backend/ai-contract.md` و`ai-contract.schemas.json`  
   - إعادة تشغيل `npm run docs:ai` ومجموعات تحقق AI  

2. **نشر DTO عام ثابت لمحادثة AI** للواجهة في OpenAPI  
   - ما تستلمه الواجهة بعد تحقق الباك اند/البحث (`reply`، slots، فعاليات مقترحة، المصدر FALLBACK|AI، إلخ)  
   - مواءمة إدخال `ai.schemas.ts` العام مع ما تحتاجه الواجهة فعليًا (`sessionId`، وربما `language`)

3. **الإبقاء على عقد Socket موثّقًا دون تغيير إلا بعد تكييف الواجهة**  
   - المسار `/realtime`، الأحداث `join_event` / `attendance_update` / `notification`  
   - إن أراد المنتج دخول موظفي البوابة (غير المنظم) للغرفة، فهذا **تغيير قاعدة صلاحيات في الباك اند** ويحتاج قرار منتج صريح

### يُفضَّل (الباك اند، صغير)

4. اسم بديل اختياري في استجابة الدخول: `token` = `accessToken` لتسهيل ترحيل الواجهة.  
5. طبقة أكواد عرض اختيارية لـ check-in (مثل تحويل `ALREADY_USED` → `DUPLICATE` في الواجهة) دون تغيير تعدادات التخزين.  
6. التأكد أن CORS / `FRONTEND_URL` يسمحان بأصل Vite مع الترويسات التي يستخدمها Axios + Socket.

### ممنوع (الباك اند)

7. لا تعِد تسمية تعدادات Prisma إلى Title Case لملاءمة الواجهة.  
8. لا تجعل اختصارات عرض `EventItem` (`cat`، `left`، `img`) هي نموذج API الرسمي.  
9. لا تسمح للذكاء بتعديل الحجوزات/RFQ/التذاكر (ADR-0002).

---

## 8. ما الذي يتغير في الواجهة تحديدًا (قائمة تحقق)

### إلزامي

1. المصادقة: `accessToken`، تحويل الدور، اسم حقل التحقق، اعتراض refresh.  
2. الفعاليات: تحويل DTO → `EventItem`؛ payloads الإنشاء/التحديث من OpenAPI.  
3. الحجوزات: `items[].ticketTypeId`؛ خطوة الدفع؛ جلب المحفظة.  
4. check-in: `{ token }`؛ تحويل أكواد أخطاء الباك اند.  
5. Socket: `path: '/realtime'`، مصادقة JWT، `join_event`، حمولة الحضور من الباك اند.  
6. الذكاء: استهلاك DTO العام الموثّق لـ `/ai/chat` فقط.  
7. إيقاف الـ mock fallback في بيئات التكامل.

### يُفضَّل

8. إضافة خدمات للسوق والموردين/KYC وRFQ والإدارة والإشعارات والنزاعات عبر OpenAPI.  
9. مركزية التحويلات تحت مسار مثل `frontend/src/mappers/`.  
10. إبقاء التسميات ثنائية اللغة في طبقة العرض؛ وإرسال تعدادات الآلة على الشبكة.

---

## 9. ما الذي يتغير في `ai-service` تحديدًا

### القرار المعتمد: FastAPI هو الخادم

1. تثبيت/تطوير نماذج Pydantic في `ai-service` كعقد داخلي رسمي (مع السلوك الواعي بالدور).  
2. الباك اند يتكيّف مع FastAPI (`ai.contract` / `aiClient` / التوثيق / سكربتات التشغيل والتحقق).  
3. الـ stub لا يُستخدم كخادم منتج؛ يُرحَّل عنه ثم يُهمَّش أو يُحذف.  
4. الـ fallback داخل Node يبقى لمسار الطوارئ فقط (ADR-0002).

---

## 10. مستندات مشتركة يجب تحديثها عند التنفيذ

| المستند | السبب |
|---|---|
| `docs/backend/ai-contract.md` | حقيقة طلب/استجابة AI الداخلي |
| `docs/backend/ai-contract.schemas.json` | بوابة المخططات المولَّدة |
| `docs/backend/openapi.json` | API العام المواجه للواجهة |
| `docs/ARCHITECTURE.md` | تذكير بالغلاف وSocket وقاعدة AI الذهبية |
| `docs/adr/` | ADR جديد إذا تغيّرت ملكية عقد AI |
| `GLOSSARY.md` | فقط إذا ظهرت مصطلحات دومين جديدة |

---

## 11. ترتيب التنفيذ المقترح

1. مصادقة الواجهة + refresh + تحويل الدور (يفتح كل المسارات المحمية).  
2. تحويل قائمة/تفاصيل الفعاليات في الواجهة.  
3. إنشاء الحجز → الدفع → محفظة التذاكر في الواجهة.  
4. مواءمة Socket بوابة الحضور في الواجهة.  
5. توحيد عقد الباك اند ↔ AI + تحديث stub/fallback.  
6. مواءمة DTO العام للذكاء في الواجهة.  
7. استبدال mocks المنظم/المورد/الإدارة بخدمات حقيقية.  
8. إيقاف الـ mock fallback في بيئة التكامل.

---

## 12. مراسي الأدلة (ملفات أساسية)

| الاهتمام | المسار |
|---|---|
| قاعدة API وغلاف الواجهة | `frontend/src/services/apiClient.ts` |
| مصادقة الواجهة | `frontend/src/services/authService.ts` |
| فعاليات الواجهة | `frontend/src/services/eventsService.ts` |
| تذاكر/check-in الواجهة | `frontend/src/services/ticketsService.ts` |
| ذكاء الواجهة | `frontend/src/services/aiService.ts` |
| Socket الواجهة | `frontend/src/services/socketService.ts` |
| تعدادات/نماذج عرض الواجهة | `frontend/src/types/index.ts` |
| عيّنة بيئة الواجهة | `frontend/.env.example` |
| حمولة دخول الباك اند | `backend/src/modules/auth/auth.service.ts` |
| مخطط الحجز في الباك اند | `backend/src/modules/bookings/bookings.schemas.ts` |
| مخطط check-in في الباك اند | `backend/src/modules/checkins/checkins.schemas.ts` |
| Socket الباك اند | `backend/src/realtime/events.ts`، `socket.ts` |
| مخطط AI العام في الباك اند | `backend/src/modules/ai/ai.schemas.ts` |
| عقد AI الداخلي في الباك اند | `backend/src/modules/ai/ai.contract.ts` |
| AI stub | `backend/ai-stub/server.ts` |
| تعدادات Prisma | `backend/prisma/schema.prisma` |
| مخططات NLP في FastAPI | `ai-service/app/schemas/nlp.py` |

---

## 13. خارج نطاق هذا التقرير

- تنفيذ الإصلاحات.  
- إعادة تشغيل `verify:all` / حزم الأدلة كاملة.  
- إعادة تصميم شاشات الواجهة.  
- اختيار سياسة المنتج النهائية لدخول غير المنظم إلى غرف Socket الخاصة بالبوابة (يحتاج قرارًا بشريًا).

---

## 14. حالة الإغلاق بعد التكامل (2026-12-13)

الأقسام 1–12 تصف فجوات ما قبل التنفيذ. الجدول التالي هو الحالة بعد presenters الباك وربط البوابات. العقد العام للويب يبقى شكل الفرونت، والتخزين يبقى تعدادات Prisma.

| المعرّف | الحالة | الوضع الحالي |
|---|---|---|
| FE-BE-01 | Closed | `POST /auth/login` و`refresh` يعيدان `token` مع الإبقاء على `accessToken`. الواجهة تخزّن `data.token`. |
| FE-BE-02 | Closed | `auth.presenter.ts` يعيد الدور بحروف صغيرة: `attendee` \| `organizer` \| `vendor` \| `admin`. |
| FE-BE-03 | Closed | `user.id` يُقدَّم كنص. |
| FE-BE-04 | Closed | `POST /auth/verify-email` يقبل `{ code }` و`{ token }`. |
| FE-BE-05 | Closed | عند 401، عدا مسارات الدخول والتسجيل والاستعادة، تستدعي الواجهة `POST /auth/refresh` وتعيد الطلب مرة واحدة. فشل التجديد يمسح الجلسة. تسجيل الخروج يرسل `{ refreshToken }`. |
| FE-BE-06 | Closed | حالات العرض Title-Case على حدود HTTP؛ التخزين يبقى `SCREAMING_SNAKE`. |
| FE-BE-07 | Closed | صيغة الفعالية تُحوَّل عند حد العرض (`In-Person` مقابل `IN_PERSON`). |
| FE-BE-08 | Closed | قوائم وتفاصيل الفعاليات تُقدَّم بشكل `EventItem`. |
| FE-BE-09 | Closed | إنشاء الفعالية يقبل الجسم القانوني أو شكل الفرونت. |
| FE-BE-10 | Closed | `POST /bookings` يقبل `{ items }` أو `{ tierId, quantity }`. |
| FE-BE-11 | Closed | شكل الفرونت يضبط `confirmImmediately` ويعيد `{ booking, tickets }`. |
| FE-BE-12 | Closed | `POST /checkins/verify` يقبل `qrToken` كبديل لـ `token`. |
| FE-BE-13 | Closed | الاستجابة تتضمن أكواد العرض `ADMIT` \| `DUPLICATE` \| `INVALID` \| `REVOKED`. |
| FE-BE-14 | Closed | الخادم يثبّت `/realtime` و`/socket.io`. العميل يرسل JWT في `auth.token`. |
| FE-BE-15 | Closed | `join_gate_room` / `leave_gate_room` أسماء بديلة لنفس صلاحيات `join_event` / `leave_event`. |
| FE-BE-16 | Closed | `attendance_update` يتضمن `admittedCount` مساويًا لـ `checkedInCount` مع الحقول الاختيارية للعرض. |
| FE-BE-17 | Closed | بوابات المنظم والمورد والإدارة الحرجة تقرأ API الحي عند `VITE_ENABLE_MOCK_FALLBACK=false`. المحفظة والمفضلة والإشعارات والملف الشخصي وتفاصيل الفعالية تُحمَّل من الخادم. صورة التذكرة المعروضة هي `qrImageDataUrl` الصادرة من `GET /tickets/:id/qr`. إعدادات الأدمن بلا مخزن، وإعدادات تحويل المورد بلا واجهة حفظ، وسجل البث داخل الجلسة تبقى غير محفوظة على الخادم ولا تُعرض كبيانات تجريبية. |
| FE-BE-18 | Closed | `frontend/.env.example` يضبط `VITE_ENABLE_MOCK_FALLBACK=false` للتكامل. إذا غاب المتغير يبقى المسار الاحتياطي مفعّلًا لأن الشرط هو `!== 'false'`. |
| BE-AI-01 | Closed | الباك يحوّل عقده الداخلي إلى صيغة FastAPI عبر `ai.fastapi.adapter.ts` للمحادثة والتوصية والتجهيزات ومطابقة الموردين. |
| BE-AI-02 | Closed | استجابة FastAPI (`reply_text`, `extracted_slots`) تُحوَّل قبل التحقق والبحث. |
| BE-AI-03 | Closed | أسماء الـ slots تُطبَّع عند المحوّل ثم تُقدَّم للواجهة. |
| BE-AI-04 | Closed | الافتراضي `AI_SERVICE_URL=http://localhost:8000/internal/v1` و`AI_ENABLED=true`. `npm run ai:stub` للاختبار فقط. |
| BE-AI-05 | Closed | `docs/backend/ai-contract.md` يصف FastAPI كعقد داخلي رسمي. |
| FE-AI-01 | Closed | المخطط العام يقبل `language` و`currentSlots`. الدور يُؤخذ من الجلسة ويتجاهل أي `role` في الجسم. |
| FE-AI-02 | Closed | الاستجابة العامة للواجهة: `reply`, `extractedSlots`, `suggestedEventIds`, `sessionId`. |
| FE-AI-03 | Closed | تحويل صيغ العرض يتم بعد تحقق الباك. |

المسار الحرج للتكامل المحلي: الواجهة `:5173` → الباك `:5000/api/v1` → FastAPI `:8000/internal/v1`. سقوط FastAPI يستخدم fallback الكلمات/SQL داخل الباك، وليس `ai-stub`.

دخان متعدد الخدمات: [`docs/INTEGRATION-SMOKE.md`](./INTEGRATION-SMOKE.md).
