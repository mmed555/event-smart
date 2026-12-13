part of 'mock_repositories.dart';

// Demo content mirrored from the team website (mmed555/event-smart,
// frontend/src/mock/*.ts and context/AppContext.tsx at f7a5e58), so the
// demo accounts and what they see match the website. Differences:
// - dates are relative to today (the website's are fixed 2026 dates), so
//   the demo never goes stale;
// - totals are computed from the ticket prices, as the server does;
// - small inconsistencies inside the website's mocks are resolved (noted
//   where they happen).

String _img(String id, [int width = 900]) => 'https://images.unsplash.com/$id?auto=format&fit=crop&w=$width&q=80';

extension _Seed on MockStore {
  void seedAll() {
    _seedUsers();
    _seedEvents();
    _seedBookings();
    _seedOrganizer();
    _seedVendors();
    _seedRfqsAndOrders();
    _seedReviews();
    _seedAdmin();
    _seedPlatform();
    _seedNotifications();
  }

  void _seedUsers() {
    DateTime ago(int days) => DateTime.now().subtract(Duration(days: days));
    // INITIAL_ADMIN_USERS (adminData.ts). They cannot sign in.
    otherUsers.addAll(const [
      AppUser(id: 'USR-101', name: 'Karim Mostafa', nameAr: 'كريم مصطفى', email: 'karim@techevents.eg', role: UserRole.organizer, organizationName: 'Nile Horizon Events', phone: '+20 100 123 4567'),
      AppUser(id: 'USR-102', name: 'Tarek Al-Sayed', nameAr: 'طارق السيد', email: 'tarek@soundwave.com.eg', role: UserRole.vendor, organizationName: 'SoundWave Pro Egypt', phone: '+20 111 888 9900'),
      AppUser(id: 'USR-103', name: 'Salma El-Kady', nameAr: 'سلمى القاضي', email: 'salma@fintechforum.org', role: UserRole.organizer, organizationName: 'Fintech Forum Egypt', phone: '+20 122 345 6789'),
      AppUser(id: 'USR-104', name: 'Ahmed Hassan', nameAr: 'أحمد حسن', email: 'ahmed.hassan@gmail.com', role: UserRole.attendee, phone: '+20 106 555 4321'),
      AppUser(id: 'USR-105', name: 'Mona Youssef', nameAr: 'منى يوسف', email: 'mona.y@cairoevents.co', role: UserRole.vendor, phone: '+20 114 777 2211'),
      AppUser(id: 'USR-106', name: 'Dr. Ziad Nader', nameAr: 'د. زياد نادر', email: 'admin.ziad@eventsmart.com', role: UserRole.superAdmin, phone: '+20 109 000 1122'),
    ]);
    joinedAt.addAll({
      MockStore.attendeeId: ago(320),
      MockStore.organizerId: ago(470),
      MockStore.vendorId: ago(300),
      MockStore.adminId: ago(700),
      'USR-101': ago(476),
      'USR-102': ago(410),
      'USR-103': ago(260),
      'USR-104': ago(330),
      'USR-105': ago(190),
      'USR-106': ago(720),
    });
    lastLogin.addAll({'USR-101': ago(13), 'USR-102': ago(13), 'USR-103': ago(14), 'USR-104': ago(15), 'USR-105': ago(40), 'USR-106': ago(1)});
    // `eventsCount` / `bookingsCount` / `rfqsCount` / `spentOrEarned` of INITIAL_ADMIN_USERS;
    // the three demo accounts get small figures of their own (the website
    // lists no dossier for them).
    activity.addAll({
      'USR-101': (events: 6, bookings: null, rfqs: null, volume: 420000),
      'USR-102': (events: null, bookings: null, rfqs: 14, volume: 310000),
      'USR-103': (events: 3, bookings: null, rfqs: null, volume: 185000),
      'USR-104': (events: null, bookings: 8, rfqs: null, volume: 9450),
      'USR-105': (events: null, bookings: null, rfqs: 5, volume: 80000),
      MockStore.attendeeId: (events: null, bookings: 3, rfqs: null, volume: 2150),
      MockStore.organizerId: (events: 5, bookings: null, rfqs: null, volume: 365000),
      MockStore.vendorId: (events: null, bookings: null, rfqs: 9, volume: 214000),
    });
    AuditEntry log(String id, String action, String actionAr, DateTime at, String details, String detailsAr, [String actor = 'Self']) =>
        AuditEntry(id: id, action: action, actionAr: actionAr, at: at, details: details, detailsAr: detailsAr, actor: actor);
    audit.addAll({
      'USR-101': [
        log('LOG-01', 'Created Event', 'إنشاء فعالية جديدة', DateTime(2026, 11, 15, 14, 20), 'Submitted "Tech Summit Cairo 2026" for moderation',
            'تقديم قمة القاهرة التقنية 2026 للمراجعة'),
        log('LOG-02', 'Updated Profile', 'تحديث الملف الشخصي', DateTime(2026, 10, 2, 11, 5), 'Changed company commercial registry reference',
            'تحديث مرجع السجل التجاري للشركة'),
      ],
      'USR-102': [
        log('LOG-03', 'Uploaded KYC', 'رفع وثائق التحقق KYC', DateTime(2026, 11, 17, 10, 15),
            'Uploaded updated Tax Card and Commercial Register for annual renewal', 'رفع البطاقة الضريبية المجددة والسجل التجاري'),
        log('LOG-04', 'Submitted Quote', 'تقديم عرض سعر', DateTime(2026, 11, 16, 16, 30), 'Quoted on RFQ-2026-0318 for Sound & Audio engineering',
            'تقديم عرض سعر لطلب صوتيات قمة القاهرة'),
      ],
      'USR-103': [
        log('LOG-05', 'Created Event', 'إنشاء فعالية جديدة', DateTime(2026, 11, 16, 9), 'Submitted "Fintech Revolution Cairo" for approval',
            'تقديم ملتقى ثورة التكنولوجيا المالية للمراجعة'),
      ],
      'USR-104': [
        log('LOG-06', 'Booked Ticket', 'حجز تذكرة', DateTime(2026, 11, 18, 19, 55), 'Purchased VIP Pass for Tech Summit Cairo 2026',
            'شراء تذكرة VIP لقمة القاهرة التقنية'),
      ],
      'USR-105': [
        log('LOG-07', 'Account Suspended', 'تجميد الحساب إدارياً', DateTime(2026, 11, 12, 11),
            'Suspended by Super Admin due to breach of vendor service level agreements', 'تجميد الحساب من قبل المشرف لمخالفة اتفاقية مستوى الخدمة',
            'Super Admin'),
      ],
      'USR-106': [
        log('LOG-08', 'System Governance', 'حوكمة النظام', DateTime(2026, 11, 18, 20, 30), 'Reviewed and verified 3 vendor KYC files',
            'مراجعة وتوثيق 3 ملفات موردين'),
      ],
    });
    accountStatus['USR-105'] =
        (status: AccountStatus.suspended, reason: 'Repeated cancellation of accepted RFQ orders without advance notice.');
  }

  EventItem _event(
    String id,
    String title,
    String titleAr,
    String category,
    String venue,
    String city,
    String address,
    DateTime start,
    int days,
    int endHour,
    String organizer,
    List<TicketType> tiers, {
    required String img,
    required String description,
    required String descriptionAr,
    double? match,
    double? rating,
    int reviews = 0,
    int capacity = 0,
    bool featured = false,
    List<Speaker> speakers = const [],
    List<AgendaItem> agenda = const [],
    int endMinute = 0,
  }) =>
      EventItem(
        id: id,
        title: title,
        titleAr: titleAr,
        organizerName: organizer,
        organizerId: organizer == 'Nile Horizon Events' ? MockStore.organizerId : null,
        category: category,
        city: city,
        venue: venue,
        address: address,
        startsAt: start,
        endsAt: DateTime(start.year, start.month, start.day + days - 1, endHour, endMinute),
        format: 'IN_PERSON',
        description: description,
        descriptionAr: descriptionAr,
        ticketTypes: tiers,
        matchScore: match,
        imageUrl: img,
        capacity: capacity,
        rating: rating,
        reviewsCount: reviews,
        featured: featured,
        speakers: speakers,
        agenda: agenda,
      );

