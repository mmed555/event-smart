// Terms of Service and Privacy Policy, from the team website
// (frontend/src/features/shared/TermsPrivacyView.tsx). Static content.

class LegalSection {
  const LegalSection(
      {required this.id,
      required this.number,
      required this.title,
      required this.titleAr,
      required this.tocTitle,
      required this.tocTitleAr,
      required this.body,
      required this.bodyAr});
  final String id;
  final int number;
  final String title;
  final String titleAr;

  /// The shorter title in the table of contents.
  final String tocTitle;
  final String tocTitleAr;
  final String body;
  final String bodyAr;
}

const legalUpdated = 'November 1, 2026';
const legalUpdatedAr = '1 نوفمبر 2026';

const termsSections = [
  LegalSection(
    id: 't1',
    number: 1,
    title: 'Eligibility, Accounts, and RBAC',
    titleAr: 'الأهلية، الحسابات، وصلاحيات الوصول (RBAC)',
    tocTitle: 'Eligibility & Account',
    tocTitleAr: 'الأهلية وحساب المستخدم',
    body:
        'By using Smart Event, you represent that you are at least 18 years old and legally competent. The system enforces Role-Based Access Control (RBAC) across Attendees, Organizers, Vendors, and Admins. Attempting to bypass access controls is strictly prohibited.',
    bodyAr:
        'باستخدام منصة Smart Event، فإنك تقر بأن عمرك لا يقل عن 18 عاماً وأنك مؤهل قانونياً لإبرام العقود. تنقسم المنظومة إلى أربعة أدوار صلاحية رئيسية (حاضر، منظم فعاليات، شركة تنفيذ/مورد، ومشرف عام)، ويلتزم كل مستخدم بعدم محاولة تجاوز حدود صلاحياته المعتمدة.',
  ),
  LegalSection(
    id: 't2',
    number: 2,
    title: 'Digital QR Tickets & Gate Anti-Replay Protection',
    titleAr: 'تذاكر الـ QR وحماية بوابات الدخول من إعادة الاستخدام',
    tocTitle: 'QR Tickets & Anti-Replay',
    tocTitleAr: 'تذاكر QR وأمان البوابات',
    body:
        'Tickets carry HMAC-SHA256 cryptographically signed tokens. Verification executes within an atomic database transaction transitioning the ticket state to USED once. Duplicate screenshot attempts are blocked instantaneously.',
    bodyAr:
        'تعتبر تذكرة الدخول رمزاً رقمياً مشفراً غير قابل للتحويل أو التكرار. بمجرد مسح رمز الـ QR عند بوابة الفعالية، يتم تحويل حالة التذكرة في قاعدة البيانات تلقائياً وبشكل ذري (Atomic Transaction) إلى مستخدمة (USED). أي محاولة لمسح لقطة شاشة مكررة ستؤدي لإنذار الرفض الفوري لحماية الفعالية من التزوير.',
  ),
  LegalSection(
    id: 't3',
    number: 3,
    title: 'B2B Logistics Marketplace, RFQs & Escrow Protection',
    titleAr: 'سوق التجهيزات B2B، طلبات عروض الأسعار وحساب الضمان',
    tocTitle: 'B2B RFQ & Escrow',
    tocTitleAr: 'سوق المناقصات وحساب الضمان',
    body:
        'Contract values are held in secure escrow. Milestone release schedules enforce 30% advance, 40% upon verified on-site equipment arrival, and 30% upon event conclusion and positive sign-off.',
    bodyAr:
        'يتم إيداع المبالغ المالية لعقود التجهيزات اللوجستية في حساب الضمان البنكي الآمن (Escrow). لا يتم تحرير الدفعة النهائية إلا بعد اعتماد المنظم الفعلي لاستلام المعدات وفحص جودتها في موقع الفعالية دون مخالفات لشروط الـ SLA.',
  ),
  LegalSection(
    id: 't4',
    number: 4,
    title: 'The Golden Rule of AI (Advisory Only)',
    titleAr: 'القاعدة الذهبية للذكاء الاصطناعي (The Golden Rule of AI)',
    tocTitle: 'AI Suggestions & Golden Rule',
    tocTitleAr: 'حسابات الذكاء الاصطناعي',
    body:
        'All AI outputs (logistics equipment plans, hybrid recommendations, vendor match scores) have zero business authority. They are advisory suggestions requiring human validation and explicit user confirmation.',
    bodyAr:
        'جميع مخرجات محركات الذكاء الاصطناعي (مثل تقديرات كميات الصوت وشاشات العرض واقتراحات الفعاليات وترشيحات الموردين) هي توصيات استشارية بحتة (Advisory Suggestions). المسؤولية والقرار النهائي والتعاقدي يقع بالكامل على عاتق المنظم والمورد البشري بعد المراجعة والاعتماد.',
  ),
  LegalSection(
    id: 't5',
    number: 5,
    title: 'Cancellation, Postponement & Refund Policies',
    titleAr: 'الإلغاء، تأجيل الفعاليات، وسياسة الاسترداد',
    tocTitle: 'Refunds & Cancellation',
    tocTitleAr: 'الإلغاء واسترداد الأموال',
    body:
        '100% refund is guaranteed if an event is cancelled by the organizer. Attendee-initiated cancellations requested up to 7 days prior adhere to ticket tier policies subject to a 5% processing fee.',
    bodyAr:
        'يحق للحاضرين استرداد قيمة التذكرة بنسبة 100% في حال إلغاء الفعالية من المنظم. في حال الإلغاء بطلب من الحاضر قبل 7 أيام من الفعالية، تطبق سياسة الاسترداد المحددة لكل نوع تذكرة مع خصم رسوم المعالجة الإدارية 5%.',
  ),
];

