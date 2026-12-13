// Help center questions, from the team website (frontend/src/features/shared/HelpCenterView.tsx).
// Static content: the team contract has no endpoint for it.

enum FaqCategory { attendee, organizer, vendor, security }

class Faq {
  const Faq(
      {required this.id, required this.category, required this.question, required this.questionAr, required this.answer, required this.answerAr});
  final String id;
  final FaqCategory category;
  final String question;
  final String questionAr;
  final String answer;
  final String answerAr;
}

const faqs = [
  Faq(
    id: 'faq-1',
    category: FaqCategory.attendee,
    question: 'How does the digital QR ticket anti-replay security work?',
    questionAr: 'كيف يعمل نظام أمان تذاكر الـ QR ومنع إعادة الاستخدام (Anti-Replay)؟',
    answer:
        'Every ticket generates an HMAC-SHA256 cryptographically signed dynamic QR token. Once scanned at the event gate, our atomic database transaction immediately transitions ticket state to USED, rejecting any duplicate or screenshot attempts in under 1 second.',
    answerAr:
        'تنتج كل تذكرة رمز QR ديناميكي موقع بتشفير HMAC-SHA256. بمجرد مسحها عند بوابة الدخول، تقوم المعاملة الذرية في قاعدة البيانات بتحويل حالة التذكرة فوراً إلى USED، مما يرفض أي محاولة تكرار أو مسح لقطات شاشة في أقل من ثانية واحدة.',
  ),
  Faq(
    id: 'faq-2',
    category: FaqCategory.attendee,
    question: 'Can I get a refund if an event is cancelled or postponed?',
    questionAr: 'هل يمكنني استرداد قيمة التذكرة في حال إلغاء أو تأجيل الفعالية؟',
    answer:
        'Yes! If an event is officially cancelled by the organizer, automated refunds are issued back to your original payment method or platform wallet within 3–5 business days.',
    answerAr:
        'نعم! في حال تم إلغاء الفعالية رسمياً من قبل المنظم، يتم رد المبالغ تلقائياً إلى وسيلة الدفع الأصلية أو محفظتك في المنصة خلال 3 إلى 5 أيام عمل.',
  ),
  Faq(
    id: 'faq-3',
    category: FaqCategory.organizer,
    question: 'How do I use the AI Logistics Equipment Planner?',
    questionAr: 'كيف أستخدم مخطط التجهيزات اللوجستية الذكي بالذكاء الاصطناعي؟',
    answer:
        'Navigate to AI Equipment Planner in your Organizer dashboard, type your event brief (e.g. "Tech summit for 1,000 attendees in Cairo with 2 stages"), and our AI model will estimate sound systems, LED walls, lighting, and badges. You can edit line items and convert them into an RFQ with one click.',
    answerAr:
        'انتقل إلى شاشة المخطط الذكي للوجستيات في لوحة المنظم، واكتب متطلبات فعاليتك (مثل: "قمة تقنية لـ 1,000 حاضر في القاهرة مع مسرحين")، ليقترح الذكاء الاصطناعي أنظمة الصوت وشاشات الـ LED والإضاءة والبطاقات، ويمكنك تعديلها وتحويلها لمناقصة RFQ بنقرة واحدة.',
  ),
  Faq(
    id: 'faq-4',
    category: FaqCategory.organizer,
    question: 'How fast is gate attendance synchronized across gate staff?',
    questionAr: 'ما مدى سرعة مزامنة بيانات حضور البوابات بين فريق التنظيم؟',
    answer:
        'We utilize persistent Socket.IO gate rooms. When any gate scanner validates a ticket, attendance counts and scan logs sync to the dashboard and other scanners in real-time (< 200ms latency).',
    answerAr:
        'نستخدم غرف Socket.IO مباشرة للبوابات. عندما يتحقق أي ماسح ضوئي من تذكرة، تتزامن عدادات الحضور وسجلات المسح على لوحة التحكم وجميع الأجهزة في الوقت الفعلي بأقل من 200 مللي ثانية.',
  ),
  Faq(
    id: 'faq-5',
    category: FaqCategory.vendor,
    question: 'What documents are required for Vendor KYC verification?',
    questionAr: 'ما هي المستندات المطلوبة لتوثيق وتفعيل حساب شركة التنفيذ (KYC)؟',
    answer:
        'To bid on RFQs and receive escrow payments, vendors must upload a valid Egyptian Commercial Register (سجل تجاري ساري) and Tax Card (بطاقة ضريبية). Documents are stored in encrypted vaults and reviewed by Admin within 24 hours.',
    answerAr:
        'للمشاركة في المناقصات واستلام المستحقات، يلزم رفع مستخرج حديث من السجل التجاري والبطاقة الضريبية. تُحفظ الملفات في خزائن مشفرة وتتم مراجعتها من قبل الإدارة خلال 24 ساعة.',
  ),
  Faq(
    id: 'faq-6',
    category: FaqCategory.vendor,
    question: 'When are contract escrow milestone payments released?',
    questionAr: 'متى يتم تحرير ودفع مستحقات مراحل عقود التجهيزات (Milestones)؟',
    answer:
        'Funds are held in secure escrow: 30% advance on contract award, 40% upon equipment arrival & setup sign-off, and the final 30% after successful event completion and organizer review.',
    answerAr:
        'تُحفظ الأموال في حساب ضمان آمن (Escrow): 30% دفعة مقدمة عند توقيع العقد، 40% عند وصول المعدات واعتماد الفحص الميداني، و30% النهائية بعد انتهاء الفعالية وتقييم المنظم.',
  ),
  Faq(
    id: 'faq-7',
    category: FaqCategory.security,
    question: 'How does Smart Event protect user privacy and payment data?',
    questionAr: 'كيف تضمن المنظومة خصوصية بيانات المستخدمين ومعلومات الدفع؟',
    answer:
        'We comply with Egyptian Data Protection Law No. 151/2020. Passwords are hash-encrypted with Argon2/bcrypt, all API traffic requires TLS 1.3, and payment gateways operate under PCI-DSS compliance without saving raw card numbers.',
    answerAr:
        'نلتزم بقانون حماية البيانات الشخصية المصري رقم 151 لسنة 2020. كلمات المرور مشفرة بخوارزميات Argon2/bcrypt، وجميع الاتصالات محمية بـ TLS 1.3، وبوابات الدفع حاصلة على شهادات PCI-DSS دون تخزين أرقام البطاقات.',
  ),
];