  void _seedEvents() {
    final summit = MockStore.inDays(14, 9);
    final list = [
      _event(
        '1',
        'Tech Summit Cairo 2026',
        'قمة القاهرة للتكنولوجيا 2026',
        'Technology',
        'CICC (Cairo International Convention Center)',
        'Cairo',
        'El-Nasr Rd, Nasr City, Cairo Governorate',
        summit,
        2,
        18,
        'Nile Horizon Events',
        const [
          TicketType(id: 'tier-1', name: 'Regular Pass', price: 350, capacity: 1000, remaining: 128, cancellable: true,
              perks: ['Full 2-Day Conference Access', 'Expo Hall & Workshops', 'Digital Certificate of Attendance']),
          TicketType(id: 'tier-2', name: 'VIP Pass', price: 850, capacity: 200, remaining: 24, cancellable: true,
              perks: ['All Regular Pass Perks', 'Reserved Front-Row Seating', 'VIP Networking Lounge & Lunch', 'Fast-Track Gate Check-in']),
          TicketType(id: 'tier-3', name: 'Student Pass', price: 150, capacity: 300, remaining: 12,
              perks: ['Access with Valid Student ID', 'Keynote Livestream Hall', 'Career & Mentorship Corner']),
        ],
        img: _img('photo-1540575467063-178a50c2df87'),
        description:
            "Egypt's largest gathering of engineers, founders and investors. Two days of keynotes on applied AI, cloud infrastructure, fintech and the MENA startup ecosystem — with hands-on workshops, a startup expo hall, and curated networking sessions.",
        descriptionAr: 'أكبر تجمع للمهندسين والمؤسسين والمستثمرين في مصر. يومان من الكلمات الرئيسية وورش العمل المتخصصة في الذكاء الاصطناعي والحوسبة السحابية وبيئة الشركات الناشئة.',
        match: .97,
        rating: 4.9,
        reviews: 342,
        capacity: 1500,
        featured: true,
        speakers: seedSpeakers(),
        agenda: [
          AgendaItem(id: 'ag-1', title: 'Registration & Smart QR Check-in', room: 'Gate A & Foyer',
              startsAt: summit, endsAt: summit.add(const Duration(hours: 1))),
          AgendaItem(id: 'ag-2', title: 'Opening Keynote: Sovereign AI & The Egyptian Tech Landscape', speaker: 'Eng. Karim Farouk', room: 'Main Auditorium',
              startsAt: summit.add(const Duration(hours: 1)), endsAt: summit.add(const Duration(hours: 2, minutes: 30))),
          AgendaItem(id: 'ag-3', title: 'Panel Discussion: Scaling Cloud Architectures across MENA', speaker: 'Dr. Laila Mostafa', room: 'Hall 2 (Enterprise)',
              startsAt: summit.add(const Duration(hours: 2, minutes: 45)), endsAt: summit.add(const Duration(hours: 4))),
          AgendaItem(id: 'ag-4', title: 'Hands-on Workshop: Deploying LLMs in High-Throughput Production', room: 'Workshop Lab B',
              startsAt: summit.add(const Duration(hours: 5)), endsAt: summit.add(const Duration(hours: 7, minutes: 30))),
        ],
      ),
      _event('2', 'UX & Design Conference 2026', 'مؤتمر تجربة المستخدم والتصميم 2026', 'Design & Creativity', 'GrEEK Campus, Downtown', 'Cairo',
          '28 Falaki St, Bab El Louk, Cairo', MockStore.inDays(21, 10), 1, 17, 'Cairo Design Week', const [
        TicketType(id: 'tier-ux-1', name: 'Standard Ticket', price: 250, capacity: 350, remaining: 42, cancellable: true,
            perks: ['Full Conference Access', 'Portfolio Review Session', 'Coffee & Networking']),
      ],
          img: _img('photo-1559136555-9303baea8ebd'),
          description: 'Design systems, accessibility standards (WCAG 2.1), micro-interactions, and AI-assisted design workflows with top product designers.',
          descriptionAr: 'ورش عمل ومحاضرات متخصصة في نظم التصميم (Design Systems) ومعايير سهولة الوصول وتصميم المنتجات الرقمية الحديثة.',
          match: .92, rating: 4.8, reviews: 180, capacity: 400, featured: true),
      _event('3', 'Applied AI Workshop: LLMs in Production', 'ورشة الذكاء الاصطناعي: تشغيل النماذج في بيئة الإنتاج', 'Technology',
          'Smart Village Innovation Lab', 'Giza', 'KM 28 Cairo-Alex Desert Road', MockStore.inDays(7, 13), 1, 18, 'Nile Horizon Events', const [
        TicketType(id: 'tier-ai-free', name: 'Free Pass (RSVP Required)', price: 0, capacity: 60, remaining: 18,
            perks: ['Lab Access with Cloud Compute', 'Code Repository Access', 'Certificate']),
      ],
          img: _img('photo-1485827404703-89b55fcc595e'),
          description: 'Free hands-on technical workshop for senior engineers building retrieval-augmented generation and autonomous AI workflows.',
          descriptionAr: 'ورشة تطبيقية عملية للمهندسين المتخصصين في بناء تطبيقات النماذج اللغوية الكبيرة وتقنيات الـ RAG.',
          match: .95, rating: 4.9, reviews: 95, capacity: 60),
      _event('4', 'Startup Pitch Night Alexandria', 'ليلة عروض الشركات الناشئة بالإسكندرية', 'Business & Entrepreneurship', 'Bibliotheca Alexandrina',
          'Alexandria', 'El Shatby, Alexandria', MockStore.inDays(10, 18), 1, 21, 'Startup Alex Hub', const [
        TicketType(id: 'tier-alex-1', name: 'General Admission', price: 120, capacity: 250, remaining: 64,
            perks: ['Pitch Viewing Access', 'Cocktail Mixer & Networking']),
      ],
          img: _img('photo-1556761175-5973dc0f32e7'),
          description: '10 shortlisted Egyptian startups pitch before regional angel syndicates and venture capitalists in Alexandria.',
          descriptionAr: 'عشر شركات ناشئة مصرية واعدة تقدم عروضها أمام مستثمرين وممثلي صناديق رأس المال المخاطر.',
          match: .88, rating: 4.7, reviews: 110, capacity: 250, endMinute: 30),
      _event('5', 'Nile Sound & Indie Music Festival', 'مهرجان صوت النيل للموسيقى المستقلة', 'Music & Entertainment', 'Al-Azhar Park Amphitheatre',
          'Cairo', 'Salah Salem St, Al-Darb Al-Ahmar, Cairo', MockStore.inDays(30, 16), 3, 23, 'Nile Live Music', const [
        TicketType(id: 'tier-music-3d', name: '3-Day Festival Pass', price: 600, capacity: 2000, remaining: 310,
            perks: ['3-Day Gate Entry', 'Concert Stage Access', 'Food Court Discount']),
      ],
          img: _img('photo-1501281668745-f7f57925c3b4'),
          description: '3-day open-air indie concert with live performances, art installations, food trucks, and panoramic views of historic Cairo.',
          descriptionAr: 'ثلاثة أيام من الحفلات الحية للموسيقى المستقلة ومعارض الفنون البصرية في الهواء الطلق بحديقة الأزهر.',
          rating: 4.8, reviews: 520, capacity: 2000),
      _event('6', 'Mindful Living & Yoga Retreat', 'ملاذ اليوغا والحياة الواعية', 'Health & Wellness', 'Mena House Gardens', 'Giza',
          'Pyramids Rd, Giza', MockStore.inDays(25, 8), 1, 16, 'Nile Horizon Events', const [
        TicketType(id: 'tier-yoga', name: 'Full Day Pass', price: 450, capacity: 80, remaining: 22, cancellable: true,
            perks: ['Guided Yoga & Meditation', 'Organic Healthy Lunch', 'Mindfulness Gift Pack']),
      ],
          img: _img('photo-1545205597-3d9d02c29597'),
          description: 'Recharge with guided sunrise meditation, vinyasa sessions, nutrition talks, and holistic mindfulness against the Great Pyramids.',
          descriptionAr: 'يوم متكامل للاسترخاء والتأمل وجلسات اليوغا بإشراف مدربين معتمدين في حدائق مينا هاوس المطلة على الأهرامات.',
          rating: 4.9, reviews: 78, capacity: 80),
      _event('7', 'Founders Networking Breakfast', 'إفطار تعارف مؤسسي الشركات', 'Networking & Community', 'The District, New Cairo', 'Cairo',
          'South 90th St, New Cairo', DateTime(MockStore.inDays(4, 8).year, MockStore.inDays(4, 8).month, MockStore.inDays(4, 8).day, 8, 30), 1, 11,
          'Nile Horizon Events', const [
        TicketType(id: 'tier-net-free', name: 'Guest RSVP', price: 0, capacity: 100, remaining: 35, perks: ['Breakfast Buffet', '1-on-1 Speed Networking Rounds']),
      ],
          img: _img('photo-1511578314322-379afb476865'),
          description: 'Informal breakfast and roundtable conversations for early-stage founders, operators, and growth leaders in Cairo.',
          descriptionAr: 'لقاء إفطار غير رسمي يجمع بين رواد الأعمال ومديري العمليات لمناقشة تحديات النمو وتبادل الخبرات.',
          match: .86, rating: 4.6, reviews: 45, capacity: 100, endMinute: 30),
      _event('8', 'Egypt Science & Quantum Forum', 'منتدى مصر للعلوم والتقنيات الكمية', 'Science & Research', 'Zewail City of Science & Technology',
          'Giza', 'October Gardens, 6th of October City', MockStore.inDays(40, 9), 1, 17, 'Nile Horizon Events', const [
        TicketType(id: 'tier-sci', name: 'Academic / Professional Pass', price: 200, capacity: 500, remaining: 140,
            perks: ['Full Lectures Access', 'Scientific Poster Session', 'Proceedings Book']),
      ],
          img: _img('photo-1532094349884-543bc11b234d'),
          description: 'Exploring frontiers in quantum computing, renewable energy, and nanotech research with leading Egyptian and international scientists.',
          descriptionAr: 'منتدى أكاديمي وبحثي يستعرض أحدث التطورات في الحوسبة الكمية وتطبيقات تكنولوجيا النانو بمشاركة باحثين بارزين.',
          rating: 4.8, reviews: 160, capacity: 500),
    ];
    for (final e in list) {
      events[e.id] = e;
    }
    // The past event of the demo attendee's completed booking (BK-2025-00492
    // in AppContext.tsx; the website points it at event 3 with another title).
    events[MockStore.pastEventId] = _event(MockStore.pastEventId, 'Annual AI Forum 2025', 'ملتقى الذكاء الاصطناعي السنوي 2025', 'Technology',
        'AUC New Cairo', 'Cairo', 'AUC Avenue, New Cairo', MockStore.inDays(-30, 10), 1, 16, 'Nile Horizon Events', const [
      TicketType(id: 'tier-ai25', name: 'Attendance Ticket', price: 200, capacity: 300, remaining: 0),
    ],
        img: _img('photo-1485827404703-89b55fcc595e'),
        description: 'A day of talks on applied machine learning, MLOps and AI products built in Egypt.',
        descriptionAr: 'يوم من المحاضرات عن تطبيقات تعلم الآلة وتشغيل النماذج ومنتجات الذكاء الاصطناعي المصرية.',
        rating: 4.7,
        reviews: 64,
        capacity: 300);
    for (final e in events.values) {
      capacity[e.id] = e.capacity;
    }
    // Two ADMIT scans in INITIAL_GATE_SCANS (organizerData.ts).
    checkedIn['1'] = 2;
  }