const privacySections = [
  LegalSection(
    id: 'p1',
    number: 1,
    title: 'Personal Data Collection',
    titleAr: 'البيانات الشخصية التي نجمعها',
    tocTitle: 'Data We Collect',
    tocTitleAr: 'البيانات التي نجمعها',
    body:
        'We collect minimal necessary personal data: full name, verified email, telephone, attendance timestamps, and corporate verification docs. We never monetize or sell personal data to third parties.',
    bodyAr:
        'نجمع بياناتك الضرورية لتشغيل الخدمات فقط: الاسم، البريد الإلكتروني، رقم الهاتف، وسجلات حضور الفعاليات، بالإضافة للمستندات الرسمية للشركات المعتمدة. لا نقوم ببيع أو مشاركة بياناتك مع أي طرف ثالث لأغراض إعلانية.',
  ),
  LegalSection(
    id: 'p2',
    number: 2,
    title: 'Encrypted KYC Vault & Document Storage',
    titleAr: 'حماية وثائق الشركات في خزينة KYC المشفرة',
    tocTitle: 'Encrypted KYC Vault',
    tocTitleAr: 'خزينة وثائق KYC المشفرة',
    body:
        'Vendor Commercial Registers and Tax Cards reside inside an isolated, access-controlled vault encrypted with AES-256. Public unauthenticated access is strictly blocked at network gateways.',
    bodyAr:
        'تُحفظ ملفات السجل التجاري والبطاقة الضريبية لشركات التنفيذ في خزائن تخزين سحابية معزولة (Protected KYC Vault) ومحمية بتشفير AES-256، ولا يمكن الوصول إليها عبر روابط إنترنت عامة، ويقتصر فحصها على المشرفين المصرح لهم.',
  ),
  LegalSection(
    id: 'p3',
    number: 3,
    title: 'Egyptian Data Protection Law No. 151/2020 Compliance',
    titleAr: 'الامتثال لقانون حماية البيانات الشخصية المصري (رقم 151 لسنة 2020)',
    tocTitle: 'Egyptian Law 151 Compliance',
    tocTitleAr: 'قانون حماية البيانات رقم 151',
    body:
        'We operate in strict alignment with Egyptian Personal Data Protection Law No. 151/2020, guaranteeing rights of access, rectification, erasure, and consent withdrawal through our Data Protection Officer.',
    bodyAr:
        'تلتزم Smart Event بالمعايير المقررة في القانون المصري لحماية البيانات رقم 151 لسنة 2020، بما يضمن حق المستخدم في الوصول لبياناته، تصحيحها، طلب حذفها، أو سحب الموافقة على معالجتها في أي وقت عبر التواصل مع مسؤول حماية البيانات (DPO).',
  ),
  LegalSection(
    id: 'p4',
    number: 4,
    title: 'Encryption, Passwords & PCI-DSS Compliance',
    titleAr: 'أمان التشفير، كلمات المرور وبوابات الدفع (PCI-DSS)',
    tocTitle: 'PCI-DSS & Encryption',
    tocTitleAr: 'أمان التشفير والمدفوعات',
    body:
        'Passwords are irreversibly salted and hashed. Payment transactions route through PCI-DSS Level 1 certified gateways; no raw credit card details are ever stored on platform servers.',
    bodyAr:
        'تُشفر جميع كلمات المرور بخوارزميات تجزئة غير قابلة للعكس (Argon2id/bcrypt). وتتم معالجة بطاقات الدفع البنكية عبر قنوات مشفرة وفق معايير PCI-DSS المستوى الأول دون حفظ بيانات البطاقات الحساسة على خوادم المنظومة.',
  ),
];
