import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:flutter/material.dart";

class _PolicySection {
  const _PolicySection({required this.title, required this.points});

  final String title;
  final List<String> points;
}

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const String _lastUpdated = "3 مارس 2026";

  static const List<_PolicySection> _sections = [
    _PolicySection(
      title: "1) مقدمة",
      points: [
        "نحن في تطبيق BIS HUB نحترم خصوصيتك ونلتزم بحماية بياناتك الشخصية.",
        "تنطبق هذه السياسة على استخدامك للتطبيق عبر الهاتف أو الويب.",
      ],
    ),
    _PolicySection(
      title: "2) البيانات التي نجمعها",
      points: [
        "بيانات التسجيل: اسم المستخدم، الاسم، الكلية، كلمة المرور.",
        "بيانات اختيارية: البريد الإلكتروني، رقم الهاتف، الصورة الشخصية.",
        "بيانات الاستخدام: التفاعل مع المواد الدراسية، الملاحظات، المنتدى، الإشعارات، والمساعد الدراسي.",
      ],
    ),
    _PolicySection(
      title: "3) لماذا نستخدم هذه البيانات",
      points: [
        "إنشاء الحساب وتسجيل الدخول والتحقق من هوية المستخدم داخل النظام.",
        "تقديم خدمات الطلاب مثل المواد الدراسية والملاحظات والمنتدى والإشعارات.",
        "تحسين جودة الخدمة وتجربة الاستخدام وحل المشاكل الفنية.",
      ],
    ),
    _PolicySection(
      title: "4) التخزين والحماية",
      points: [
        "يتم إرسال البيانات عبر واجهات API مخصصة للتطبيق.",
        "قد يتم حفظ بعض البيانات محليا على جهازك لتحسين الأداء والسرعة.",
        "نطبق إجراءات تقنية مناسبة للحد من الوصول غير المصرح به.",
      ],
    ),
    _PolicySection(
      title: "5) مشاركة البيانات",
      points: [
        "لا نقوم ببيع بياناتك الشخصية لأي طرف ثالث.",
        "قد تتم مشاركة البيانات فقط مع خدمات البنية التحتية اللازمة لتشغيل التطبيق.",
      ],
    ),
    _PolicySection(
      title: "6) حقوقك",
      points: [
        "يمكنك تعديل بيانات حسابك من داخل التطبيق عند توفر الخيار.",
        "يمكنك طلب تحديث أو حذف حسابك عبر التواصل مع إدارة التطبيق.",
      ],
    ),
    _PolicySection(
      title: "7) تحديثات السياسة",
      points: [
        "قد نقوم بتحديث هذه السياسة من وقت لآخر بما يتوافق مع تطوير الخدمة.",
        "استمرارك في استخدام التطبيق بعد أي تحديث يعني موافقتك على النسخة الأحدث.",
      ],
    ),
    _PolicySection(
      title: "8) التواصل",
      points: [
        "لأي استفسار بخصوص الخصوصية يمكنك التواصل مع إدارة BIS HUB عبر:",
        "ywsfsfar84@gmail.com",
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("سياسة الخصوصية"),
          backgroundColor: Colors.transparent,
        ),
        body: Stack(
          children: [
            const AuroraBackground(),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 26 : 12)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "آخر تحديث: $_lastUpdated",
                        style: TextStyle(
                          color: Colors.white.withAlpha(180),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ..._sections.map(
                        (section) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                section.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...section.points.map(
                                (point) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    "• $point",
                                    style: TextStyle(
                                      color: Colors.white.withAlpha(220),
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