  void _seedBookings() {
    final summit = events['1']!, ux = events['2']!, past = events[MockStore.pastEventId]!;
    Ticket t(String id, String code, String type, int price, bool cancellable, TicketStatus status, String seat, String gate) => Ticket(
          id: id,
          code: code,
          holderName: 'Sara Mansour',
          ticketTypeName: type,
          price: price,
          cancellable: cancellable,
          status: status,
          qrToken: status == TicketStatus.reserved ? '' : newQrToken(id),
          seat: seat,
          gate: gate,
        );
    Booking b(String id, EventItem e, BookingStatus status, List<Ticket> tickets, int daysAgo) => Booking(
          id: id,
          code: id,
          eventId: e.id,
          eventTitle: e.title,
          eventStartsAt: e.startsAt,
          venue: e.venue,
          city: e.city,
          status: status,
          total: tickets.fold(0, (sum, t) => sum + t.price),
          tickets: tickets,
          createdAt: DateTime.now().subtract(Duration(days: daysAgo)),
        );
    bookings.addAll([
      b('BK-2026-01942', summit, BookingStatus.confirmed, [
        t('TKT-00744', 'EVQ-2026-TCS-00744', 'Regular Pass', 350, true, TicketStatus.confirmed, 'Hall A · Row G · Seat 14', 'Gate A'),
        t('TKT-00743', 'EVQ-2026-TCS-00743', 'Regular Pass', 350, true, TicketStatus.confirmed, 'Hall A · Row G · Seat 15', 'Gate A'),
        t('TKT-00742', 'EVQ-2026-TCS-00742', 'VIP Pass', 850, true, TicketStatus.confirmed, 'VIP Lounge · Row A · Seat 01', 'VIP Gate'),
      ], 13),
      // Pending on the website too: the seats are reserved, payment not made.
      b('BK-2026-01811', ux, BookingStatus.pending, [
        t('TKT-00311', 'EVQ-2026-UDC-00311', 'Standard Ticket', 250, true, TicketStatus.reserved, 'Auditorium B · Row C · Seat 08', 'Gate 2'),
      ], 9),
      b('BK-2025-00492', past, BookingStatus.completed, [
        t('TKT-00092', 'EVQ-2025-AI-00092', 'Attendance Ticket', 200, false, TicketStatus.used, 'Hall 1 · Seat 08', 'Gate 3'),
      ], 45),
    ]);
    for (final x in bookings) {
      bookingOwner[x.id] = MockStore.attendeeId;
    }
  }

