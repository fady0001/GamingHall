/// نسخ التطبيق (مستويات الترخيص). رقم النسخة موقَّع داخل ملف الترخيص، فلا يمكن
/// رفعه بتعديل الملف. التراخيص القديمة (بدون رقم نسخة) تُعامَل كنسخة كاملة.
enum LicenseTier {
  /// 1 — أساسية: تشغيل الصالة اليومي (أجهزة، فواتير بدون طباعة، قائمة المشتريات).
  basic(1, 'أساسية'),

  /// 2 — متوسطة: الأساسية + الحجوزات والمصاريف والتقارير والمخزون والمشتريات.
  standard(2, 'متوسطة'),

  /// 3 — كاملة: كل شيء، بما فيه طباعة الفاتورة والرقابة والأرشفة والنسخ التلقائي.
  full(3, 'كاملة');

  final int level;
  final String label;
  const LicenseTier(this.level, this.label);

  static LicenseTier? fromLevel(int level) {
    for (final t in LicenseTier.values) {
      if (t.level == level) return t;
    }
    return null;
  }
}

/// النسخة الفعّالة في هذه الجلسة. تُضبط مرة واحدة عند الإقلاع بعد التحقق من
/// الترخيص (انظر app.dart). القيمة الافتراضية هي الأضيق (الإغلاق عند الفشل).
class Edition {
  Edition._();

  static LicenseTier tier = LicenseTier.basic;

  static bool get _atLeastStandard => tier.level >= LicenseTier.standard.level;
  static bool get _isFull => tier == LicenseTier.full;

  // ── النسخة 2 فما فوق ──
  static bool get hasBookings => _atLeastStandard;
  static bool get hasReports => _atLeastStandard;
  static bool get hasExpenses => _atLeastStandard;
  static bool get hasInventory => _atLeastStandard; // المخزون + فواتير المشتريات

  // ── النسخة 3 فقط ──
  /// طباعة الفاتورة بكل خياراتها (طباعة، طابعة أخرى، PDF، طباعة تلقائية).
  static bool get canPrint => _isFull;

  /// الجرد اليومي + التعديل اليدوي للمخزون وسجله.
  static bool get hasStockControl => _isFull;
  static bool get hasExpenseLog => _isFull;
  static bool get hasMonthlyReport => _isFull;
  static bool get hasArchive => _isFull;
  static bool get hasAutoBackup => _isFull;
}
