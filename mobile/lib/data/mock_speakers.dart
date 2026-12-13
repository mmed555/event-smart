// Generated from the website's mock speakers (frontend/src/mock/data.ts).
part of 'mock_repositories.dart';

/// The three speakers of Tech Summit Cairo 2026, as on the website. Upcoming
/// appearances use the dates of the app's own (relative) events.
List<Speaker> seedSpeakers() => [
      Speaker(
        id: 'sp-1',
        name: 'Eng. Karim Farouk',
        nameAr: 'م. كريم فاروق',
        role: 'Head of Applied AI',
        roleAr: 'رئيس قسم الذكاء الاصطناعي التطبيقي',
        company: 'Fawry Fintech',
        companyAr: 'فوري للمدفوعات الإلكترونية',
        photoUrl:
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=400&q=80?auto=format&fit=crop&w=400&q=80',
        bio:
            'AI architect and engineering leader with 14+ years building high-throughput machine learning infrastructure and fraud detection systems in fintech across the MENA region. Former ML Tech Lead at Vodafone and keynote speaker at international tech summits.',
        bioAr:
            'مهندس وقائد تقني يتمتع بخبرة تتجاوز 14 عاماً في بناء البنية التحتية لتعلم الآلة ونظم كشف الاحتيال الذكية في التكنولوجيا المالية عبر منطقة الشرق الأوسط وشمال إفريقيا. قاد سابقاً فرق تعلم الآلة في فودافون ومتحدث دائم في المؤتمرات التقنية.',
        linkedinUrl: 'https://linkedin.com/in/karim-farouk-ai',
        twitterUrl: 'https://twitter.com/karim_farouk',
        website: 'https://karimfarouk.dev',
        email: 'karim.farouk@fawry.com',
        expertise: ['Applied AI', 'Fintech Infrastructure', 'LLMs & RAG', 'Fraud Detection', 'MLOps'],
        pastEvents: [
          const SpeakerAppearance(
              id: '101',
              title: 'MENA AI Summit 2025',
              titleAr: 'قمة الذكاء الاصطناعي للشرق الأوسط 2025',
              role: 'Keynote Speaker',
              roleAr: 'متحدث رئيسي',
              venue: 'Dubai World Trade Centre',
              dateLabel: 'Nov 18, 2025'),
          const SpeakerAppearance(
              id: '102',
              title: 'Fintech North Africa 2025',
              titleAr: 'ملتقى التكنولوجيا المالية لشمال إفريقيا 2025',
              role: 'Panelist',
              roleAr: 'متحدث في حلقة نقاش',
              venue: 'Nile Ritz-Carlton, Cairo',
              dateLabel: 'May 22, 2025'),
        ],
        upcomingEvents: [
          SpeakerAppearance(
              id: '1',
              title: 'Tech Summit Cairo 2026',
              titleAr: 'قمة القاهرة للتكنولوجيا 2026',
              role: 'Opening Keynote & Workshop Lead',
              roleAr: 'الكلمة الافتتاحية وقيادة ورشة العمل',
              venue: 'CICC, Cairo',
              date: MockStore.inDays(14, 9)),
          SpeakerAppearance(
              id: '3',
              title: 'Applied AI Workshop: LLMs in Production',
              titleAr: 'ورشة الذكاء الاصطناعي: تشغيل النماذج في بيئة الإنتاج',
              role: 'Workshop Mentor',
              roleAr: 'مدرب وموجه تقني',
              venue: 'Smart Village Innovation Lab',
              date: MockStore.inDays(7, 13)),
        ],
      ),
      Speaker(
        id: 'sp-2',
        name: 'Dr. Laila Mostafa',
        nameAr: 'د. ليلى مصطفى',
        role: 'Cloud Architect & CTO',
        roleAr: 'مهندسة حلول سحابية ورئيسة قطاع التكنولوجيا',
        company: 'Nile Cloud Services',
        companyAr: 'نايل للخدمات السحابية',
        photoUrl:
            'https://images.unsplash.com/photo-1580489944761-15a19d654956?auto=format&fit=crop&w=400&q=80?auto=format&fit=crop&w=400&q=80',
        bio:
            'Distinguished cloud architect specializing in distributed databases, multi-region sovereign cloud deployments, and zero-trust enterprise security architectures. PhD in Distributed Systems from Cairo University with multiple research papers published globally.',
        bioAr:
            'استشارية ومهندسة معماريات سحابية متخصصة في قواعد البيانات الموزعة، والنظم السحابية السيادية متعددة النطاقات، ومعماريات أمان المؤسسات (Zero-Trust). حاصلة على الدكتوراه في النظم الموزعة من جامعة القاهرة ولها العديد من الأوراق البحثية المنشورة عالمياً.',
        linkedinUrl: 'https://linkedin.com/in/dr-laila-mostafa',
        twitterUrl: 'https://twitter.com/laila_cloud',
        website: 'https://lailamostafa.tech',
        email: 'laila.m@nilecloud.io',
        expertise: ['Cloud Architecture', 'Distributed Systems', 'Kubernetes', 'Cybersecurity', 'High Availability'],
        pastEvents: [
          const SpeakerAppearance(
              id: '103',
              title: 'Cloud Native Cairo 2025',
              titleAr: 'مؤتمر كلاود نيتيف القاهرة 2025',
              role: 'Featured Speaker',
              roleAr: 'متحدث رئيسي',
              venue: 'The GrEEK Campus, Downtown',
              dateLabel: 'Sep 10, 2025'),
        ],
        upcomingEvents: [
          SpeakerAppearance(
              id: '1',
              title: 'Tech Summit Cairo 2026',
              titleAr: 'قمة القاهرة للتكنولوجيا 2026',
              role: 'Panel Discussion Lead',
              roleAr: 'إدارة الجلسة الحوارية السحابية',
              venue: 'CICC, Cairo',
              date: MockStore.inDays(14, 9)),
        ],
      ),
      Speaker(
        id: 'sp-3',
        name: 'Tarek Mansour',
        nameAr: 'طارق منصور',
        role: 'Managing Partner',
        roleAr: 'الشريك الإداري',
        company: 'Cairo Valley Ventures',
        companyAr: 'كايرو فالي فينتشرز',
        photoUrl:
            'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=400&q=80?auto=format&fit=crop&w=400&q=80',
        bio:
            'Early-stage tech investor and serial entrepreneur. Backed 35+ MENA startups in fintech, logistics, and AI. Former VP of Product at Careem and active advisor to Egyptian innovation accelerators.',
        bioAr:
            'مستثمر ورائد أعمال متسلسل في مجالات التكنولوجيا والشركات الناشئة في مراحلها المبكرة. استثمر في أكثر من 35 شركة ناشئة في الشرق الأوسط في مجالات التكنولوجيا المالية واللوجستيات والذكاء الاصطناعي. شغل سابقاً منصب نائب رئيس المنتجات في كريم ومستشار لمسرعات الأعمال المصرية.',
        linkedinUrl: 'https://linkedin.com/in/tarekmansour-vc',
        twitterUrl: 'https://twitter.com/tarekmansour_vc',
        website: 'https://cairovalley.vc',
        email: 'tarek@cairovalley.vc',
        expertise: ['Venture Capital', 'Startup Scaling', 'Fintech', 'Angel Syndicates', 'Board Governance'],
        pastEvents: [
          const SpeakerAppearance(
              id: '104',
              title: 'Egypt Venture Forum 2025',
              titleAr: 'منتدى الاستثمار الجريء المصري 2025',
              role: 'Keynote Speaker',
              roleAr: 'متحدث رئيسي',
              venue: 'Four Seasons Nile Plaza, Cairo',
              dateLabel: 'Oct 04, 2025'),
        ],
        upcomingEvents: [
          SpeakerAppearance(
              id: '1',
              title: 'Tech Summit Cairo 2026',
              titleAr: 'قمة القاهرة للتكنولوجيا 2026',
              role: 'Investor Panelist & Judge',
              roleAr: 'عضو لجنة تحكيم المستثمرين',
              venue: 'CICC, Cairo',
              date: MockStore.inDays(14, 9)),
          SpeakerAppearance(
              id: '4',
              title: 'Startup Pitch Night Alexandria',
              titleAr: 'ليلة عروض الشركات الناشئة بالإسكندرية',
              role: 'Lead Investor & Judge',
              roleAr: 'المستثمر الرئيسي ورئيس لجنة التحكيم',
              venue: 'Bibliotheca Alexandrina',
              date: MockStore.inDays(10, 18)),
        ],
      ),
    ];
