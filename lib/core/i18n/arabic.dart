// ignore_for_file: lines_longer_than_80_chars

/// Screen text in Arabic, by its English text. `{}` is a value; `{0}`, `{1}`
/// name them when Arabic needs another order. Keys are the exact English text
/// (upper-case headers find their entry too); a trailing ` *` is added by
/// `tr`. test/arabic_test.dart fails when a new sentence has no entry.
const Map<String, String> kArabic = {
  // Messages
  'Not saved: this permit was changed by someone else. The latest version is now shown — check it and try again.':
      'لم يُحفظ: شخص آخر عدّل هذا التصريح. المعروض الآن آخر نسخة، راجعها وحاول مرة أخرى.',
  'Session expired. Sign in again.':
      'انتهت الجلسة. سجّل الدخول للحساب مرة أخرى.',
  'Not saved: no connection to the PTW server. Try again when online.':
      'لم يُحفظ: لا يوجد اتصال بالسيرفر. حاول مرة أخرى عند عودة الإنترنت.',
  'Not saved: {}': 'لم يُحفظ: {}',
  'Not saved: this device\'s storage is full (mostly photos). Export a JSON backup from the menu now. Your earlier data is safe.':
      'لم يُحفظ: مساحة التخزين على الجهاز ممتلئة (أغلبها صور). احفظ نسخة احتياطية JSON من القائمة الآن. بياناتك السابقة سليمة.',
  'Not allowed: {} cannot {}.':
      'غير مسموح: {} لا يمكنه تنفيذ الخطوة ({}).',
  'Something went wrong while showing this part of the screen. The error was logged.':
      'حدث خطأ أثناء عرض هذا الجزء من الشاشة، وتم تسجيل الخطأ.',

  // Choices
  'Subcontractor': 'مقاول باطن',
  'Other': 'أخرى',
  'Requester': 'مقدم الطلب',
  'PIC · Requester': 'PIC · مقدم الطلب',
  'EHS · Validator': 'EHS · مراجعة السلامة',
  'Validator': 'مراجعة السلامة',
  'Host (area owner)': 'Host (صاحب المكان)',
  'Permit Manager · ALSTOM': 'مدير التصاريح · ALSTOM',
  'Permit Manager · Partner': 'مدير التصاريح · الشريك',
  'Permit Manager': 'مدير التصاريح',
  'Partner': 'الشريك',
  'Track Access Permit': 'تصريح دخول السكة',
  'Works on or next to the track': 'أعمال على السكة أو بجوارها',
  'TAP Track Access Permit': 'TAP تصريح دخول السكة',
  'General Work Permit': 'تصريح أعمال عامة',
  'Works in buildings and technical rooms':
      'أعمال داخل المباني والغرف الفنية',
  'GWP General Work Permit': 'GWP تصريح أعمال عامة',
  'Shared Works Area Permit': 'تصريح العمل في منطقة مشتركة',
  'Working in another party\'s area': 'العمل في منطقة تخص جهة أخرى',
  'SWAP Shared Works Area Permit':
      'SWAP تصريح العمل في منطقة مشتركة',
  'ENR Notice': 'إفادة ENR',
  'Notice to Egyptian National Railways':
      'إفادة إلى هيئة السكة الحديد',
  'ENR Notice (Ifada)': 'إفادة ENR',
  'Notice to ENR (Ifada)': 'إفادة إلى ENR',
  'Waiting PIC check': 'في انتظار مراجعة PIC',
  'Waiting EHS validation': 'في انتظار مراجعة EHS',
  'Waiting Host approval': 'في انتظار موافقة Host',
  'Waiting Permit Manager': 'في انتظار مدير التصاريح',
  'Open': 'مفتوح',
  'Suspended · renewal overdue': 'موقوف · التجديد متأخر',
  'renewal overdue': 'التجديد متأخر',
  'Validity ended': 'انتهت الصلاحية',
  'Suspended': 'موقوف',
  'Closure requested': 'تم طلب الإغلاق',
  'Closed': 'مغلق',
  'Cancelled': 'ملغي',
  'Returned to PIC': 'أُعيد إلى PIC',
  'Sent to ENR resident engineer': 'أُرسل للمهندس المقيم ENR',
  'Endorsed · waiting track engineering':
      'موصى به · في انتظار هندسة السكة',
  'Endorsed': 'موصى به',
  'waiting track engineering': 'في انتظار هندسة السكة',
  'Approved by ENR': 'وافقت عليه ENR',
  'Returned by ENR': 'أعادته ENR',
  'Rejected by ENR': 'رفضته ENR',
  'Excavation / trench': 'حفر / خندق',
  'Cable / FOC laying': 'فرد كابلات / FOC',
  'Under-track crossing': 'عبور أسفل السكة',
  'Foundations': 'أساسات',
  'Trackside installation': 'تركيبات بجوار السكة',
  'Tests': 'اختبارات',
  'Survey': 'أعمال مساحة',
  'Hot works': 'أعمال ساخنة',
  'Hot work': 'أعمال ساخنة',
  'Cold work': 'أعمال باردة',
  'Working at height': 'عمل على ارتفاع',
  'Work at height': 'عمل على ارتفاع',
  'Heavy equipment': 'معدات ثقيلة',
  'Excavation': 'حفر',
  'Lifting': 'رفع أحمال',
  'Electrical': 'كهرباء',
  'Hand & power tools': 'عدد يدوية وكهربائية',
  'Confined space': 'مكان مغلق',
  'Civil': 'مدني',
  'Track': 'السكة',
  'Signalling': 'إشارات',
  'Telecom': 'اتصالات',
  'Power': 'قوى كهربائية',
  '0 – 2 m (Slackness 8 km/h; line closure subject to ENR)':
      '0 – 2 م (تهدئة 8 كم/س؛ غلق الخط بموافقة ENR)',
  '2 – 3 m (Slackness 30 km/h)': '2 – 3 م (تهدئة 30 كم/س)',
  '> 3 m (None)': 'أكثر من 3 م (لا يوجد)',
  'None': 'لا يوجد',
  'Cut line': 'غلق الخط (Cut line)',
  'Slackness 8 km/h': 'تهدئة 8 كم/س',
  'Slackness 30 km/h': 'تهدئة 30 كم/س',
  'Control Zone': 'منطقة تحكم (Control)',
  'Automatic Zone': 'منطقة أوتوماتيك',
  'LX Zone': 'منطقة مزلقان (LX)',
  'Safety control measures not implemented or compromised':
      'إجراءات السلامة غير مطبقة أو بها خلل',
  'Scope or work area changed without updating the permit':
      'تغيّر نطاق العمل أو مكانه دون تحديث التصريح',
  'Emergency': 'طوارئ',
  'Each weekly renewal confirms that the works, location, team and site conditions are unchanged and that no change results in new requirements. Any change identified by the PIC and EHS requires a new permit. High-risk works need a new EHS permit each shift. If the weekly renewal is not done on time, the permit is suspended and no work is done until it is renewed.':
      'كل تجديد أسبوعي يؤكد أن الأعمال والمكان والفريق وظروف الموقع لم تتغير، ولا توجد متطلبات جديدة. أي تغيير يلاحظه PIC أو EHS يحتاج تصريحًا جديدًا. الأعمال عالية الخطورة تحتاج تصريح EHS جديدًا كل وردية. إذا لم يتم التجديد في موعده يتوقف التصريح، ولا يتم أي عمل حتى يُجدد.',
  'Contract Agreement – Appendix 4, [4](d): max. 2 locations at 8 km/h and 2 locations at 30 km/h at the same time along the whole line (including de-interlocking); moveable 30 km/h slackness limited to 500 m for each side of track (one UP, one DOWN); line closure subject to ENR permission.':
      'العقد – ملحق 4، البند [4](d): بحد أقصى موقعان بتهدئة 8 كم/س وموقعان بتهدئة 30 كم/س في نفس الوقت على الخط كله (شاملًا de-interlocking)؛ التهدئة المتحركة 30 كم/س بحد أقصى 500 م لكل اتجاه (واحدة UP وواحدة DOWN)؛ غلق الخط بموافقة ENR.',
  'Send a photo of the ENR block permit to the Permit Manager at book-in. Book-out must be done before the block end time.':
      'أرسل صورة تصريح البلوك من ENR إلى مدير التصاريح عند تسجيل الدخول. يجب تسجيل الخروج قبل نهاية وقت البلوك.',
  'UP': 'UP',
  'DOWN': 'DOWN',
  'Both': 'الاتجاهان',
  'Cut line ({}) + Slackness 8 km/h ({})':
      'غلق الخط ({}) + تهدئة 8 كم/س ({})',
  'Cut line (UP & DOWN)': 'غلق الخط (UP و DOWN)',
  'Cut line + Slackness 8 km/h (adj. track)':
      'غلق الخط + تهدئة 8 كم/س (السكة المجاورة)',
  'Slackness 8 km/h (only)': 'تهدئة 8 كم/س (فقط)',
  'Other: {}': 'أخرى: {}',
  'Line handed back ({}) & 8 km/h slackness lifted ({})':
      'تم تسليم الخط ({}) ورفع تهدئة 8 كم/س ({})',
  'Line handed back ({})': 'تم تسليم الخط ({})',
  'Line handed back': 'تم تسليم الخط',
  'Slackness lifted': 'تم رفع التهدئة',
  'Select Date from and Date to': 'اختر تاريخ البداية والنهاية',
  'Date to is before Date from': 'تاريخ النهاية قبل تاريخ البداية',
  'Maximum permit duration is 1 month (30 days). Split the work into a new permit.':
      'أقصى مدة للتصريح شهر (30 يومًا). قسّم العمل على تصريح جديد.',
  'Workers list': 'كشف العمال',
  'Workers list ({} of {})': 'كشف العمال ({} من {})',
  'EHS permit – {}': 'تصريح EHS – {}',
  'EHS permit – {} ({} of {})': 'تصريح EHS – {} ({} من {})',
  'Select Time from and Time to': 'اختر وقت البداية والنهاية',
  'Maximum daily working time is {} hours (now {}).':
      'أقصى مدة عمل في اليوم {} ساعة (الآن {}).',
  '{} h {} min': '{} س {} د',
  '{} h': '{} س',
  '{} min': '{} د',
  'Previous daily window ({}) has no line handback recorded. Close it before opening a new shift.':
      'الفترة اليومية السابقة ({}) لم يُسجَّل لها تسليم الخط. أغلقها قبل فتح وردية جديدة.',
  'No confirmed Daily ENR Window for today. Permit Manager must confirm the daily window first.':
      'لا توجد فترة ENR مؤكدة لليوم. يجب أن يؤكدها مدير التصاريح أولًا.',
  'Daily ENR Window ({}–{}) has not started yet (book-in opens 30 min before start).':
      'فترة ENR اليومية ({}–{}) لم تبدأ بعد (تسجيل الدخول يُفتح قبل البداية بـ 30 دقيقة).',
  'Workers are still booked in. Book out before closing the permit.':
      'العمال ما زالوا مسجلين بالداخل. سجّل خروجهم قبل إغلاق التصريح.',
  'The Permit Manager must record the book-out before closing the permit.':
      'يجب أن يسجّل مدير التصاريح الخروج قبل إغلاق التصريح.',
  'Record line handback / lift slackness for active daily window ({}) before closing the permit.':
      'سجّل تسليم الخط / رفع التهدئة للفترة اليومية الجارية ({}) قبل إغلاق التصريح.',
  'KP not understood: "{}". Write it like 12+300 or 12.3.':
      'الكيلومتر غير مفهوم: "{}". اكتبه مثل 12+300 أو 12.3.',
  'Appendix 4 warning: Moveable 30 km/h slackness is limited to 500 m per track side (current length: {} m).':
      'تنبيه ملحق 4: التهدئة المتحركة 30 كم/س بحد أقصى 500 م لكل اتجاه (الطول الحالي: {} م).',
  'Appendix 4 warning: {} already has 30 km/h slackness on {} on the same dates (limit is one UP and one DOWN, max 500 m each).':
      'تنبيه ملحق 4: {} عليه بالفعل تهدئة 30 كم/س على {} في نفس التواريخ (الحد واحدة UP وواحدة DOWN، بحد أقصى 500 م لكل منهما).',
  'Only the PIC who requested this permit ({}) can book in.':
      'تسجيل الدخول متاح فقط لـ PIC الذي طلب هذا التصريح ({}).',
  'Only the PIC who requested this permit ({}) can book out.':
      'تسجيل الخروج متاح فقط لـ PIC الذي طلب هذا التصريح ({}).',

  // Tasks and route
  'Record ENR response': 'سجّل رد ENR',
  'Check the request': 'راجع الطلب',
  'Validate': 'راجع واعتمد',
  'Approve use of the area': 'وافق على استخدام المكان',
  'Prepare ENR Notice': 'جهّز إفادة ENR',
  'ENR returned · revise': 'أعادتها ENR · عدّلها',
  'Issue permit': 'إصدار التصريح',
  'Revise and resubmit': 'عدّل وأعد الإرسال',
  'Book out now': 'سجّل الخروج الآن',
  'Record book-out': 'سجّل الخروج',
  'Record book-out · Part 5 log': 'سجّل الخروج · سجل الجزء 5',
  'Decide restart': 'قرار استئناف العمل',
  'Confirm closure': 'أكّد الإغلاق',
  'OVERDUE: Hand back line ({})': 'متأخر: سلّم الخط ({})',
  'OVERDUE: Daily window unclosed ({})':
      'متأخر: فترة يومية لم تُغلق ({})',
  'Give go-ahead': 'أعطِ إذن الدخول',
  'Book out before {}': 'سجّل الخروج قبل {}',
  'Book out BEFORE {}.': 'سجّل الخروج قبل {}.',
  'end of work': 'نهاية العمل',
  'the end of work': 'نهاية العمل',
  'Confirm daily ENR ({} {}–{})': 'أكّد فترة ENR اليومية ({} {}–{})',
  'Book in · window {}–{}': 'سجّل الدخول · الفترة {}–{}',
  'Request daily ENR ({} {}–{})': 'اطلب فترة ENR اليومية ({} {}–{})',
  'Sign weekly renewal': 'وقّع التجديد الأسبوعي',
  'Prepared · PM': 'التجهيز · PM',
  'Resident engineer': 'المهندس المقيم',
  'Track engineering': 'هندسة السكة',
  'Request · PIC': 'الطلب · PIC',
  'Request': 'الطلب',
  'Check · PIC': 'المراجعة · PIC',
  'Validate · EHS': 'المراجعة · EHS',
  'Host approval': 'موافقة Host',
  'Issued · PM': 'الإصدار · PM',
  'Next': 'التالي',

  // History and refusals
  'Saved permits could not be read. Nothing was deleted: the original data was preserved on this device ({}). Import a JSON backup or contact support before creating new permits.':
      'تعذرت قراءة التصاريح المحفوظة. لم يُحذف شيء: البيانات الأصلية محفوظة على هذا الجهاز ({}). استورد نسخة احتياطية JSON أو تواصل مع الدعم قبل إنشاء تصاريح جديدة.',
  'Your account has no project roles yet. Ask the PTW admin to add them, then sign in again.':
      'لا توجد لحسابك أدوار في أي مشروع بعد. اطلب من مسؤول النظام إضافتها ثم سجّل الدخول للحساب مرة أخرى.',
  'Your account is not active yet. Ask the PTW admin to add your profile and roles.':
      'حسابك غير مفعّل بعد. اطلب من مسؤول النظام إضافة بياناتك وأدوارك.',
  'Could not reach the PTW server. Check the connection and try again.':
      'تعذر الوصول للسيرفر. راجع الاتصال وحاول مرة أخرى.',
  'Could not reach the PTW server. Check the connection.':
      'تعذر الوصول للسيرفر. راجع الاتصال.',
  'No connection to the PTW server.': 'لا يوجد اتصال بالسيرفر.',
  'No connection to the PTW server. Check the connection and try again.':
      'لا يوجد اتصال بالسيرفر. راجع الاتصال وحاول مرة أخرى.',
  'ENR link rejected for "{}": {}': 'رُفض رابط ENR لـ "{}": {}',
  'New permit': 'تصريح جديد',
  'Permit to Resume': 'تصريح استئناف',
  'Request submitted': 'تم تقديم الطلب',
  'Revised and resubmitted': 'تم التعديل وإعادة الإرسال',
  'Checked by PIC': 'راجعه PIC',
  'Validated by EHS · Notes: {}': 'اعتمده EHS · ملاحظات: {}',
  'Validated by EHS': 'اعتمده EHS',
  'Approved by Host': 'وافق عليه Host',
  'Returned: {}': 'أُعيد: {}',
  'ENR Notice sent to the resident engineer':
      'أُرسلت إفادة ENR للمهندس المقيم',
  'ENR Notice {} prepared': 'تم تجهيز إفادة ENR رقم {}',
  'Replaced by ENR Notice {}': 'حلّت محلها إفادة ENR رقم {}',
  'Returned': 'أُعيد',
  'Recommended': 'تمت التوصية',
  'ENR Notice returned by resident engineer{}':
      'أعاد المهندس المقيم إفادة ENR{}',
  ' (QR Portal)': ' (عبر رابط QR)',
  'ENR Notice endorsed by resident engineer{}':
      'أوصى المهندس المقيم بإفادة ENR{}',
  'ENR Link #{} re-issued': 'أُعيد إصدار رابط ENR رقم {}',
  'Approved': 'موافق عليه',
  'Approved with conditions': 'موافق عليه بشروط',
  'Rejected': 'مرفوض',
  'ENR Notice {} by track engineering':
      'إفادة ENR: {} من هندسة السكة',
  'ENR Notice {} by track engineering (QR Portal #{})':
      'إفادة ENR: {} من هندسة السكة (عبر رابط QR #{})',
  'The ENR Notice has no working day inside the permit dates.':
      'إفادة ENR ليس بها أي يوم عمل داخل تواريخ التصريح.',
  'Opened · {} issued ({} daily ENR windows scheduled)':
      'تم الفتح · صدر {} ({} فترة ENR يومية مجدولة)',
  'Opened · {} issued': 'تم الفتح · صدر {}',
  'Daily ENR window {} ({}–{}) requested':
      'تم طلب فترة ENR اليومية {} ({}–{})',
  'Daily ENR window {} confirmed ({}–{})':
      'تم تأكيد فترة ENR اليومية {} ({}–{})',
  'Cancelled by ENR': 'ألغتها ENR',
  'Cancelled by ENR · {}': 'ألغتها ENR · {}',
  'Not used (Contractor)': 'لم تُستخدم (المقاول)',
  'Not used (Contractor) · {}': 'لم تُستخدم (المقاول) · {}',
  'Daily ENR window {} marked {}: {}': 'فترة ENR اليومية {}: {}: {}',
  'The permit is not open ({}).': 'التصريح غير مفتوح ({}).',
  'The daily window of {} is already "{}".':
      'الفترة اليومية {} حالتها بالفعل "{}".',
  'Book-in needs an open permit (now: {}).':
      'تسجيل الدخول يحتاج تصريحًا مفتوحًا (الآن: {}).',
  'The previous book-in is not finished yet.':
      'تسجيل الدخول السابق لم ينتهِ بعد.',
  'Book-in requested': 'تم طلب الدخول',
  'Go-ahead needs an open permit (now: {}).':
      'إذن الدخول يحتاج تصريحًا مفتوحًا (الآن: {}).',
  'There is no book-in waiting for a go-ahead.':
      'لا يوجد طلب دخول في انتظار الإذن.',
  'The daily ENR window of this book-in is not confirmed.':
      'فترة ENR اليومية لهذا الدخول غير مؤكدة.',
  'Go-ahead given': 'تم إعطاء إذن الدخول',
  'There is no book-in to book out.':
      'لا يوجد دخول مسجَّل لتسجيل خروجه.',
  'Booked out ({} at {}){}': 'تم تسجيل الخروج ({} الساعة {}){}',
  ' after the block end time': ' بعد نهاية وقت البلوك',
  'The PIC has not booked out yet.': 'PIC لم يسجّل الخروج بعد.',
  'Book-out & line handback recorded': 'تم تسجيل الخروج وتسليم الخط',
  '4 renewals done – a new permit is needed.':
      'تمت 4 تجديدات – مطلوب تصريح جديد.',
  '4 renewals done – a new permit is needed':
      'تمت 4 تجديدات – مطلوب تصريح جديد',
  'Weekly renewal signed': 'تم توقيع التجديد الأسبوعي',
  'The permit is not open.': 'التصريح غير مفتوح.',
  'Closure was not requested yet.': 'لم يُطلب الإغلاق بعد.',
  'Permit closed': 'تم إغلاق التصريح',
  'Only an open permit can be suspended.':
      'يمكن إيقاف التصريح المفتوح فقط.',
  'Suspended: {}': 'تم الإيقاف: {}',
  'The permit is not suspended.': 'التصريح ليس موقوفًا.',
  'Restarted after suspension': 'استؤنف العمل بعد الإيقاف',
  'Restarted': 'استؤنف العمل',
  'Only an open or suspended permit can be cancelled.':
      'يمكن إلغاء التصريح المفتوح أو الموقوف فقط.',
  'After suspension: {}': 'بعد الإيقاف: {}',
  'NOT COMPLETED / CANCELLED': 'لم يكتمل / أُلغي',
  'Cancelled: {}': 'تم الإلغاء: {}',
  'Wrong email or password.': 'البريد أو كلمة المرور غير صحيحة.',
  'Email not confirmed yet. Check your inbox.':
      'البريد لم يتم تأكيده بعد. راجع صندوق الوارد.',
  'Too many attempts. Wait a few minutes.':
      'محاولات كثيرة. انتظر بضع دقائق.',
  'Server error': 'خطأ في السيرفر',
  'Unsupported permit schema {}': 'إصدار بيانات غير مدعوم {}',
  'Missing permits list': 'قائمة التصاريح غير موجودة',
  'Unexpected permit storage format': 'شكل البيانات غير متوقع',
  'The backup is not valid JSON':
      'النسخة الاحتياطية ليست JSON صالحًا',
  'This is not a PTW Online backup file':
      'هذا ليس ملف نسخة احتياطية من PTW Online',
  'Sample data cannot replace server permits.':
      'لا يمكن استبدال تصاريح السيرفر ببيانات تجريبية.',
  'Import is not available with a server; restore is done by an admin.':
      'الاستيراد غير متاح مع السيرفر؛ الاسترجاع يتم عن طريق المسؤول.',

  // Server refusals
  'workers list: up to {} photos': 'كشف العمال: بحد أقصى {} صور',
  'EHS permits: up to {} photos each':
      'تصاريح EHS: بحد أقصى {} صور لكل نوع',
  'Date from and Date to are required':
      'تاريخ البداية والنهاية مطلوبان',
  'maximum permit duration is {} days': 'أقصى مدة للتصريح {} يومًا',
  'KP not understood, write it like 12+300':
      'الكيلومتر غير مفهوم، اكتبه مثل 12+300',
  'Time from and Time to are required':
      'وقت البداية والنهاية مطلوبان',
  'maximum daily working time is 12 hours':
      'أقصى مدة عمل في اليوم 12 ساعة',
  'book-in needs an open TAP': 'تسجيل الدخول يحتاج TAP مفتوحًا',
  'only the PIC can ask to book in': 'PIC فقط يمكنه طلب الدخول',
  'only the PIC who requested the permit ({}) can book in':
      'تسجيل الدخول متاح فقط لـ PIC الذي طلب التصريح ({})',
  'only the PIC who requested the permit ({}) can book out':
      'تسجيل الخروج متاح فقط لـ PIC الذي طلب التصريح ({})',
  'book-in needs a confirmed daily ENR window':
      'تسجيل الدخول يحتاج فترة ENR يومية مؤكدة',
  'go-ahead needs a confirmed daily ENR window':
      'إذن الدخول يحتاج فترة ENR يومية مؤكدة',
  'renewals are signed in order: PIC, EHS, PM':
      'ترتيب توقيع التجديد: PIC ثم EHS ثم PM',
  'the previous renewal is not finished yet':
      'التجديد السابق لم يكتمل بعد',
  'book out before closing the permit':
      'سجّل الخروج قبل إغلاق التصريح',
  'record the line handback before closing the permit':
      'سجّل تسليم الخط قبل إغلاق التصريح',
  'too many requests, try later': 'طلبات كثيرة، حاول لاحقًا',
  'sign in required': 'يجب الدخول للحساب',
  'account not active': 'الحساب غير مفعّل',
  'no {} role on {}': 'لا يوجد دور {} على {}',
  'a photo or signature is missing on the server; reload and try again':
      'صورة أو توقيع غير موجود على السيرفر؛ أعد التحميل وحاول مرة أخرى',
  'only the permit manager shares ENR links':
      'مدير التصاريح فقط يرسل روابط ENR',

  // Steps, in "Not allowed" messages
  'submit': 'تقديم الطلب',
  'resubmit': 'إعادة الإرسال',
  'reject': 'الإعادة',
  'issue': 'الإصدار',
  'suspend': 'الإيقاف',
  'resume': 'الاستئناف',
  'share ENR link': 'إرسال رابط ENR',
  'create ENR notice': 'تجهيز إفادة ENR',
  'endorse ENR (Link #1)': 'توقيع ENR (الرابط 1)',
  'record ENR endorsement': 'تسجيل توصية ENR',
  'reissue ENR link': 'إعادة إصدار رابط ENR',
  'approve ENR (Link #2)': 'موافقة ENR (الرابط 2)',
  'request daily ENR': 'طلب فترة ENR اليومية',
  'confirm daily ENR': 'تأكيد فترة ENR اليومية',
  'cancel daily ENR': 'إلغاء فترة ENR اليومية',
  'confirm close': 'تأكيد الإغلاق',

  // Shared widgets
  'Linked {}': 'مرتبط بـ {}',
  'KP {} – {} · {}': 'KP {} – {} · {}',
  'OVERDUE ON TRACK · Handback deadline ({} on {}) passed {} ago! Clear track & book out immediately.':
      'متأخر على السكة · موعد التسليم ({} يوم {}) فات منذ {}! أخلِ السكة وسجّل الخروج فورًا.',
  'Active on track · {} left until handback deadline ({}). Prepare crew to clear the track.':
      'العمل جارٍ على السكة · باقي {} على موعد التسليم ({}). جهّز الفريق لإخلاء السكة.',
  'Active on track · {} remaining before handback deadline ({}).':
      'العمل جارٍ على السكة · باقي {} قبل موعد التسليم ({}).',
  'The PDF could not be generated. The error was logged; please try again or contact support.':
      'تعذر إنشاء ملف PDF. تم تسجيل الخطأ؛ حاول مرة أخرى أو تواصل مع الدعم.',
  'This photo could not be read.': 'تعذرت قراءة هذه الصورة.',
  'Close': 'إغلاق',
  'Draw your signature in the box': 'ارسم توقيعك داخل المربع',
  'Enter a 4-digit PIN': 'اكتب رقمًا سريًا من 4 أرقام',
  'Too many wrong PINs. Try again in {}.':
      'رقم سري خاطئ أكثر من مرة. حاول بعد {}.',
  'Wrong PIN. Locked for {}.': 'رقم سري خاطئ. مقفول لمدة {}.',
  'Wrong PIN · {} attempt{} left':
      'رقم سري خاطئ · المحاولات الباقية: {}{}',
  'The two PINs are different': 'الرقمان السريان غير متطابقين',
  'Sign by hand – required for this step':
      'وقّع بخط اليد – مطلوب لهذه الخطوة',
  'Draw a new signature': 'ارسم توقيعًا جديدًا',
  'Register your signature': 'سجّل توقيعك',
  'Confirm your signature': 'أكّد توقيعك',
  'Issue, close and cancel need a fresh hand signature.':
      'الإصدار والإغلاق والإلغاء تحتاج توقيعًا جديدًا بخط اليد.',
  '{} · {} — sign inside the box with your finger or a stylus.':
      '{} · {} — وقّع داخل المربع بإصبعك أو بالقلم.',
  'Saved signature': 'التوقيع المحفوظ',
  'Your PIN': 'الرقم السري',
  'Choose 4-digit PIN': 'اختر رقمًا سريًا من 4 أرقام',
  'Repeat PIN': 'كرر الرقم السري',
  'Cancel': 'إلغاء',
  'Clear': 'مسح',
  'Sign': 'توقيع',
  'Enter your name first': 'اكتب اسمك أولًا',
  'Not signed – nothing was saved': 'لم يتم التوقيع – لم يُحفظ شيء',
  'Enter your name': 'اكتب اسمك',
  'Name for {}': 'الاسم لـ {}',
  'e.g. A. Samir': 'مثال: A. Samir',
  'Continue': 'متابعة',

  // Home
  'Could not save the file · backup JSON copied to clipboard instead':
      'تعذر حفظ الملف · تم نسخ النسخة الاحتياطية إلى الحافظة',
  'Import backup': 'استيراد نسخة احتياطية',
  'Paste the content of a PTW Online backup (.json). All permits on this device will be replaced; the current data is kept as a device backup first.':
      'الصق محتوى ملف نسخة احتياطية من PTW Online (.json). سيتم استبدال كل التصاريح على هذا الجهاز؛ وتُحفظ البيانات الحالية كنسخة على الجهاز أولًا.',
  'Backup JSON': 'نسخة JSON',
  'Replace with backup': 'استبدال بالنسخة الاحتياطية',
  'Backup imported · {} permits': 'تم استيراد النسخة · {} تصريح',
  'Import failed: {}. Nothing was changed.':
      'فشل الاستيراد: {}. لم يتغير شيء.',
  'Import failed. Nothing was changed.':
      'فشل الاستيراد. لم يتغير شيء.',
  'Failed: {}': 'فشل: {}',
  'Change password': 'تغيير كلمة المرور',
  'New password (12+ characters)':
      'كلمة المرور الجديدة (12 حرفًا على الأقل)',
  'Repeat new password': 'كرر كلمة المرور الجديدة',
  'Save': 'حفظ',
  'Use at least 12 characters and type it twice the same.':
      'استخدم 12 حرفًا على الأقل واكتبها مرتين بنفس الشكل.',
  'Password changed': 'تم تغيير كلمة المرور',
  '{} error log entries copied': 'تم نسخ {} من سجل الأخطاء',
  'Replace all permits with sample data?':
      'استبدال كل التصاريح ببيانات تجريبية؟',
  'Every permit on this device will be replaced by the sample demo permits. The current data is kept once as a device backup, but you should export a JSON backup first.':
      'سيتم استبدال كل التصاريح على هذا الجهاز بالتصاريح التجريبية. البيانات الحالية تُحفظ مرة واحدة كنسخة على الجهاز، لكن الأفضل تصدير نسخة JSON أولًا.',
  'Export backup first': 'صدّر نسخة احتياطية أولًا',
  'Reset to sample data': 'الرجوع للبيانات التجريبية',
  'Sample permits restored · previous data kept as device backup':
      'تم استرجاع التصاريح التجريبية · البيانات السابقة محفوظة على الجهاز',
  'This device\'s storage is almost full (photos take most of it). Export a JSON backup from the menu now. Soon new changes cannot be saved here.':
      'مساحة التخزين على الجهاز قاربت على الامتلاء (أغلبها صور). صدّر نسخة JSON من القائمة الآن. قريبًا لن يمكن حفظ تغييرات جديدة هنا.',
  '{} book-in/out change(s) saved on this device only, waiting for a connection. Not yet on the server.':
      '{} من عمليات الدخول/الخروج محفوظة على هذا الجهاز فقط في انتظار الاتصال. لم تصل للسيرفر بعد.',
  'Refused by the server: {} — {}. Redo it on the current permit.':
      'رفضه السيرفر: {} — {}. أعد الخطوة على التصريح الحالي.',
  'Sync attempted': 'تمت محاولة المزامنة',
  'Sync now': 'مزامنة الآن',
  'Dismiss': 'إخفاء',
  'Connected to the PTW server · changes are saved for your projects and logged.':
      'متصل بالسيرفر · التغييرات تُحفظ لمشروعاتك ويتم تسجيلها.',
  'Demo mode on this device · sample data only · saved locally on this device.':
      'وضع تجريبي على هذا الجهاز · بيانات تجريبية فقط · محفوظة على هذا الجهاز.',
  'My tasks': 'مهامي',
  'All permits': 'كل التصاريح',
  'New request': 'طلب جديد',
  'Register': 'السجل',
  'Project': 'المشروع',
  'Acting as': 'الدور الحالي',
  'Signed in · {}': 'الحساب · {}',
  'Your name': 'اسمك',
  'Name for approvals': 'الاسم المستخدم في الموافقات',
  'Light mode': 'الوضع الفاتح',
  'Dark mode': 'الوضع الداكن',
  'More options': 'خيارات أخرى',
  'Permits reloaded': 'تم تحديث التصاريح',
  'Reload from server': 'تحديث من السيرفر',
  'Export backup (JSON)': 'تصدير نسخة احتياطية (JSON)',
  'Copy error log': 'نسخ سجل الأخطاء',
  'Sign out': 'الخروج من الحساب',
  'Import backup (JSON)': 'استيراد نسخة احتياطية (JSON)',
  'Reset sample demo data…': 'إعادة البيانات التجريبية…',
  'Enter your work email and password.':
      'اكتب بريد العمل وكلمة المرور.',
  'Sign in': 'الدخول للحساب',
  'Use the account your PTW admin created for you. Your company and roles come from that account.':
      'استخدم الحساب الذي أنشأه لك مسؤول النظام. شركتك وأدوارك مأخوذة من هذا الحساب.',
  'Work email': 'بريد العمل',
  'Password': 'كلمة المرور',

  // Register and lists
  'Permit register · {}': 'سجل التصاريح · {}',
  'Every permit is entered here automatically with its number when it is issued, and updated when it is suspended, cancelled or closed (Annex D).':
      'كل تصريح يُسجَّل هنا تلقائيًا برقمه عند إصداره، ويُحدَّث عند إيقافه أو إلغائه أو إغلاقه (Annex D).',
  'Verify #CODE': 'تحقق من #CODE',
  'Sector code *': 'كود القطاع *',
  'Building code *': 'كود المبنى *',
  'Sector code': 'كود القطاع',
  'Building code': 'كود المبنى',
  'Like Sec01. It goes into the permit number.':
      'مثل Sec01، ويدخل في رقم التصريح.',
  'Like EIS01, SER01 or L001. It goes into the permit number.':
      'مثل EIS01 أو SER01 أو L001، ويدخل في رقم التصريح.',
  'Register copied – paste it into Excel':
      'تم نسخ السجل – الصقه في Excel',
  'Copy register as CSV': 'نسخ السجل CSV',
  '{} Permit Register': 'سجل تصاريح {}',
  'Export Excel register': 'تصدير السجل Excel',
  'No permit issued yet.': 'لم يصدر أي تصريح بعد.',
  'Showing {} of {} · the Excel register has all of them':
      'المعروض {} من {} · ملف Excel به الكل',
  'Show 50 more': 'عرض 50 أخرى',
  'Register events': 'أحداث السجل',
  'No events yet.': 'لا توجد أحداث بعد.',
  'Company / PIC': 'الشركة / PIC',
  'Location': 'المكان',
  'Dates': 'التواريخ',
  'ENR Notice No.': 'رقم إفادة ENR',
  'ENR requirement': 'متطلبات ENR',
  'SWAP No.': 'رقم SWAP',
  'Status': 'الحالة',
  'Opened': 'تم الفتح',
  'Could not check the code now ({}). Treat the document as NOT verified until it can be checked.':
      'تعذر التحقق من الكود الآن ({}). اعتبر المستند غير موثَّق حتى يتم التحقق.',
  'Verify signature #CODE': 'تحقق من كود التوقيع #CODE',
  'Code printed on the form (e.g. #A1B2C3)':
      'الكود المطبوع على الفورم (مثل #A1B2C3)',
  'Not found in this register. Treat the document as NOT verified.':
      'غير موجود في هذا السجل. اعتبر المستند غير موثَّق.',
  'Verify': 'تحقق',
  'ENR: {}': 'ENR: {}',
  'Nothing waits for {} in {}. Switch “Acting as” to see another role\'s tasks.':
      'لا توجد مهام لـ {} في {}. غيّر "الدور الحالي" لعرض مهام دور آخر.',
  'No permits match.': 'لا توجد تصاريح مطابقة.',
  '{} · tasks': '{} · المهام',
  'Daily site brief copied for WhatsApp':
      'تم نسخ ملخص اليوم للواتساب',
  'Share': 'مشاركة',
  'Daily WhatsApp brief': 'ملخص اليوم للواتساب',
  'Choose a permit to see its route and actions.':
      'اختر تصريحًا لعرض مساره وخطواته.',
  'Permits open': 'تصاريح مفتوحة',
  'Requests in approval': 'طلبات تحت الموافقة',
  'Slackness 8 km/h active': 'تهدئة 8 كم/س سارية',
  'Slackness 30 km/h active': 'تهدئة 30 كم/س سارية',
  'Search No., KP, room, company': 'ابحث برقم أو KP أو غرفة أو شركة',
  'Sample': 'تجريبي',
  '{}h {}m': '{} س {} د',
  '{}m': '{} د',
  'All types': 'كل الأنواع',

  // New request
  'No': 'لا',
  'Yes': 'نعم',
  'Choose from gallery / files': 'اختر من الصور / الملفات',
  'Take photo with camera': 'صوّر بالكاميرا',
  'Photo {}': 'صورة {}',
  'Open photo': 'فتح الصورة',
  'Remove photo': 'حذف الصورة',
  'Upload': 'ارفع',
  'Upload another': 'ارفع كمان',
  'Which permit': 'أي تصريح',
  'Upload photo before': 'ارفع صورة قبل',
  'Upload photo after': 'ارفع صورة بعد',
  'Upload approved copy': 'ارفع النسخة المعتمدة',
  'Upload block permit photo': 'ارفع صورة تصريح البلوك',
  'Upload each selected EHS permit ("Other": also write which one)':
      'ارفع كل تصريح EHS اخترته (و"أخرى": اكتب أي تصريح)',
  'Workers list – photos (up to {})':
      'كشف العمال – صور (بحد أقصى {})',
  'Required': 'مطلوب',
  'Not required': 'غير مطلوب',
  'Fill all required fields marked *': 'أكمل كل الخانات المطلوبة *',
  'PIC phone: write the number only, like 0100 000 0001':
      'تليفون PIC: اكتب الرقم فقط، مثل 0100 000 0001',
  'Select at least one working day within the permit dates':
      'اختر يوم عمل واحدًا على الأقل داخل تواريخ التصريح',
  'Only the PIC can submit. Switch "Acting as" to PIC.':
      'PIC فقط يمكنه تقديم الطلب. غيّر "الدور الحالي" إلى PIC.',
  'Request revised and resubmitted to EHS':
      'تم تعديل الطلب وإعادة إرساله إلى EHS',
  'Request sent to EHS': 'تم إرسال الطلب إلى EHS',
  'Revise & Resubmit · {}': 'تعديل وإعادة إرسال · {}',
  'New request · {}': 'طلب جديد · {}',
  'Same fields and choices as the paper form {}. You request it as the PIC. It goes to EHS{}, then {}.':
      'نفس خانات واختيارات الفورم الورقي {}. تطلبه بصفتك PIC. يذهب إلى EHS{}، ثم {}.',
  ', then the Host': '، ثم Host',
  'the Host\'s Permit Manager': 'مدير تصاريح جهة Host',
  'the Permit Manager of the executing company':
      'مدير تصاريح الشركة المنفذة',
  'Continuing work from {} (new permit number; max duration 30 days).':
      'استكمال عمل التصريح {} (برقم جديد؛ أقصى مدة 30 يومًا).',
  'Returned by {} {}: {}': 'أعاده {} {}: {}',
  'Permit': 'التصريح',
  'Previous permit No.': 'رقم التصريح السابق',
  'TAP / GWP No.': 'رقم TAP / GWP',
  'Date': 'التاريخ',
  'HOST (owner)': 'HOST (صاحب المكان)',
  'Other Host': 'Host آخر',
  'Part 1 · Guest request': 'الجزء 1 · طلب الضيف (Guest)',
  'Part 1 · Request': 'الجزء 1 · الطلب',
  'GUEST': 'الضيف (Guest)',
  'Company': 'الشركة',
  'Subcontractor name': 'اسم مقاول الباطن',
  'Subcontractor works for': 'مقاول الباطن يعمل لصالح',
  'Decides which Permit Manager issues it (not printed on the form).':
      'يحدد مدير التصاريح الذي يصدره (لا يُطبع على الفورم).',
  'Discipline': 'التخصص',
  'Guest PIC name': 'اسم PIC الضيف',
  'PIC name': 'اسم PIC',
  'PIC phone': 'تليفون PIC',
  'No. of workers': 'عدد العمال',
  'No. of lookouts': 'عدد المراقبين (Lookouts)',
  'Emergency phone': 'تليفون الطوارئ',
  'Line / section': 'الخط / القطاع',
  'Station': 'المحطة',
  'From KP (e.g. 12+300)': 'من KP (مثل 12+300)',
  'From KP': 'من KP',
  'To KP': 'إلى KP',
  'Length (m)': 'الطول (م)',
  'Calculated from KPs (e.g. 12 to 14 = 2000 m).':
      'يُحسب من الكيلومترات (مثل 12 إلى 14 = 2000 م).',
  'Zone': 'المنطقة (Zone)',
  'Other Zone': 'منطقة أخرى',
  'Distance d from the track': 'المسافة d من السكة',
  'Work': 'العمل',
  'Activity': 'النشاط',
  'Other activity': 'نشاط آخر',
  'Building / location': 'المبنى / المكان',
  'Building': 'المبنى',
  'Room name / No. (or KP)': 'اسم / رقم الغرفة (أو KP)',
  'Room name / No.': 'اسم / رقم الغرفة',
  'Level': 'الدور',
  'Room owner': 'صاحب الغرفة',
  'Other room owner': 'صاحب غرفة آخر',
  'Description of the work (tools and method)':
      'وصف العمل (الأدوات والطريقة)',
  'Description of the work': 'وصف العمل',
  'Equipment & tools': 'المعدات والأدوات',
  'Date from': 'من تاريخ',
  'Date to * (max 30 days)': 'إلى تاريخ * (بحد أقصى 30 يومًا)',
  'Date to': 'إلى تاريخ',
  'Daily time from': 'وقت العمل اليومي من',
  'Daily time to': 'وقت العمل اليومي إلى',
  'Shift': 'الوردية',
  'Day': 'نهار',
  'Night': 'ليل',
  'ENR requirement according to distance d':
      'متطلبات ENR حسب المسافة d',
  'Set from distance d. Cut line on UP/DOWN includes Slackness 8 km/h on the adjacent track; or pick Slackness 8 km/h (only).':
      'يُحدد من المسافة d. غلق الخط على UP أو DOWN يشمل تهدئة 8 كم/س على السكة المجاورة؛ أو اختر تهدئة 8 كم/س (فقط).',
  'Automatic rule: Cut line on {} applies Slackness 8 km/h on adjacent {} track together (counts toward Appendix 4 limit of 2).':
      'قاعدة تلقائية: غلق الخط على {} يطبّق معه تهدئة 8 كم/س على السكة المجاورة {} (تُحسب ضمن حد ملحق 4 وهو 2).',
  'Cut line applies to both UP & DOWN tracks.':
      'غلق الخط يشمل السكتين UP و DOWN.',
  'Select Track (UP or DOWN) to pair Cut line with Slackness 8 km/h on the adjacent track.':
      'اختر السكة (UP أو DOWN) لربط غلق الخط بتهدئة 8 كم/س على السكة المجاورة.',
  'Hazards': 'المخاطر',
  'Other hazard': 'خطر آخر',
  'Part 3 · Area condition (with photos)':
      'الجزء 3 · حالة المكان (بالصور)',
  'The condition AFTER the work is written at closure.':
      'حالة المكان بعد العمل تُكتب عند الإغلاق.',
  'Part 2 · Referenced documents and permits':
      'الجزء 2 · المستندات والتصاريح المرجعية',
  'Approved MS – doc. No. / title / rev.':
      'MS المعتمد – رقم / عنوان / مراجعة',
  'Approved RA – doc. No. / title / rev.':
      'RA المعتمد – رقم / عنوان / مراجعة',
  'Workers list attached': 'كشف العمال مرفق',
  'Isolation / LOTO': 'العزل / LOTO',
  'LOTO No.': 'رقم LOTO',
  'Emergency contact': 'جهة اتصال الطوارئ',
  'Sign and resubmit as PIC': 'وقّع وأعد الإرسال بصفتك PIC',
  'Sign and submit as PIC': 'وقّع وأرسل بصفتك PIC',
  'Cancel edit': 'إلغاء التعديل',
  'You sign once as requester and PIC with the name at the top ({}).':
      'توقّع مرة واحدة كمقدم طلب و PIC بالاسم الموجود أعلى الشاشة ({}).',
  'no name yet': 'لا يوجد اسم بعد',
  'Check this value': 'راجع هذه القيمة',
  'Max {} hours a day': 'بحد أقصى {} ساعة في اليوم',
  '{} a day': '{} في اليوم',
  'Max {} hours a day (now {})':
      'بحد أقصى {} ساعة في اليوم (الآن {})',
  'Sat': 'السبت',
  'Sun': 'الأحد',
  'Mon': 'الاثنين',
  'Tue': 'الثلاثاء',
  'Wed': 'الأربعاء',
  'Thu': 'الخميس',
  'Fri': 'الجمعة',
  'Working days & Daily ENR Windows ({} scheduled)':
      'أيام العمل وفترات ENR اليومية ({} مجدولة)',
  'Select active days (e.g. uncheck Friday). Overnight windows like 23:00–02:00 count on the start day.':
      'اختر أيام العمل (مثلًا ألغِ الجمعة). الفترات الليلية مثل 23:00–02:00 تُحسب على يوم البداية.',
  'Tap any specific date to exclude holidays / non-working days:':
      'اضغط على أي تاريخ لاستبعاد الإجازات / أيام عدم العمل:',
  'Select an option': 'اختر',
  'Select at least one option': 'اختر واحدًا على الأقل',
  'EHS permits': 'تصاريح EHS',
  'EHS permits *': 'تصاريح EHS *',
  'Not stated': 'غير محدد',
  'Select the EHS permits of the work': 'اختر تصاريح EHS الخاصة بالشغل',
  'No EHS permit is attached to this request. Return it if the work needs one.':
      'لا يوجد تصريح EHS مرفق مع هذا الطلب. أرجعه إذا كان الشغل يحتاج تصريحًا.',
  'No.': 'الرقم',
  ' No. {}': ' رقم {}',
  'Item {}': 'بند {}',
  'Item': 'بند',
  'Condition before the work': 'الحالة قبل العمل',
  'Replace photo': 'تغيير الصورة',

  // Permit details
  'Completed': 'اكتمل',
  ' for {}': ' لصالح {}',
  'Back to list': 'رجوع للقائمة',
  'Copied into a new permit draft (max 30 days)':
      'تم النسخ في مسودة تصريح جديد (بحد أقصى 30 يومًا)',
  'Continue as new permit': 'استكمال بتصريح جديد',
  'View form · PDF': 'عرض الفورم · PDF',
  'handled by {}': 'المسؤول {}',
  'handled by {} for {}': 'المسؤول {} لصالح {}',
  'PIC {}': 'PIC {}',
  'Request {}': 'طلب {}',
  'Suspended by {} {} on {}: {}': 'أوقفه {} {} يوم {}: {}',
  'Weekly renewal was due {}. The permit is suspended and no work is done until it is renewed.':
      'كان موعد التجديد الأسبوعي {}. التصريح موقوف ولا يتم أي عمل حتى يُجدد.',
  'EHS additional instructions{}: {}': 'تعليمات إضافية من EHS{}: {}',
  'Details': 'التفاصيل',
  '{} · part of this TAP · printed as the last page of the TAP form':
      '{} · جزء من هذا الـ TAP · تُطبع في آخر فورم الـ TAP',
  'ENR response': 'رد ENR',
  'Opened {} · valid until {}{}{}': 'فُتح {} · صالح حتى {}{}{}',
  ' with weekly renewal': ' مع التجديد الأسبوعي',
  ' · closed {}': ' · أُغلق {}',
  ' with weekly renewal · closed {}':
      ' مع التجديد الأسبوعي · أُغلق {}',
  'Daily ENR Windows': 'فترات ENR اليومية',
  'Part 4 · Weekly renewal': 'الجزء 4 · التجديد الأسبوعي',
  'Weekly renewal': 'التجديد الأسبوعي',
  'Part 6 · Closure': 'الجزء 6 · الإغلاق',
  'Closure': 'الإغلاق',
  'Part 5 · Daily book-in / book-out log':
      'الجزء 5 · سجل الدخول / الخروج اليومي',
  'History': 'السجل الزمني',
  'No history entries.': 'لا توجد أحداث.',
  'People are booked in. {}': 'يوجد أفراد مسجلون بالداخل. {}',
  'Book out · Part 5 log': 'تسجيل الخروج · سجل الجزء 5',
  'All workers, tools and materials are out; the track is clear and safe':
      'كل العمال والأدوات والمواد خرجوا؛ السكة خالية وآمنة',
  'Block post informed': 'تم إبلاغ البلوك',
  'Safety handback declaration': 'إقرار التسليم الآمن',
  'Line handed back / Slackness lifted':
      'تم تسليم الخط / رفع التهدئة',
  'Confirm the track is clear and safe': 'أكّد أن السكة خالية وآمنة',
  'Inform the block post first': 'أبلغ البلوك أولًا',
  'Book out · {}': 'تسجيل الخروج · {}',
  'Book out': 'تسجيل الخروج',
  '{} booked out at {}{}.': '{} سجّل الخروج الساعة {}{}.',
  ' – after the block end time': ' – بعد نهاية وقت البلوك',
  'ENR informed': 'تم إبلاغ ENR',
  'Tick “ENR informed”': 'علّم على "تم إبلاغ ENR"',
  'Link #1 · ENR Resident Engineer (No Account / No PIN)':
      'رابط 1 · المهندس المقيم ENR (بدون حساب / بدون رقم سري)',
  'Link #2 · ENR Track Engineering (Auto-Generated)':
      'رابط 2 · هندسة السكة ENR (يُنشأ تلقائيًا)',
  'Send Link #1 to the ENR Resident Engineer. Once they sign, Link #2 is automatically generated for Track Engineering.':
      'أرسل الرابط 1 للمهندس المقيم ENR. بعد توقيعه يُنشأ الرابط 2 لهندسة السكة تلقائيًا.',
  'Resident Engineer endorsed! Send Link #2 to the Track Engineering Engineer to sign & approve.':
      'المهندس المقيم وقّع! أرسل الرابط 2 لمهندس هندسة السكة للتوقيع والموافقة.',
  'Tap "Get Link #{}" to load the secure single-use link from the server.':
      'اضغط "احصل على الرابط {}" لتحميل الرابط الآمن من السيرفر (يُستخدم مرة واحدة).',
  'Single-use link · valid {} days from issue. Re-issuing it disables the old one.':
      'رابط يُستخدم مرة واحدة · صالح {} أيام من إصداره. إعادة إصداره تلغي القديم.',
  'This link has expired or was issued before secure links existed. Re-issue it before sending.':
      'هذا الرابط انتهت صلاحيته أو صدر قبل تفعيل الروابط الآمنة. أعد إصداره قبل الإرسال.',
  'Link #{} ready to share': 'الرابط {} جاهز للإرسال',
  'Get Link #{}': 'احصل على الرابط {}',
  'Share Link #1 (WhatsApp)': 'أرسل الرابط 1 (واتساب)',
  'Share Link #2 (WhatsApp)': 'أرسل الرابط 2 (واتساب)',
  'Open Link #1 (Resident Eng.)': 'افتح الرابط 1 (المهندس المقيم)',
  'Open Link #2 (Track Eng.)': 'افتح الرابط 2 (هندسة السكة)',
  'Link #{} re-issued · the old link no longer works':
      'أُعيد إصدار الرابط {} · القديم لم يعد يعمل',
  'Re-issue Link #{}': 'أعد إصدار الرابط {}',
  'Or record paper response · Resident Engineer (Fallback)':
      'أو سجّل الرد الورقي · المهندس المقيم (بديل)',
  'Step 3 · the ENR resident engineer endorses the notice and sends it to track engineering.':
      'الخطوة 3 · المهندس المقيم ENR يوصي بالإفادة ويرسلها لهندسة السكة.',
  'Resident engineer name': 'اسم المهندس المقيم',
  'Comments': 'ملاحظات',
  'Reason (if returned)': 'السبب (في حالة الإعادة)',
  'Enter the resident engineer\'s name': 'اكتب اسم المهندس المقيم',
  'Endorsed and sent to track engineering':
      'تمت التوصية والإرسال لهندسة السكة',
  'Write the reason': 'اكتب السبب',
  'Returned by resident engineer': 'أعاده المهندس المقيم',
  'Or record paper approval · Track Engineering (Fallback)':
      'أو سجّل الموافقة الورقية · هندسة السكة (بديل)',
  'Step 4 · if the ENR track engineering engineer signed on paper, record the decision and attach a photo of the signed copy.':
      'الخطوة 4 · إذا وقّع مهندس هندسة السكة على الورق، سجّل القرار وأرفق صورة النسخة الموقعة.',
  'Track engineering engineer name': 'اسم مهندس هندسة السكة',
  'Official ENR Ref No. (optional)':
      'رقم القيد الرسمي ENR (اختياري)',
  'Decision': 'القرار',
  'Conditions / approved dates and times':
      'الشروط / التواريخ والأوقات المعتمدة',
  'Enter the engineer\'s name': 'اكتب اسم المهندس',
  'Save decision': 'حفظ القرار',
  'Check the scope, MS and RA of your company and the team.':
      'راجع نطاق العمل و MS و RA الخاصة بشركتك والفريق.',
  'Validate the RA and the EHS permits. You can stop any work.':
      'راجع RA وتصاريح EHS. يمكنك إيقاف أي عمل.',
  'Approve the Guest\'s use of your area.':
      'وافق على استخدام الضيف لمكانك.',
  'Instructions to the Guest (printed on the form): show this SWAP to security on request · EHS supervisor for the Guest present during the work · protect existing equipment (plastic & wood) · clean the area after work and return the keys.':
      'تعليمات للضيف (مطبوعة على الفورم): أظهر هذا الـ SWAP للأمن عند الطلب · وجود مشرف EHS للضيف أثناء العمل · حماية المعدات الموجودة (بلاستيك وخشب) · تنظيف المكان بعد العمل وإعادة المفاتيح.',
  'Keys handed over': 'تم تسليم المفاتيح',
  'Keys handed over · {}': 'تم تسليم المفاتيح · {}',
  'Other instructions': 'تعليمات أخرى',
  'Host EHS (name)': 'اسم EHS جهة Host',
  'Host EHS {}': 'EHS جهة Host: {}',
  'EHS notes / additional safety instructions (optional)':
      'ملاحظات EHS / تعليمات سلامة إضافية (اختياري)',
  'Saved on the permit when you validate — does not return the request.':
      'تُحفظ على التصريح عند الاعتماد — ولا تعيد الطلب.',
  'Reason if you return it': 'السبب إذا أعدته',
  'Tick “Keys handed over”': 'علّم على "تم تسليم المفاتيح"',
  'Checked – send to EHS': 'تمت المراجعة – أرسل إلى EHS',
  'Validated – send on': 'اعتماد وإرسال للخطوة التالية',
  'Approve': 'موافقة',
  'Return to PIC': 'إعادة إلى PIC',
  'The request was changed after {} was prepared, so that notice no longer covers it. Send a new one.':
      'تم تعديل الطلب بعد تجهيز {}، فلم تعد هذه الإفادة تغطيه. أرسل إفادة جديدة.',
  'the ENR Notice': 'إفادة ENR',
  'Written request to the ENR resident engineer for this TAP. It gets its number when you send it.':
      'طلب مكتوب للمهندس المقيم ENR لهذا الـ TAP. يأخذ رقمه عند الإرسال.',
  'To: Mr. ENR Resident Engineer · line, KPs, distance d, work and executing company are taken from the TAP.':
      'إلى: السيد المهندس المقيم ENR · الخط والكيلومترات والمسافة d والعمل والشركة المنفذة مأخوذة من الـ TAP.',
  'Requested': 'المطلوب',
  'Cut line on {} + Slackness 8 km/h on adjacent {} track.':
      'غلق الخط على {} + تهدئة 8 كم/س على السكة المجاورة {}.',
  'Other request': 'طلب آخر',
  'Time from': 'من الساعة',
  'Time to': 'إلى الساعة',
  'Train traffic announcement needed': 'مطلوب إعلان لحركة القطارات',
  'No (local coordination, 24 h before)':
      'لا (تنسيق محلي قبلها بـ 24 ساعة)',
  'Site protocol No.': 'رقم محضر الموقع',
  'Announcement No.': 'رقم الإعلان',
  'Fill the fields marked *': 'أكمل الخانات المطلوبة *',
  '{} sent': 'تم إرسال {}',
  'Send ENR Notice': 'إرسال إفادة ENR',
  'Possible clash with {}. Check with both PICs before issuing.':
      'احتمال تعارض مع {}. راجع مع PIC التصريحين قبل الإصدار.',
  'I checked the clash and the works can run together':
      'راجعت التعارض والعملان يمكن تنفيذهما معًا',
  'No clash found with open permits in the same area and dates.':
      'لا يوجد تعارض مع تصاريح مفتوحة في نفس المكان والتواريخ.',
  'Adjacent track Slackness 8 km/h is already used at 2 locations on the same dates. Appendix 4 allows no more at the same time.':
      'تهدئة 8 كم/س على السكة المجاورة مستخدمة بالفعل في موقعين في نفس التواريخ. ملحق 4 لا يسمح بأكثر من ذلك في نفس الوقت.',
  '{} is already used at 2 locations on the same dates. Appendix 4 allows no more at the same time.':
      '{} مستخدمة بالفعل في موقعين في نفس التواريخ. ملحق 4 لا يسمح بأكثر من ذلك في نفس الوقت.',
  'The permit gets the next number and is logged in the register as opened.':
      'يأخذ التصريح الرقم التالي ويُسجَّل في السجل كمفتوح.',
  'Confirm you checked the clash': 'أكّد أنك راجعت التعارض',
  'Issue and open permit': 'إصدار وفتح التصريح',
  'Waiting for ENR approval of the notice before the permit can be issued.':
      'في انتظار موافقة ENR على الإفادة قبل إصدار التصريح.',
  'Edit the request fields, then sign and send it again to EHS.':
      'عدّل خانات الطلب، ثم وقّع وأرسله مرة أخرى إلى EHS.',
  'Edit fields & resubmit': 'تعديل وإعادة إرسال',
  'Work restarts only with the approval of the person who stopped the permit ({} {}) and the Permit Manager.':
      'لا يُستأنف العمل إلا بموافقة من أوقف التصريح ({} {}) ومدير التصاريح.',
  'Restart approved by {}': 'وافق على الاستئناف {}',
  'the person who stopped it': 'من أوقفه',
  'Confirm the restart approval': 'أكّد الموافقة على الاستئناف',
  'Restart work': 'استئناف العمل',
  'Cancel permit': 'إلغاء التصريح',
  'Area handed back clean, keys returned, condition checked against the photos':
      'تم تسليم المكان نظيفًا، وإعادة المفاتيح، ومطابقة الحالة بالصور',
  'Confirm the handback': 'أكّد التسليم',
  'Close permit': 'إغلاق التصريح',
  'OVERDUE Daily ENR Window ({}, {}–{}): Line handback has not been recorded yet. Next shift is blocked until handback is closed.':
      'فترة ENR يومية متأخرة ({}، {}–{}): لم يُسجَّل تسليم الخط بعد. الوردية التالية موقوفة حتى يتم التسليم.',
  'Request Tomorrow\'s ENR Window · {}': 'اطلب فترة ENR لغدٍ · {}',
  '{} · Planned time: {}–{}. Request this daily window so the Permit Manager confirms it with ENR.':
      '{} · الوقت المخطط: {}–{}. اطلب هذه الفترة ليؤكدها مدير التصاريح مع ENR.',
  'Request tomorrow ({}–{})': 'اطلب الغد ({}–{})',
  'Adjust time & request': 'عدّل الوقت واطلب',
  'No work tomorrow': 'لا عمل غدًا',
  'Confirm Daily ENR Window · {}': 'أكّد فترة ENR اليومية · {}',
  'Requested by PIC{}: {} · {}–{}.': 'طلبها PIC{}: {} · {}–{}.',
  'Confirm daily window': 'أكّد الفترة اليومية',
  '{} asks to enter the track: {} workers, KP {} – {}{}.':
      '{} يطلب دخول السكة: {} عامل، KP {} – {}{}.',
  ', block permit {} ({}), end {}':
      '، تصريح البلوك {} ({})، النهاية {}',
  'Go-ahead · record time': 'إذن الدخول · تسجيل الوقت',
  'Go-ahead': 'إذن الدخول',
  'Book in · Part 5 log': 'تسجيل الدخول · سجل الجزء 5',
  'Book in': 'تسجيل الدخول',
  'Confirmed Daily ENR Window ({}): {}–{}{}':
      'فترة ENR اليومية المؤكدة ({}): {}–{}{}',
  ' · Block {}': ' · البلوك {}',
  'Get the cut-line / slackness permit from the block post first, then send its photo.':
      'احصل أولًا على تصريح غلق الخط / التهدئة من البلوك، ثم أرسل صورته.',
  'Call before entering the track.': 'اتصل قبل دخول السكة.',
  'Block post': 'البلوك',
  'Block permit No.': 'رقم تصريح البلوك',
  'Block permit': 'تصريح البلوك',
  'Block start': 'بداية البلوك',
  'Block end': 'نهاية البلوك',
  'Workers': 'العمال',
  'Lookouts in position': 'المراقبون (Lookouts) في أماكنهم',
  'Block post, block permit No., end time and photo are needed':
      'مطلوب البلوك ورقم تصريح البلوك ووقت النهاية والصورة',
  'Lookouts must be in position': 'يجب أن يكون المراقبون في أماكنهم',
  'Enter the number of workers': 'اكتب عدد العمال',
  'Send book-in': 'إرسال طلب الدخول',
  'Confirms the works, location, team and site conditions are unchanged. Any change needs a new permit.':
      'تأكيد أن الأعمال والمكان والفريق وظروف الموقع لم تتغير. أي تغيير يحتاج تصريحًا جديدًا.',
  'Sign renewal': 'توقيع التجديد',
  'Request closure': 'طلب الإغلاق',
  'Result': 'النتيجة',
  'Not completed / cancelled': 'لم يكتمل / أُلغي',
  'Reason if not completed': 'السبب إذا لم يكتمل',
  'Part 3 · condition of the area AFTER the work (compare with the photos before).':
      'الجزء 3 · حالة المكان بعد العمل (قارن بصور ما قبل العمل).',
  '{} · after the work': '{} · بعد العمل',
  'Damage': 'تلفيات',
  'Yes (see Part 3)': 'نعم (راجع الجزء 3)',
  'People, tools and materials removed; area left safe':
      'تم إخراج الأفراد والأدوات والمواد؛ والمكان آمن',
  'Confirm the area is safe': 'أكّد أن المكان آمن',
  'Stop this permit': 'إيقاف هذا التصريح',
  'Reason': 'السبب',
  'Cancellation reason (10.1)': 'سبب الإلغاء (10.1)',
  'Suspend': 'إيقاف',
  'PIC must book out immediately and inform the block post':
      'يجب على PIC تسجيل الخروج فورًا وإبلاغ البلوك',
  'No action for {} now.{}': 'لا توجد خطوة مطلوبة من {} الآن.{}',
  ' Next: {}.': ' التالي: {}.',
  '{} · ENR Notice ': '{} · إفادة ENR ',
  ' · Conditions: {}': ' · الشروط: {}',
  ' – {}. ': ' – {}. ',
  ' – {} · Conditions: {}. ': ' – {} · الشروط: {}. ',
  'not prepared yet. ': 'لم تُجهَّز بعد. ',
  'Valid only for the dates and times approved by ENR and the block permit.':
      'صالح فقط للتواريخ والأوقات المعتمدة من ENR وتصريح البلوك.',
  'Linked TAP: ': 'الـ TAP المرتبط: ',
  'Date(s)': 'التواريخ',
  'Time': 'الوقت',
  'Train traffic announcement': 'إعلان حركة القطارات',
  'Yes – site protocol No. {} · announcement No. {}':
      'نعم – محضر موقع رقم {} · إعلان رقم {}',
  'KP': 'KP',
  'Distance d': 'المسافة d',
  'Executing company / PIC': 'الشركة المنفذة / PIC',
  'Requester (name / mobile)': 'مقدم الطلب (الاسم / الموبايل)',
  'PIC (name / mobile)': 'PIC (الاسم / الموبايل)',
  'Guest PIC (name / mobile)': 'PIC الضيف (الاسم / الموبايل)',
  'EHS notes / instructions': 'ملاحظات / تعليمات EHS',
  'Condition BEFORE / AFTER': 'الحالة قبل / بعد',
  ' – before: {}': ' – قبل: {}',
  ' – after: {}': ' – بعد: {}',
  'Attached photos': 'الصور المرفقة',
  'Keys handed over{}{}': 'تم تسليم المفاتيح{}{}',
  'Resident Engineer: {} · {}{}': 'المهندس المقيم: {} · {}{}',
  'Resident engineer: {}': 'المهندس المقيم: {}',
  'via ENR QR Portal': 'عبر رابط ENR',
  'Track engineering engineer: {}': 'مهندس هندسة السكة: {}',
  'Request Daily Window · {}': 'طلب الفترة اليومية · {}',
  'From (HH:MM)': 'من (HH:MM)',
  'To (HH:MM)': 'إلى (HH:MM)',
  'Send Request': 'إرسال الطلب',
  'Confirm Daily Window · {}': 'تأكيد الفترة اليومية · {}',
  '{} · Planned: {}–{}': '{} · المخطط: {}–{}',
  'Confirmed start (HH:MM)': 'البداية المؤكدة (HH:MM)',
  'Confirmed end (HH:MM)': 'النهاية المؤكدة (HH:MM)',
  'Confirm window': 'تأكيد الفترة',
  'OVERDUE · Handback needed': 'متأخر · مطلوب التسليم',
  'Planned': 'مخططة',
  'Requested (D-1)': 'مطلوبة (قبلها بيوم)',
  'Confirmed': 'مؤكدة',
  'Active on track': 'العمل جارٍ على السكة',
  ' · Block {} ({})': ' · البلوك {} ({})',
  'Request window': 'اطلب الفترة',
  'No work': 'لا عمل',
  'Confirm': 'تأكيد',
  'No book-in yet.': 'لا يوجد دخول بعد.',
  'Block: {} – {} · Workers: {}': 'البلوك: {} – {} · العمال: {}',
  'Book-in: {} · Go-ahead: {}': 'الدخول: {} · الإذن: {}',
  'not given': 'لم يُعطَ',
  'Book-out: {}{} · Track clear: {} · PIC: {}':
      'الخروج: {}{} · السكة خالية: {} · PIC: {}',
  ' (after block end)': ' (بعد نهاية البلوك)',
  'Block start – end': 'بداية – نهاية البلوك',
  'Book-in': 'الدخول',
  'Book-out': 'الخروج',
  'Track clear': 'السكة خالية',
  'No renewal yet.': 'لا يوجد تجديد بعد.',
  'Next renewal due {} · {}': 'التجديد القادم {} · {}',
  'Next renewal due {} · {} of 4 done.':
      'التجديد القادم {} · تم {} من 4.',
  '{} of 4 done.': 'تم {} من 4.',

  // External ENR portal (the rest of it is already in both languages)
  'No account or PIN needed': 'لا يلزم حساب أو رقم سري',
  'Enter Resident Engineer name': 'اكتب اسم المهندس المقيم',
  'Enter return reason': 'اكتب سبب الإعادة',
  'Draw signature in the box': 'ارسم التوقيع داخل المربع',
  'This link can no longer be signed. Ask the Permit Manager for a new link.':
      'هذا الرابط لم يعد صالحًا للتوقيع. اطلب رابطًا جديدًا من مدير التصاريح.',
  'Returned via ENR Portal': 'تمت الإعادة عبر رابط ENR',
  'Endorsed · Link #2 ready for Track Engineering':
      'تمت التوصية · الرابط 2 جاهز لهندسة السكة',
  'Link #2 · ENR Track Engineering': 'الرابط 2 · هندسة السكة ENR',
  'Part 2 · Resident Engineer Endorsement (Signed)':
      'الجزء 2 · توصية المهندس المقيم (موقَّعة)',
  'Comments: {}': 'ملاحظات: {}',
  'Enter Track Engineering engineer name':
      'اكتب اسم مهندس هندسة السكة',
  'Track Engineering must be a different person from the Resident Engineer':
      'يجب أن يكون مهندس هندسة السكة شخصًا غير المهندس المقيم',
  'ENR decision saved': 'تم حفظ قرار ENR',
  'Status: {}': 'الحالة: {}',
  'Track Engineering: {}': 'هندسة السكة: {}',
  'Ref {}': 'قيد {}',
  'Conditions: {}': 'الشروط: {}',
  'View Official PDF': 'عرض ملف PDF الرسمي',
  'ENR External Portal': 'بوابة ENR الخارجية',
  'Resident Engineer': 'المهندس المقيم',
};

/// Sentences that stay in English on purpose: file text, messages for the log
/// and the WhatsApp brief sent outside the app.
const Set<String> kNotTranslated = {
  'ALSTOM · PTW Online',
  'PTW Online',
  'RME & CP',
  'Opened|Closed|Suspended|Cancelled|Restarted|ENR Notice', // a pattern
  // Both forms (in / out) have their own entry.
  'Only the PIC who requested this permit ({}) can book {}.',
};
