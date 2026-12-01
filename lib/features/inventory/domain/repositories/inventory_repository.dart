import '../../../../core/domain/value_objects/money.dart';
import '../../../../core/domain/value_objects/page_result.dart';
import '../../../menu/domain/entities/menu_category.dart';
import '../entities/inventory_models.dart';

abstract class InventoryRepository {
  /// كل الأصناف الفعّالة (تُباع أو لا تُباع) مع كمياتها الحالية.
  Stream<List<StockRow>> watchStock();

  /// فواتير المشتريات (الأحدث أولًا) مع أسطرها ودفعاتها. [limit] = null: كلها.
  Stream<List<PurchaseInvoice>> watchPurchaseInvoices({int? limit});

  /// صفحة من فواتير المشتريات (الأحدث أولًا)، مع فلتر تاريخ اختياري. [from]
  /// و[to] يومان كاملان مشمولان (يكفي أحدهما).
  Stream<PageResult<PurchaseInvoice>> watchPurchaseInvoicesPage({
    required int page,
    required int pageSize,
    DateTime? from,
    DateTime? to,
  });

  /// ملخّص كل الفواتير: المتبقي للموردين وعدد غير المسدّدة وعدد فواتير اليوم.
  Stream<PurchaseSummary> watchPurchaseSummary();

  /// جرد يوم معيّن (yyyy-MM-dd).
  Stream<List<CountRecord>> watchCounts(String date);

  /// سجل التعديلات اليدوية على المخزون (الأحدث أولًا). [limit] = null: كلها.
  Stream<List<StockAdjustment>> watchAdjustments({int? limit});

  /// صفحة من سجل التعديلات اليدوية (الأحدث أولًا).
  Stream<PageResult<StockAdjustment>> watchAdjustmentsPage({
    required int page,
    required int pageSize,
  });

  /// ينشئ فاتورة مشتريات (id == null) أو يعدّل فاتورة موجودة. القطع تدخل
  /// المخزون، وتُحدَّث تكلفة القطعة. يعيد رقم الفاتورة.
  Future<int> saveInvoice(PurchaseInvoiceInput input);

  /// حذف فاتورة كاملة: تُسحب كل قطعها من المخزون وتُحذف دفعاتها.
  Future<void> deleteInvoice(int invoiceId);

  /// تسديد دفعة على فاتورة (لا تتجاوز المتبقي).
  Future<void> addPayment({
    required int invoiceId,
    required Money amount,
    DateTime? paidAt,
    String? note,
  });

  Future<void> deletePayment(int paymentId);

  /// تعديل يدوي للكمية الفعلية: [delta] موجب = زيادة، سالب = نقص (بدون سبب).
  Future<void> adjustStock({
    required int itemId,
    required int delta,
  });

  /// صنف جديد من شاشة الشراء: لا يُباع (لا يظهر في قائمة المشتريات).
  /// يعيد رقم الصنف.
  Future<int> createStockItem({
    required String name,
    required MenuCategory category,
  });

  /// تفعيل/إيقاف تتبّع الصنف، حدّ التنبيه، وهل يُباع (مع سعر البيع).
  Future<void> updateStockSettings({
    required int itemId,
    required bool trackStock,
    required int minStock,
    required bool isSellable,
    Money? price,
  });

  /// يحفظ جرد [date]. يعيد عدد الأصناف المحفوظة. إعادة جرد صنف في نفس اليوم
  /// تستبدل جرده السابق. الفرق بين الفعلي والمتوقع يُسوّى في المخزون مباشرة.
  Future<int> saveCounts(String date, List<CountEntry> entries);
}
