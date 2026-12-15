const AR_EXACT_MAP: Array<[RegExp, string]> = [
  [/missing required permission:\s*checkins\.verify/i, 'ليس لديك صلاحية مسح التذاكر — سجّل الدخول بحساب منظّم أو أدمن'],
  [/missing required permission:\s*rfq\.create/i, 'ليس لديك صلاحية إنشاء طلبات عروض أسعار (حساب منظّم فقط)'],
  [/missing required permission:\s*admin\./i, 'هذا الإجراء متاح لحساب الإدارة (Super Admin) فقط'],
  [/missing required permission/i, 'ليس لديك الصلاحية المطلوبة لتنفيذ هذا الإجراء'],
  [/invalid or forged qr token signature/i, 'رمز التذكرة (QR) غير صالح أو مزوّر'],
  [/qr token does not match any issued ticket/i, 'رمز التذكرة غير مطابق لأي تذكرة صادرة'],
  [/ticket was already used/i, 'تم استخدام هذه التذكرة مسبقاً (محاولة دخول مكررة)'],
  [/this ticket has been cancelled/i, 'تم إلغاء هذه التذكرة ولا يمكن استخدامها'],
  [/check-in has not opened yet/i, 'لم يفتح باب تسجيل الدخول لهذه الفعالية بعد'],
  [/the event for this ticket has ended/i, 'انتهت الفعالية الخاصة بهذه التذكرة'],
  [/you are not authorized to check in tickets for this event/i, 'غير مصرح لك بمسح تذاكر هذه الفعالية'],
  [/gate is paused/i, 'البوابة متوقفة مؤقتاً عن استقبال الحضور'],
  [/authentication token required|invalid or expired token|unauthorized/i, 'يرجى تسجيل الدخول أولاً للمتابعة'],
  [/event not found/i, 'الفعالية غير موجودة'],
  [/startAt must be in the future/i, 'يجب أن يكون تاريخ بداية الفعالية في المستقبل'],
  [/endAt must be after startAt/i, 'يجب أن يكون وقت نهاية الفعالية بعد وقت البداية'],
  [
    /schedule session must fall within event startAt and endAt/i,
    'يجب أن يكون وقت الجلسة ضمن نطاق بداية ونهاية الفعالية',
  ],
  [/invalid event date\/time/i, 'تاريخ أو وقت الفعالية غير صالح'],
  [/cannot be edited in .* status|cannot be modified in .* status/i, 'لا يمكن تعديل هذا القسم بعد نشر الفعالية'],
  [/network error|failed to fetch|err_connection_refused/i, 'تعذر الاتصال بالخادم — تأكد من تشغيل الباك اند'],
];

const EN_EXACT_MAP: Array<[RegExp, string]> = [
  [/missing required permission:\s*checkins\.verify/i, 'Permission required: sign in as Organizer or Admin to scan tickets'],
  [/missing required permission/i, 'You do not have the required permission for this action'],
  [/network error|failed to fetch|err_connection_refused/i, 'Cannot reach server — ensure backend is running'],
];

export function localizeToastMessage(message: string, language: 'ar' | 'en'): string {
  const trimmed = message.trim();
  if (!trimmed) return trimmed;

  if (language === 'ar') {
    for (const [pattern, translation] of AR_EXACT_MAP) {
      if (pattern.test(trimmed)) return translation;
    }
    return trimmed;
  }

  for (const [pattern, translation] of EN_EXACT_MAP) {
    if (pattern.test(trimmed)) return translation;
  }
  return trimmed;
}