  void _seedOrganizer() {
    for (final e in events.values.where((e) => e.organizerName == 'Nile Horizon Events' && e.id != MockStore.pastEventId)) {
      organizerEvents.add(OrganizerEvent(
          id: e.id, title: e.title, city: e.city, startsAt: e.startsAt, status: 'PUBLISHED', sold: e.capacity - e.remaining, capacity: e.capacity));
      eventOwner[e.id] = 'Nile Horizon Events';
      drafts[e.id] = MockStore.draftOf(e);
    }
    organizerEvents.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  void _seedVendors() {
    // MarketplaceView.tsx (organizer side) + INITIAL_VENDOR_PROFILE for ven-1,
    // the demo vendor account. The website shows ven-1 as "SoundWave Egypt"
    // to organizers and "Pharos Audio & Lighting" to the vendor;
    // the app uses the vendor profile name for both.
    vendors.addAll({
      MockStore.vendorId: (name: 'Pharos Audio & Lighting', category: 'Sound & Audio', city: 'Cairo'),
      'ven-2': (name: 'Cairo Stage Craft & Audio', category: 'Stage & Lighting', city: 'Giza'),
      'ven-3': (name: 'Acoustic Pro Systems', category: 'Sound & Audio', city: 'Cairo'),
      'ven-4': (name: 'Nile Vision LED Displays', category: 'Visual & LED Screens', city: 'Cairo'),
      'ven-5': (name: 'Cairo Badge & Print Solutions', category: 'Badges & Gate Registration', city: 'Cairo'),
      // INITIAL_VENDOR_KYC (adminData.ts): companies in the Super Admin's queue.
      'KYC-2026-001': (name: 'SoundWave Pro Egypt', category: 'Sound & Audio', city: 'Cairo'),
      'KYC-2026-002': (name: 'Nile Vision AV & Lighting', category: 'Stage & Lighting', city: 'Cairo'),
      'KYC-2026-003': (name: 'Apex Crowd Security & Safety', category: 'Badges & Gate Registration', city: 'Giza'),
      'KYC-2026-004': (name: 'Pyramid Stages & Truss Fabrication', category: 'Stage & Lighting', city: 'Giza'),
    });
    vendorRating.addAll({MockStore.vendorId: 4.9, 'ven-2': 4.8, 'ven-3': 4.6, 'ven-4': 4.95, 'ven-5': 4.75});
    // 38 on the website, 3 of them listed (INITIAL_VENDOR_REVIEWS).
    vendorRatingCount.addAll({MockStore.vendorId: 35, 'ven-2': 29, 'ven-3': 19, 'ven-4': 52, 'ven-5': 21});
    matchScore.addAll({MockStore.vendorId: .96, 'ven-2': .92, 'ven-4': .97, 'ven-5': .89});

    VendorService svc(String id, String name, String category, int price,
            {int? max, String? unit, bool active = true, String description = '', List<String> features = const [], int? days, String ar = '', PricingModel model = PricingModel.daily, String image = ''}) =>
        VendorService(
            id: id,
            name: name,
            category: category,
            fromPrice: price,
            maxPrice: max,
            unitLabel: unit,
            active: active,
            description: description,
            features: features,
            turnaroundDays: days,
            nameAr: ar,
            pricingModel: model,
            imageUrl: image);
    services.addAll({
      // INITIAL_VENDOR_SERVICES (vendorData.ts).
      MockStore.vendorId: [
        svc('srv_1', 'Concert Line-Array Audio System', 'Sound & Acoustics', 35000, max: 65000, unit: 'per day',
            ar: 'منظومة صوتية احترافية للحفلات والمسارح (Line Array)',
            image: 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=600&auto=format&fit=crop&q=80',
            description: 'Dual 12-inch active Line Array system with digital FOH console, stage monitors, and RF multi-mic setups suitable for audiences up to 5,000.',
            days: 2,
            features: const ['Line Array Speakers', '32-Channel Digital Mixer', 'Wireless Sennheiser Mics', 'Dedicated Sound Engineer']),
        svc('srv_2', 'Intelligent Beam & Wash Lighting Rig', 'Stage Lighting', 28000, max: 50000, unit: 'per day',
            ar: 'شبكة إضاءة مسرحية ذكية (Beam & Wash Movers)',
            image: 'https://images.unsplash.com/photo-1508700115892-45ecd05ae2ad?w=600&auto=format&fit=crop&q=80',
            description: 'Complete truss-mounted lighting package with 24 beam movers, 16 wash lights, haze machines, and DMX console controller.',
            days: 1,
            features: const ['24 Moving Beam 17R', '16 LED Wash Lights', 'GrandMA DMX Console', 'Haze / Smoke FX']),
        svc('srv_3', 'High-Resolution Indoor LED Screen Wall (P2.6)', 'LED Screens', 1200, max: 1800, unit: 'per sqm / day',
            ar: 'شاشات عرض LED داخلية فائقة الدقة (P2.6 UHD)',
            model: PricingModel.perUnit,
            image: 'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?w=600&auto=format&fit=crop&q=80',
            description: 'High refresh rate indoor LED displays customizable from 12 sqm up to 100 sqm with 4K video processors and NovaStar controllers.',
            days: 2,
            features: const ['Pixel Pitch 2.6mm', '3840Hz Refresh Rate', 'NovaStar Video Processor', 'Curved or Flat Configurations']),
        svc('srv_4', 'Heavy-Duty Aluminum Stage & Truss Structure', 'Stage Construction', 40000, max: 90000, unit: 'per event setup',
            ar: 'بناء وتجهيز مسارح وهياكل ترَس ألومنيوم معتمدة',
            model: PricingModel.custom,
            image: 'https://images.unsplash.com/photo-1464366400600-7168b8af9bc3?w=600&auto=format&fit=crop&q=80',
            description: 'Certified modular stage platforms (height 60cm - 160cm) with non-slip flooring, safety handrails, and customized backdrop structures.',
            days: 3,
            features: const ['Certified Load Ratings', 'Adjustable Stage Height', 'Skirt & Carpet Included', 'Engineered Truss Roof Option']),
      ],
      // The website lists only tags for the other vendors; the "from"
      // prices here are the app's, taken from their quotations.
      'ven-2': [svc('srv_21', 'Truss Rigs', 'Stage & Lighting', 22000), svc('srv_22', 'Moving Heads & DMX Lighting', 'Stage & Lighting', 18000), svc('srv_23', 'Modular Stages', 'Stage & Lighting', 25000)],
      'ven-3': [svc('srv_31', 'Line Array & Wireless Mics', 'Sound & Audio', 30000, active: false)],
      'ven-4': [svc('srv_41', 'P2.6 LED Wall', 'Visual & LED Screens', 45000), svc('srv_42', '4K Processors', 'Visual & LED Screens', 8000), svc('srv_43', 'Confidence Monitors', 'Visual & LED Screens', 4000)],
      'ven-5': [svc('srv_51', 'Thermal Badges', 'Badges & Gate Registration', 9000), svc('srv_52', 'Lanyards', 'Badges & Gate Registration', 3000), svc('srv_53', 'Hostess Desks', 'Badges & Gate Registration', 6000)],
    });

    DateTime ago(int days) => DateTime.now().subtract(Duration(days: days));
    KycDocument doc(KycDocType type, String title, String number, double mb, DateTime uploaded, [DateTime? issued, DateTime? expires]) => KycDocument(
        type: type,
        fileName: title,
        sizeBytes: (mb * 1024 * 1024).round(),
        uploadedAt: uploaded,
        docNumber: number,
        issueDate: issued,
        expiryDate: expires);
    Map<KycDocType, KycDocument> docs(String cr, double crMb, String tax, double taxMb, DateTime uploaded,
            {DateTime? crIssued, DateTime? crExpires, DateTime? taxIssued, DateTime? taxExpires}) =>
        {
          KycDocType.commercialRegister: doc(KycDocType.commercialRegister, 'Commercial Register Certificate', cr, crMb, uploaded, crIssued, crExpires),
          KycDocType.taxCard: doc(KycDocType.taxCard, 'Tax Registration Card', tax, taxMb, uploaded, taxIssued, taxExpires),
        };
    // VendorKYCItem in adminData.ts (INITIAL_VENDOR_KYC): numbers, dates and
    // contacts as the website prints them.
    kyc.addAll({
      // INITIAL_VENDOR_PROFILE.kycStatus: the demo vendor is verified.
      MockStore.vendorId: VendorKyc(
          status: KycStatus.verified,
          documents: docs('109847291', 2.1, '482-910-385', 1.2, ago(320),
              crIssued: DateTime(2025, 1, 10), crExpires: DateTime(2028, 1, 9), taxIssued: DateTime(2024, 6, 1), taxExpires: DateTime(2029, 5, 31))),
      for (final id in ['ven-2', 'ven-3', 'ven-4', 'ven-5'])
        id: VendorKyc(
            status: KycStatus.verified,
            documents: docs('CR-$id', 1.5, 'TX-$id', 1.0, ago(200),
                crIssued: DateTime(2025, 2, 1), crExpires: DateTime(2028, 1, 31), taxIssued: DateTime(2025, 2, 1), taxExpires: DateTime(2030, 1, 31))),
      // The backend's other demo vendors (docs/demo-accounts.md).
      for (final id in ['demo-ven-catering', 'demo-ven-security', 'demo-ven-photo'])
        id: VendorKyc(status: KycStatus.verified, documents: docs('CR-$id', 1.4, 'TX-$id', 0.9, ago(120))),
      'demo-ven-pending': VendorKyc(status: KycStatus.pending, documents: docs('CR-DSB-3341', 1.9, '511-204-778', 1.1, ago(2))),
      'demo-ven-rejected': VendorKyc(
          status: KycStatus.rejected,
          documents: docs('CR-ODC-7710', 1.2, '603-118-245', 0.8, ago(9)),
          rejectionReason: 'Commercial register scan expired; please upload renewed copy.'),
      'KYC-2026-001': VendorKyc(
          status: KycStatus.pending,
          documents: docs('CR-104829', 2.4, '582-914-302', 1.8, DateTime(2026, 11, 17, 10, 15),
              crIssued: DateTime(2024, 3, 10), crExpires: DateTime(2027, 3, 9), taxIssued: DateTime(2022, 6, 1), taxExpires: DateTime(2027, 5, 31))),
      'KYC-2026-002': VendorKyc(
          status: KycStatus.pending,
          documents: docs('CR-209184', 3.1, '419-725-881', 1.5, DateTime(2026, 11, 16, 14, 40),
              crIssued: DateTime(2024, 1, 15), crExpires: DateTime(2027, 1, 14), taxIssued: DateTime(2023, 2, 10), taxExpires: DateTime(2028, 2, 9))),
      'KYC-2026-003': VendorKyc(
          status: KycStatus.revisionRequested,
          documents: docs('CR-938210', 0.8, '381-492-105', 1.2, DateTime(2026, 11, 15, 8, 30),
              crIssued: DateTime(2021, 4, 12), crExpires: DateTime(2026, 4, 11), taxIssued: DateTime(2021, 5, 20), taxExpires: DateTime(2026, 5, 19)),
          rejectionReason: 'The uploaded Commercial Register scan is blurry and the company activity field is truncated. Please upload a clear 300dpi scan.'),
      'KYC-2026-004': VendorKyc(
          status: KycStatus.verified,
          documents: docs('CR-847291', 4.2, '293-841-764', 2.1, DateTime(2026, 11, 12, 11, 20),
              crIssued: DateTime(2023, 8, 1), crExpires: DateTime(2026, 7, 31), taxIssued: DateTime(2023, 9, 1), taxExpires: DateTime(2028, 8, 31))),
    });
    kycInfo.addAll({
      'KYC-2026-001': (
        contact: 'Tarek Al-Sayed',
        email: 'tarek@soundwave.com.eg',
        phone: '+20 111 888 9900',
        submittedAt: DateTime(2026, 11, 17, 10, 15),
        established: 2018,
        reviewedAt: null
      ),
      'KYC-2026-002': (
        contact: 'Eng. Mostafa Nour',
        email: 'm.nour@nilevision.eg',
        phone: '+20 102 444 3322',
        submittedAt: DateTime(2026, 11, 16, 14, 40),
        established: 2020,
        reviewedAt: null
      ),
      'KYC-2026-003': (
        contact: 'Col. Ashraf Fathy',
        email: 'info@apexsecurity.eg',
        phone: '+20 120 999 5544',
        submittedAt: DateTime(2026, 11, 15, 8, 30),
        established: 2016,
        reviewedAt: null
      ),
      'KYC-2026-004': (
        contact: 'Ibrahim Sabry',
        email: 'ibrahim@pyramidstages.com',
        phone: '+20 115 678 1234',
        submittedAt: DateTime(2026, 11, 12, 11, 20),
        established: 2015,
        reviewedAt: DateTime(2026, 11, 13, 15)
      ),
    });

    // INITIAL_VENDOR_PROFILE and INITIAL_VENDOR_PAYOUT_SETTINGS (vendorData.ts).
    vendorProfiles[MockStore.vendorId] = VendorProfile(
      name: 'Pharos Audio & Lighting',
      nameAr: 'ساوند ويف لتجهيز المسارح والأنظمة الصوتية',
      tagline: 'Leading Concert Audio, Intelligent Lighting & High-End Stage Technology in Egypt',
      taglineAr: 'رواد هندسة الصوت والإضاءة التفاعلية وتجهيز المسارح الكبرى في مصر والشرق الأوسط',
      bio: 'Specialized in turnkey AV production, Line Array concert acoustics, moving-head lighting, and modular staging for massive conferences and international expos since 2018.',
      bioAr: 'شركة متخصصة في الإنتاج المتكامل لأنظمة الصوت والضوء والمسارح الاحترافية. نفذنا أكثر من 240 فعالية كبرى ومؤتمراً دولياً في مصر والشرق الأوسط بأحدث معدات L-Acoustics و Robe Lighting.',
      logoUrl: 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=200&auto=format&fit=crop&q=80',
      coverUrl: 'https://images.unsplash.com/photo-1516450360452-9312f5e86fc7?w=1600&auto=format&fit=crop&q=80',
      categories: const ['Sound & Acoustics', 'Stage Lighting', 'LED Screens', 'Stage Construction'],
      categoriesAr: const ['هندسة الصوتيات', 'الإضاءة المسرحية', 'شاشات العرض LED', 'بناء وتجهيز المسارح'],
      cities: const ['Cairo', 'Giza', 'Alexandria', 'Sharm El Sheikh', 'Hurghada'],
      address: 'Building 14, Technology Park, New Cairo, Egypt',
      addressAr: 'مبنى 14، الواحة التكنولوجية، القاهرة الجديدة، مصر',
      phone: '+20 102 345 6789',
      email: 'business@soundwave-pro.eg',
      website: 'https://soundwave-pro.eg',
      establishedYear: 2018,
      crNumber: '109847291',
      taxNumber: '482-910-385',
      kycSubmittedAt: DateTime.utc(2026, 1, 15, 10, 30),
      kycReviewedAt: DateTime.utc(2026, 1, 16, 14, 20),
      averageRating: 4.9,
      totalReviews: 38,
      completedOrders: 42,
      activeOrders: 2,
      totalEarnings: 1850000,
      responseRate: 98,
      onTimeRate: 99,
      gallery: const [
        GalleryItem(
            id: 'gal_1',
            title: 'Main Stage Audio Rig - Cairo Tech Summit',
            titleAr: 'تجهيز المنصة الرئيسية - قمة القاهرة للتقنية',
            imageUrl: 'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=800&auto=format&fit=crop&q=80',
            category: 'Sound & Acoustics'),
        GalleryItem(
            id: 'gal_2',
            title: 'Intelligent Beam Lighting - Alexandria Expo',
            titleAr: 'شبكة الإضاءة المتحركة - معرض الإسكندرية الدولي',
            imageUrl: 'https://images.unsplash.com/photo-1508700115892-45ecd05ae2ad?w=800&auto=format&fit=crop&q=80',
            category: 'Stage Lighting'),
        GalleryItem(
            id: 'gal_3',
            title: 'P2.6 LED Curved Screen 24x6m',
            titleAr: 'شاشة عرض ليد منحنية 24×6 متر بدقة فائقة',
            imageUrl: 'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?w=800&auto=format&fit=crop&q=80',
            category: 'LED Screens'),
        GalleryItem(
            id: 'gal_4',
            title: 'Aluminum Pro Stage Truss 18x12m',
            titleAr: 'هيكل ترَس ومسرح ألومنيوم معتمد 18×12 متر',
            imageUrl: 'https://images.unsplash.com/photo-1464366400600-7168b8af9bc3?w=800&auto=format&fit=crop&q=80',
            category: 'Stage Construction'),
      ],
    );
    vendorStatsExtra[MockStore.vendorId] = (winRate: 75, responseRate: 98, onTimeRate: 99, deliveredProjects: 42, totalEarnings: 1850000, reviewsCount: 38);
    // The four bars of VendorReviewsView.tsx.
    vendorScores[MockStore.vendorId] = const ReviewScores(quality: 5.0, punctuality: 4.9, communication: 5.0, value: 4.8);
    payoutSettings[MockStore.vendorId] = const VendorPayoutSettings(
      bankName: 'Commercial International Bank (CIB)',
      accountHolderName: 'Pharos Audio & Lighting S.A.E',
      iban: 'EG420010000400000109847291001',
      swiftCode: 'CIBEGCAXXX',
      instapayHandle: 'soundwave@instapay',
      walletNumber: '+20 102 345 6789',
    );
  }

  void _seedRfqsAndOrders() {
    DateTime ago(int days) => DateTime.now().subtract(Duration(days: days));
    final summit = events['1']!;
    Quotation q(String id, String rfqId, String vendorId, int price, int days, String scope, String terms, int daysAgo,
            {QuotationStatus status = QuotationStatus.pending, List<QuoteItem>? items, double? match, int validDays = 14, int? deposit, String? note}) =>
        Quotation(
          id: id,
          rfqId: rfqId,
          vendorId: vendorId,
          vendorName: vendorName(vendorId),
          items: items ?? [QuoteItem(name: scope.split(',').first, quantity: 1, unitPrice: price)],
          total: price,
          validUntil: MockStore.inDays(validDays, 23),
          terms: terms,
          scope: scope,
          durationDays: days,
          status: status,
          submittedAt: ago(daysAgo),
          matchScore: match,
          vendorRating: vendorRating[vendorId],
          depositPercent: deposit,
          organizerNote: note,
        );

    // INITIAL_ORGANIZER_RFQS + INITIAL_QUOTATIONS_COMPARISON (organizerData.ts).
    rfqs.addAll([
      Rfq(
        id: 'rfq-201',
        code: 'RFQ-2026-0042',
        eventId: '1',
        eventTitle: summit.title,
        organizerName: 'Nile Horizon Events',
        eventDate: summit.startsAt,
        service: 'Sound & Audio',
        budget: 50000,
        requirements: 'Line Array PA System (1000 pax) × 2 sets: main hall coverage, 6 wireless microphones.\n'
            'Digital Sound Console & Sound Engineer × 1: 32-channel, 2 full event days.',
        items: const [
          RfqItem(name: 'Line Array PA Sound System (1000 pax)', quantity: 2, unit: 'Sets', specs: 'Main hall coverage, 6 wireless microphones'),
          RfqItem(name: 'Digital Sound Console & Sound Engineer', quantity: 1, unit: 'Setup', specs: '32-channel, 2 full event days'),
        ],
        state: RfqState.quoted,
        deadline: MockStore.inDays(6, 23),
        invitedVendorIds: const [MockStore.vendorId, 'ven-2', 'ven-3'],
        createdAt: ago(10),
        quotations: [
          q('quote-401', 'rfq-201', MockStore.vendorId, 42000, 1,
              'JBL VTX Line array system with dual subwoofers, 6x Shure Axient wireless mics, Allen & Heath dLive console, and senior audio engineer on-site.',
              '40% advance upon contract signing, 60% upon successful rehearsal & sound check.', 3,
              match: .96,
              items: const [
                QuoteItem(name: 'JBL VTX line array with dual subwoofers', quantity: 2, unitPrice: 15000),
                QuoteItem(name: 'Shure Axient wireless mics', quantity: 6, unitPrice: 1000),
                QuoteItem(name: 'dLive console + senior audio engineer (2 days)', quantity: 1, unitPrice: 6000),
              ]),
          q('quote-402', 'rfq-201', 'ven-2', 46500, 2,
              'd&b audiotechnik line array setup, 8 wireless mics, redundant power supply, 2 sound technicians.', '50% advance, 50% on completion.', 2,
              match: .92),
          q('quote-403', 'rfq-201', 'ven-3', 38000, 1, 'RCF active line array towers, 4 wireless mics, digital mixer, audio technician.',
              '30% advance, 70% after event.', 1,
              match: .84),
        ],
      ),
      Rfq(
        id: 'rfq-202',
        code: 'RFQ-2026-0048',
        eventId: '1',
        eventTitle: summit.title,
        organizerName: 'Nile Horizon Events',
        eventDate: summit.startsAt,
        service: 'Visual & LED Screens',
        budget: 65000,
        requirements: 'P2.6 LED Curved Wall (6m x 3.5m): indoor high-refresh rate, video processor.\nComfort Monitors for Speakers × 2: 55-inch on-stage confidence screens.',
        items: const [
          RfqItem(name: 'P2.6 LED Curved Wall (6m x 3.5m)', quantity: 1, unit: 'Screen', specs: 'Indoor high-refresh rate, video processor'),
          RfqItem(name: 'Comfort Monitors for Speakers', quantity: 2, unit: 'Monitors', specs: '55-inch on-stage confidence screens'),
        ],
        state: RfqState.quoted,
        deadline: MockStore.inDays(9, 23),
        invitedVendorIds: const ['ven-4', 'ven-2'],
        createdAt: ago(6),
        quotations: [
          q('quote-404', 'rfq-202', 'ven-4', 58000, 1,
              'P2.6 Novastar video-wall 6m x 3.5m, Novastar VX1000 4K controller, 2x 55" stage monitors, backup modules.', '50% advance, 50% on test day.', 1,
              match: .97),
        ],
      ),
      Rfq(
        id: 'rfq-203',
        code: 'RFQ-2026-0051',
        eventId: '3',
        eventTitle: events['3']!.title,
        organizerName: 'Nile Horizon Events',
        eventDate: events['3']!.startsAt,
        service: 'Photography & Live Stream',
        budget: 25000,
        requirements: '4K Multi-camera Live Stream to YouTube: 3-camera setup with graphic overlays.',
        items: const [RfqItem(name: '4K Multi-camera Live Stream to YouTube', quantity: 1, unit: 'Production', specs: '3-camera setup with graphic overlays')],
        state: RfqState.open,
        deadline: MockStore.inDays(4, 23),
        createdAt: ago(2),
      ),
      // INITIAL_VENDOR_RFQS + INITIAL_VENDOR_QUOTATIONS (vendorData.ts): the
      // demo vendor's inbox, from organizers without a demo account. The
      // website lists quot_2 for rfq_101 while showing rfq_101 as NEW; here
      // the quotation counts.
      Rfq(
        id: 'rfq_101',
        code: 'RFQ-2026-0042-B',
        eventTitle: 'Cairo Tech Summit 2026: AI & Cloud Revolution',
        organizerName: 'Innovate Egypt Org',
        eventDate: MockStore.inDays(14, 9),
        service: 'Sound & Audio',
        budget: 240000,
        requirements: 'Looking for a turnkey AV supplier for 3 main stages: Main Keynote Stage (2,500 seats), Workshop Stage A (500 seats), and Expo pitch stage.\n'
            '• Main stage: 18x5m Curved LED screen with backup processors\n'
            '• Line-array sound rig with 8 wireless handhelds and 4 lavaliers\n'
            '• Broadcast-quality stage lighting for 4K video recording\n'
            '• Onsite standby crew for 3 continuous conference days',
        state: RfqState.open,
        deadline: MockStore.inDays(3, 23),
        invitedVendorIds: const [MockStore.vendorId],
        matchScore: .96,
        matchReasons: const [
          'Top-tier audio equipment matches 2,500 expected attendance',
          'Vendor possesses active P2.6 LED screen catalog required in specs',
          'Previous 5-star performance at Cairo International Center',
          'Located within 25km radius of EIEC venue',
        ],
        city: 'Cairo',
        expectedAttendees: 2500,
        organizerEmail: 'organizer@innovate-egypt.com',
        organizerPhone: '+20 100 111 2233',
        createdAt: ago(12),
        quotations: [
          q('quot_2', 'rfq_101', MockStore.vendorId, 225000, 3,
              'Complete turnkey package for 3 stages: 18x5m curved LED screen, full concert audio, and 40 intelligent beam/wash fixtures.',
              '50% upon contract signing, 30% upon setup readiness, 20% following completion report.', 12,
              validDays: 3,
              deposit: 50,
              items: const [
                QuoteItem(name: 'UHD Curved P2.6 LED Screen 90 sqm', quantity: 1, unitPrice: 110000),
                QuoteItem(name: 'Main Keynote Audio Rig + Workshop Systems', quantity: 1, unitPrice: 70000),
                QuoteItem(name: 'Intelligent Stage Lighting Package', quantity: 1, unitPrice: 45000),
              ]),
        ],
      ),
      Rfq(
        id: 'rfq_102',
        code: 'RFQ-2026-0038',
        eventTitle: 'Alexandria Startup Carnival 2026',
        organizerName: 'Delta Venture Hub',
        eventDate: MockStore.inDays(21, 10),
        service: 'Stage & Lighting',
        budget: 160000,
        requirements: 'Outdoor beachfront stage setup for pitch competitions and evening networking concerts for 1,200 attendees.\n'
            '• Modular outdoor covered stage 12x8 meters\n'
            '• Outdoor weather-proof sound reinforcement\n'
            '• Emergency power generator tie-in support',
        state: RfqState.awarded,
        deadline: MockStore.inDays(-6, 18),
        invitedVendorIds: const [MockStore.vendorId],
        matchScore: .92,
        matchReasons: const [
          'Vendor regularly operates in Alexandria coastal venues',
          'Engineered stage structures comply with seaside weather standards',
          'Competitive price range within the organizer allocated budget',
        ],
        city: 'Alexandria',
        expectedAttendees: 1200,
        organizerEmail: 'events@deltaventures.eg',
        createdAt: ago(20),
        quotations: [
          q('quot_1', 'rfq_102', MockStore.vendorId, 148000, 2,
              'Comprehensive outdoor stage structure with certified trusses and line-array audio package including 4 on-site audio technicians.',
              '40% advance deposit upon contract signing, 40% on setup day, 20% post-event clearance. Cancellation fee 15% if cancelled within 14 days.', 13,
              status: QuotationStatus.accepted,
              deposit: 40,
              note: 'Awarded! Best technical proposal with complete safety certifications.',
              items: const [
                QuoteItem(name: 'Modular Covered Aluminum Stage (12x8m)', quantity: 1, unitPrice: 65000),
                QuoteItem(name: 'Outdoor Weather-proof Line Array Audio', quantity: 1, unitPrice: 55000),
                QuoteItem(name: 'Logistics, Transport & Crew Allowance (Alex)', quantity: 1, unitPrice: 28000),
              ]),
        ],
      ),
      Rfq(
        id: 'rfq_103',
        code: 'RFQ-2026-0031',
        eventTitle: 'Egypt Healthcare & Pharma Expo',
        organizerName: 'MedEvent Global',
        eventDate: MockStore.inDays(40, 8),
        service: 'Visual & LED Screens',
        budget: 195000,
        requirements: 'Medical symposium stage require ultra high definition presentations for scientific research reveals and surgical videos.\n'
            '• Main screen 14x4m UHD LED\n'
            '• 2 comfort monitors for lecturers\n'
            '• Warm white keynote illumination',
        state: RfqState.open,
        deadline: MockStore.inDays(4, 20),
        invitedVendorIds: const [MockStore.vendorId],
        matchScore: .89,
        matchReasons: const [
          'High-resolution P2.6 screens match medical imaging presentation needs',
          'Certified indoor lighting fixtures avoid camera flicker',
        ],
        city: 'Cairo',
        expectedAttendees: 1800,
        organizerEmail: 'procurement@medevent.org',
        createdAt: ago(8),
      ),
    ]);

    OrderMilestone m(String id, String title, String titleAr, bool done, int dueInDays) =>
        OrderMilestone(id: id, title: title, titleAr: titleAr, completed: done, dueDate: MockStore.inDays(dueInDays, 18));
    ServiceOrder order({
      required String id,
      required String code,
      required String rfqId,
      required String quotationId,
      required String eventId,
      required String eventTitle,
      required DateTime eventDate,
      required String service,
      required String organizer,
      required String vendorId,
      required int total,
      required List<ServiceOrderStatus> path,
      required int createdDaysAgo,
      List<QuoteItem> items = const [],
      String terms = '',
      List<OrderMilestone> milestones = const [],
      int paid = 0,
    }) {
      var o = ServiceOrder(
        id: id,
        code: code,
        quotationId: quotationId,
        rfqId: rfqId,
        rfqCode: rfqs.where((r) => r.id == rfqId).map((r) => r.code).firstOrNull ?? rfqId,
        eventId: eventId,
        eventTitle: eventTitle,
        eventDate: eventDate,
        service: service,
        organizerName: organizer,
        vendorId: vendorId,
        vendorName: vendorName(vendorId),
        items: items,
        total: total,
        terms: terms,
        status: ServiceOrderStatus.pending,
        createdAt: ago(createdDaysAgo),
        history: [ServiceOrderEvent(status: ServiceOrderStatus.pending, at: ago(createdDaysAgo))],
        milestones: milestones,
        progressPercent: milestones.isEmpty ? 0 : (100 * milestones.where((x) => x.completed).length / milestones.length).round(),
        paidAmount: paid,
      );
      var day = createdDaysAgo;
      for (final s in path) {
        day = day > 1 ? day - 1 : day;
        o = o.withStatus(s, at: ago(day));
      }
      return o;
    }

    final rfq102 = rfqs.firstWhere((r) => r.id == 'rfq_102');
    serviceOrders.addAll([
      // INITIAL_VENDOR_ORDERS (vendorData.ts).
      order(
        id: 'ord_201',
        code: 'SO-2026-089',
        rfqId: 'rfq_102',
        quotationId: 'quot_1',
        eventId: '',
        eventTitle: rfq102.eventTitle,
        eventDate: rfq102.eventDate,
        service: rfq102.service,
        organizer: 'Delta Venture Hub',
        vendorId: MockStore.vendorId,
        total: 148000,
        paid: 59200,
        items: rfq102.quotations.first.items,
        terms: rfq102.quotations.first.terms,
        path: const [ServiceOrderStatus.accepted, ServiceOrderStatus.inProgress],
        createdDaysAgo: 13,
        milestones: [
          m('m1', 'Equipment Inspection & Loading', 'فحص المعدات وتجهيز الشحنات بالمخزن الرئيسي', true, 18),
          m('m2', 'On-site Arrival & Truss Rigging', 'الوصول لموقع الفعالية وتركيب هيكل المسرح والترَس', true, 19),
          m('m3', 'Audio System Tuning & Acoustic Test', 'معايرة النظام الصوتي واختبار العواكس والميكروفونات', true, 20),
          m('m4', 'Full Dress Rehearsal & Live Soundcheck', 'البروفة العامة واختبارات الصوت مع المتحدثين', false, 20),
          m('m5', 'Live Event Execution & Teardown Handover', 'التشغيل الحي للفعالية والفك والتسليم النهائي', false, 21),
        ],
      ),
      order(
        id: 'ord_202',
        code: 'SO-2026-074',
        rfqId: 'rfq_099',
        quotationId: 'quot_prev',
        eventId: '',
        eventTitle: 'Cairo Design Week & Architecture Forum',
        eventDate: MockStore.inDays(-26, 9),
        service: 'Stage & Lighting',
        organizer: 'Design Egypt Foundation',
        vendorId: MockStore.vendorId,
        total: 95000,
        paid: 95000,
        path: const [ServiceOrderStatus.accepted, ServiceOrderStatus.inProgress, ServiceOrderStatus.completed],
        createdDaysAgo: 37,
        milestones: [
          m('m1', 'Lighting Design Plan', 'مخطط الإضاءة المعمارية', true, -29),
          m('m2', 'Installation & DMX Programming', 'التركيب والبرمجة', true, -27),
          m('m3', 'Final Handover Sign-off', 'التسليم والاعتماد النهائي', true, -26),
        ],
      ),
      // INITIAL_ORGANIZER_ORDERS (organizerData.ts).
      order(
        id: 'ord-101',
        code: 'ORD-2026-0089',
        rfqId: 'rfq-prev-1',
        quotationId: 'quote-prev-1',
        eventId: '1',
        eventTitle: summit.title,
        eventDate: summit.startsAt,
        service: 'Stage & Lighting',
        organizer: 'Nile Horizon Events',
        vendorId: MockStore.vendorId,
        total: 34000,
        path: const [ServiceOrderStatus.accepted, ServiceOrderStatus.inProgress],
        createdDaysAgo: 24,
        milestones: [
          m('m1', 'Contract Award & Advance Payment', 'ترسية العقد وسداد الدفعة المقدمة', true, -24),
          m('m2', 'Site Inspection at CICC', 'المعاينة الميدانية لمركز المؤتمرات', true, -10),
          m('m3', 'Equipment Warehouse Prep & Soundcheck', 'تجهيز واختبار المعدات بالمخازن', false, 12),
          m('m4', 'On-Site Setup & Live Execution', 'التركيب الميداني والتشغيل الحي', false, 14),
          m('m5', 'Tear Down & Final Sign-off', 'الفك وتسليم الموقع النهائي', false, 16),
        ],
      ),
      order(
        id: 'ord-102',
        code: 'ORD-2026-0064',
        rfqId: 'rfq-prev-2',
        quotationId: 'quote-prev-2',
        eventId: '1',
        eventTitle: summit.title,
        eventDate: summit.startsAt,
        service: 'Badges & Gate Registration',
        organizer: 'Nile Horizon Events',
        vendorId: 'ven-5',
        total: 14500,
        paid: 14500,
        path: const [ServiceOrderStatus.accepted, ServiceOrderStatus.inProgress, ServiceOrderStatus.completed],
        createdDaysAgo: 40,
        milestones: [
          m('m1', 'Artwork & Template Approval', 'اعتماد تصميم وهوية البطاقات', true, -38),
          m('m2', 'Thermal Testing with QR Scanners', 'اختبار القراءة الحرارية مع قارئات الباركود', true, -30),
          m('m3', '1,000 Badges Printed & Boxed', 'طباعة وتعبئة 1,000 بطاقة مع الشرائط', true, -22),
        ],
      ),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  void _seedReviews() {
    DateTime ago(int days) => DateTime.now().subtract(Duration(days: days));
    Review vendor(String id, double rating, String org, String event, String comment, int daysAgo,
            {required double quality, double? punctuality, required double communication, required double value, String? reply}) =>
        Review(
          id: id,
          kind: ReviewKind.vendor,
          rating: rating.round(),
          comment: comment,
          reviewerName: org,
          createdAt: ago(daysAgo),
          vendorId: MockStore.vendorId,
          eventTitle: event,
          qualityScore: quality,
          punctualityScore: punctuality,
          communicationScore: communication,
          valueScore: value,
          reply: reply,
        );
    // INITIAL_VENDOR_REVIEWS (vendorData.ts).
    reviews.addAll([
      vendor('rev_1', 5, 'Design Egypt Foundation', 'Cairo Design Week & Architecture Forum',
          'Exceptional professionalism from the SoundWave team. The ambient lighting transformed the historical building courtyard, and sound clarity during keynotes was crisp and zero-feedback.',
          25,
          quality: 5, punctuality: 5, communication: 5, value: 4.8, reply: 'Thank you Dr. Karim! It was a true pleasure engineering the ambiance for Cairo Design Week.'),
      vendor('rev_2', 4.9, 'FinTech Leaders MENA', 'Annual Egyptian Banking & FinTech Summit',
          'Flawless LED screen wall integration and prompt response during sudden agenda schedule changes. Highly recommended for corporate expos.', 44,
          quality: 5, punctuality: 4.8, communication: 5, value: 4.9),
      vendor('rev_3', 4.8, 'Nile Sports Federation', 'Nile Marathon Awards Ceremony',
          'Very punctual on setup delivery. The outdoor stage resisted high river winds without any issues.', 68,
          quality: 4.8, punctuality: 5, communication: 4.7, value: 4.9),
    ]);
    // ord-102 is `reviewed: true` on the website (no text given).
    final i = serviceOrders.indexWhere((o) => o.id == 'ord-102');
    final o = serviceOrders[i];
    final r = Review(
        id: 'rev_ord102', kind: ReviewKind.vendor, rating: 5, comment: '', reviewerName: o.organizerName, createdAt: ago(20),
        eventId: o.eventId, eventTitle: o.eventTitle, vendorId: o.vendorId, serviceOrderId: o.id);
    reviews.add(r);
    serviceOrders[i] = o.withReview(r);
  }

  /// INITIAL_ADMIN_CATEGORIES, INITIAL_ADMIN_BROADCASTS and
  /// INITIAL_ADMIN_SETTINGS (adminData.ts).
  void _seedPlatform() {
    PlatformCategory ev(int n, String name, String ar, String slug, String icon, String color, int count) => PlatformCategory(
        id: 'CAT-EV-$n', name: name, nameAr: ar, kind: CategoryKind.event, slug: slug, icon: icon, color: color, count: count, active: true);
    PlatformCategory srv(int n, String name, String ar, String slug, String icon, String color, int count) => PlatformCategory(
        id: 'CAT-SRV-$n', name: name, nameAr: ar, kind: CategoryKind.service, slug: slug, icon: icon, color: color, count: count, active: true);
    categories.addAll([
      ev(1, 'Technology', 'التكنولوجيا والذكاء الاصطناعي', 'technology', 'Cpu', '#2563EB', 42),
      ev(2, 'Business & Entrepreneurship', 'ريادة الأعمال والمالية', 'business', 'Briefcase', '#0F172A', 28),
      ev(3, 'Music & Entertainment', 'الموسيقى والترفيه', 'music', 'Music', '#7C3AED', 24),
      ev(4, 'Design & Creativity', 'التصميم والفنون الإبداعية', 'design', 'Palette', '#DB2777', 19),
      ev(5, 'Education & Training', 'التعليم والتدريب التخصصي', 'education', 'GraduationCap', '#EA580C', 17),
      ev(6, 'Health & Wellness', 'الصحة والرياضة', 'health', 'Heart', '#059669', 11),
      srv(1, 'Sound & Audio Engineering', 'هندسة الصوتيات والمؤثرات', 'sound-audio', 'Volume2', '#2563EB', 18),
      srv(2, 'Lighting & Stage Trussing', 'الإضاءة والمسارح المعدنية', 'lighting-truss', 'Sun', '#D97706', 14),
      srv(3, 'LED Video Walls & AV', 'شاشات العرض والـ AV', 'led-screens', 'Monitor', '#4F46E5', 12),
      srv(4, 'Stage Fabrication & Booths', 'تصنيع المسارح وأجنحة المعارض', 'booth-fabrication', 'Layers', '#0D9488', 9),
      srv(5, 'Event Security & Logistics', 'إدارة الحشود والأمن الخاص', 'security-logistics', 'ShieldCheck', '#DC2626', 8),
      srv(6, 'Hospitality & Catering', 'الضيافة والتموين الفاخر', 'catering', 'Coffee', '#9333EA', 15),
    ]);
    broadcasts.addAll([
      Broadcast(
        id: 'BRD-01',
        title: 'Platform Maintenance Notice: Database Optimization',
        titleAr: 'تنويه صيانة نظام: تحسين أداء قواعد البيانات ومؤشرات التذاكر',
        body: 'Scheduled maintenance will take place Sunday 02:00 AM - 04:00 AM Cairo Time. Gate check-ins in offline fallback mode will remain functional.',
        bodyAr: 'سيتم إجراء صيانة مجدولة يوم الأحد القادم من الساعة 2:00 إلى 4:00 صباحاً. ماسحات البوابات ستعمل كالمعتاد بدون تأثر.',
        audience: BroadcastAudience.all,
        priority: BroadcastPriority.normal,
        sentAt: DateTime.now().subtract(const Duration(days: 4)),
        sentBy: 'Super Admin',
        recipients: 8240,
        channels: const [BroadcastChannel.inApp, BroadcastChannel.email],
      ),
      Broadcast(
        id: 'BRD-02',
        title: 'Urgent: New Tax Invoice Regulations for B2B RFQs',
        titleAr: 'هام للشركات: تحديث متطلبات الفاتورة الإلكترونية لطلبات عروض الأسعار',
        body: 'All execution vendors must provide an electronic tax invoice for contracts exceeding EGP 50,000 as per Egyptian Tax Authority guidelines.',
        bodyAr: 'يجب على جميع شركات التنفيذ إرفاق رقم الفاتورة الإلكترونية الموحدة لجميع العقود التي تتجاوز قيمتها 50 ألف جنيه.',
        audience: BroadcastAudience.vendor,
        priority: BroadcastPriority.urgent,
        sentAt: DateTime.now().subtract(const Duration(days: 8)),
        sentBy: 'Compliance Dept',
        recipients: 46,
        channels: const [BroadcastChannel.inApp, BroadcastChannel.push],
      ),
    ]);
    settings = const PlatformSettings(aiApiKeyMasked: 'AIzaSy...DEMO_KEY_CONFIGURED');
  }

  void _seedAdmin() {
    DateTime ago(int days, [int hour = 10]) {
      final d = DateTime.now().subtract(Duration(days: days));
      return DateTime(d.year, d.month, d.day, hour);
    }

    // INITIAL_MODERATION_EVENTS (adminData.ts).
    eventReviews.addAll([
      EventReview(
        id: '901',
        title: 'Fintech Revolution Cairo 2026',
        organizerName: 'Fintech Forum Egypt',
        organizerEmail: 'salma@fintechforum.org',
        category: 'Business & Entrepreneurship',
        venue: 'Nile Ritz-Carlton, Cairo',
        city: 'Cairo',
        startsAt: MockStore.inDays(11, 9),
        endsAt: MockStore.inDays(13, 18),
        description: 'Premier event bringing together central bank officials, fintech innovators, digital banks, and VC leaders across the MENA region.',
        ticketTypes: 2,
        capacity: 600,
        speakers: 2,
        organizerVerified: true,
        submittedAt: ago(15, 9),
        status: 'PENDING_APPROVAL',
        tiers: const [TierAudit('Standard Pass', 650, 400), TierAudit('VIP Investor Pass', 1800, 200)],
        agenda: const [
          AgendaAudit('09:30 AM', 'Open Banking & Regulatory Sandbox in Egypt'),
          AgendaAudit('11:45 AM', 'AI-Driven Credit Scoring & Embedded Finance'),
          AgendaAudit('02:30 PM', 'MENA Fintech Unicorns: The Next Horizon'),
        ],
      ),
      EventReview(
        id: '902',
        title: 'Alexandria Cloud Expo 2026',
        organizerName: 'Alex Tech Network',
        organizerEmail: 'info@alextechnetwork.org',
        category: 'Technology',
        venue: 'Bibliotheca Alexandrina Conference Center',
        city: 'Alexandria',
        startsAt: MockStore.inDays(52, 10),
        endsAt: MockStore.inDays(53, 17),
        description: 'DevOps, multi-cloud architecture, serverless applications, and enterprise security deep-dive workshops.',
        ticketTypes: 2,
        capacity: 450,
        speakers: 0,
        organizerVerified: true,
        submittedAt: ago(14, 11),
        status: 'PENDING_APPROVAL',
        tiers: const [TierAudit('General Admission', 350, 350), TierAudit('Workshop Workshop Pass', 750, 100)],
        agenda: const [AgendaAudit('10:15 AM', 'Kubernetes at Scale: Zero Downtime Deployments')],
      ),
      EventReview(
        id: '903',
        title: 'Red Sea Electronic Beats Festival',
        organizerName: 'Pulse Entertainment Egypt',
        organizerEmail: 'pulse@egyptbeats.com',
        category: 'Music & Entertainment',
        venue: 'El Gouna Beachfront Arena',
        city: 'Hurghada',
        startsAt: MockStore.inDays(29, 18),
        endsAt: MockStore.inDays(31, 23),
        description: 'International DJ lineup, visual laser stage, and multi-day seaside festival experience.',
        ticketTypes: 2,
        capacity: 2500,
        speakers: 0,
        organizerVerified: true,
        submittedAt: ago(17, 18),
        status: 'APPROVED',
        tiers: const [TierAudit('3-Day Beach Pass', 1200, 2000), TierAudit('VIP Lounge Pass', 3500, 500)],
      ),
    ]);

    DisputeEntry entry(String id, String author, UserRole role, String message, DateTime at) =>
        DisputeEntry(id: id, author: author, role: role, message: message, at: at);
    // INITIAL_ADMIN_DISPUTES (adminData.ts).
    disputes.addAll([
      Dispute(
        id: 'DISP-2026-08',
        title: 'Sound equipment arrival delay of 3 hours',
        titleAr: 'تأخر وصول تجهيزات الصوت 3 ساعات عن الموعد المتفق عليه',
        type: DisputeType.rfq,
        status: DisputeStatus.open,
        priority: DisputePriority.high,
        complainant: const DisputeParty(name: 'Nile Horizon Events', role: UserRole.organizer, email: 'ops@techevents.eg'),
        respondent: const DisputeParty(name: 'SoundWave Pro Egypt', role: UserRole.vendor, email: 'tarek@soundwave.com.eg'),
        createdAt: ago(14, 18),
        updatedAt: ago(13, 10),
        description:
            'Vendor agreed in RFQ contract to deliver L-Acoustics line arrays by 07:00 AM on rehearsal day. Crew arrived at 10:30 AM causing delay to keynote sound checks.',
        resolutionNotes: 'Under review. Requested vendor GPS delivery log and organizer site coordinator report.',
        timeline: [
          entry('TL-1', 'Nile Horizon Events', UserRole.organizer, 'Filed complaint with attached rehearsal delay log. Demanding 15% SLA penalty credit.', ago(14, 18)),
          entry('TL-2', 'SoundWave Pro Egypt', UserRole.vendor,
              'Ring road highway accident blocked equipment trailer. Notice was sent at 06:15 AM via WhatsApp. Extra technicians were deployed immediately.',
              ago(13, 9)),
        ],
      ),
      Dispute(
        id: 'DISP-2026-09',
        title: 'Refund dispute on postponed design workshop',
        titleAr: 'طلب استرداد تذكرة لورشة تصميم تم تأجيل موعدها',
        type: DisputeType.refund,
        status: DisputeStatus.inProgress,
        priority: DisputePriority.medium,
        complainant: const DisputeParty(name: 'Ahmed Hassan', role: UserRole.attendee, email: 'ahmed.hassan@gmail.com'),
        respondent: const DisputeParty(name: 'Cairo Design Studio', role: UserRole.organizer, email: 'events@cairodesign.org'),
        createdAt: ago(16, 14),
        updatedAt: ago(15, 11),
        description: 'The workshop was postponed by two weeks and the attendee cannot attend the new date. The organizer offered a voucher instead of a refund.',
        timeline: [
          entry('TL-3', 'Ahmed Hassan', UserRole.attendee, 'I cannot attend the new date and I want my money back, not a voucher.', ago(16, 14)),
        ],
      ),
      Dispute(
        id: 'DISP-2026-07',
        title: 'Badge printing printer malfunction at Gate B',
        titleAr: 'عطل طابعة البطاقات عند البوابة B',
        type: DisputeType.event,
        status: DisputeStatus.resolved,
        priority: DisputePriority.low,
        complainant: const DisputeParty(name: 'Giza Marathon Expo', role: UserRole.organizer, email: 'marathon@gizaevents.eg'),
        respondent: const DisputeParty(name: 'FastBadge Systems', role: UserRole.vendor, email: 'support@fastbadge.eg'),
        createdAt: ago(25, 8),
        updatedAt: ago(24, 16),
        description: 'One of three thermal printers stopped at Gate B for 40 minutes; the queue was moved to Gates A and C.',
        resolutionNotes: 'Vendor credited 10% of the badge order. Both parties accepted.',
        timeline: [
          entry('TL-4', 'Platform Admin', UserRole.superAdmin, 'Vendor credited 10% of the badge order. Both parties accepted.', ago(24, 16)),
        ],
      ),
    ]);
  }

  void _seedNotifications() {
    DateTime ago(Duration d) => DateTime.now().subtract(d);
    final summit = events['1']!, ux = events['2']!, ai = events['3']!;
    // INITIAL_NOTIFICATIONS (data.ts): the attendee's three.
    notify(MockStore.attendeeId, NotificationType.eventReminder,
        {'eventId': ux.id, 'eventTitle': ux.title, 'startsAt': ux.startsAt.toIso8601String()},
        at: ago(const Duration(days: 1)), read: true);
    notify(MockStore.attendeeId, NotificationType.aiMatch, {'eventId': ai.id, 'eventTitle': ai.title, 'matchScore': ai.matchScore},
        at: ago(const Duration(hours: 2)));
    notify(MockStore.attendeeId, NotificationType.bookingConfirmed,
        {'eventId': summit.id, 'eventTitle': summit.title, 'bookingId': 'BK-2026-01942', 'count': 3},
        at: ago(const Duration(minutes: 10)));
  }
}
