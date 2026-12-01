import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/value_objects/money.dart';
import '../../../../core/domain/value_objects/page_result.dart';
import '../../../../core/security/edition.dart';
import '../../../../core/utils/time_format.dart';
import '../../../menu/domain/entities/menu_category.dart';
import '../../domain/entities/inventory_models.dart';
import '../../domain/repositories/inventory_repository.dart';

class InventoryState {
  final List<StockRow> rows;

  /// الصفحة المعروضة من فواتير المشتريات (حسب فلتر التاريخ إن وُجد).
  final PageResult<PurchaseInvoice> invoicePage;

  /// ملخّص كل فواتير المشتريات (لا الصفحة المعروضة فقط).
  final PurchaseSummary summary;

  /// فلتر التاريخ على فواتير المشتريات (يومان مشمولان، أو null).
  final DateTime? invoiceFrom;
  final DateTime? invoiceTo;

  /// الصفحة المعروضة من سجل التعديلات اليدوية.
  final PageResult<StockAdjustment> adjustmentPage;

  /// جرد اليوم المحفوظ (للتاريخ [countDate]).
  final List<CountRecord> todayCounts;
  final String countDate;
  final bool isLoading;

  InventoryState({
    this.rows = const [],
    PageResult<PurchaseInvoice>? invoicePage,
    this.summary = const PurchaseSummary(),
    this.invoiceFrom,
    this.invoiceTo,
    PageResult<StockAdjustment>? adjustmentPage,
    this.todayCounts = const [],
    this.countDate = '',
    this.isLoading = true,
  })  : invoicePage = invoicePage ?? PageResult<PurchaseInvoice>.empty(),
        adjustmentPage = adjustmentPage ?? PageResult<StockAdjustment>.empty();

  /// فواتير الصفحة الحالية.
  List<PurchaseInvoice> get invoices => invoicePage.items;

  /// تعديلات الصفحة الحالية.
  List<StockAdjustment> get adjustments => adjustmentPage.items;

  bool get hasInvoiceFilter => invoiceFrom != null || invoiceTo != null;

  List<StockRow> get tracked => rows.where((r) => r.trackStock).toList();
  List<StockRow> get attention => rows.where((r) => r.needsAttention).toList();

  Money get totalValue =>
      sumMoney(rows.where((r) => r.trackStock).map((r) => r.stockValue));

  /// عدد فواتير المشتريات المسجّلة بتاريخ اليوم (كل الفواتير).
  int get invoicesTodayCount => summary.todayCount;

  /// مجموع المتبقي (غير المدفوع) على كل الفواتير، لا الصفحة المعروضة فقط.
  Money get totalRemaining => summary.totalRemaining;

  /// عدد الفواتير التي ما زال عليها مبلغ.
  int get unpaidInvoiceCount => summary.unpaidCount;

  CountRecord? countFor(int itemId) {
    for (final c in todayCounts) {
      if (c.itemId == itemId) return c;
    }
    return null;
  }

  InventoryState copyWith({
    List<StockRow>? rows,
    PageResult<PurchaseInvoice>? invoicePage,
    PurchaseSummary? summary,
    DateTime? invoiceFrom,
    DateTime? invoiceTo,
    bool clearInvoiceRange = false,
    PageResult<StockAdjustment>? adjustmentPage,
    List<CountRecord>? todayCounts,
    String? countDate,
    bool? isLoading,
  }) =>
      InventoryState(
        rows: rows ?? this.rows,
        invoicePage: invoicePage ?? this.invoicePage,
        summary: summary ?? this.summary,
        invoiceFrom: clearInvoiceRange ? null : (invoiceFrom ?? this.invoiceFrom),
        invoiceTo: clearInvoiceRange ? null : (invoiceTo ?? this.invoiceTo),
        adjustmentPage: adjustmentPage ?? this.adjustmentPage,
        todayCounts: todayCounts ?? this.todayCounts,
        countDate: countDate ?? this.countDate,
        isLoading: isLoading ?? this.isLoading,
      );
}

/// المخزون والمشتريات والجرد اليومي. كلها من صلاحيات المدير فقط، ونتحقق هنا
/// (لا في الواجهة فقط) حتى لا يتجاوز الموظف القيد من أي شاشة أخرى.
class InventoryCubit extends Cubit<InventoryState> {
  final InventoryRepository _repository;
  final bool Function() _isManager;
  final List<StreamSubscription<dynamic>> _subs = [];
  StreamSubscription<List<CountRecord>>? _countsSub;
  StreamSubscription<PageResult<PurchaseInvoice>>? _invoicesSub;
  StreamSubscription<PageResult<StockAdjustment>>? _adjustmentsSub;
  String _countDate;

  int _invoicePageNo = 1;
  int _invoicePageSize = kDefaultPageSize;
  DateTime? _invoiceFrom;
  DateTime? _invoiceTo;
  int _adjustmentPageNo = 1;
  int _adjustmentPageSize = kDefaultPageSize;

  InventoryCubit(this._repository, {bool Function()? isManager})
      : _isManager = isManager ?? (() => true),
        _countDate = formatDate(DateTime.now()),
        super(InventoryState(countDate: formatDate(DateTime.now()))) {
    // نتجاهل أي تحميل لم تتغيّر نتيجته: القاعدة تُرسل إشعارًا عند أي كتابة في
    // التطبيق كله، ولا نريد إعادة بناء قوائم المخزون الطويلة بلا داعٍ.
    _subs.add(_repository.watchStock().listen((rows) {
      if (!state.isLoading && listEquals(rows, state.rows)) return;
      emit(state.copyWith(rows: rows, isLoading: false));
    }));
    _subs.add(_repository.watchPurchaseSummary().listen((summary) {
      if (summary == state.summary) return;
      emit(state.copyWith(summary: summary));
    }));
    _watchInvoices();
    _watchAdjustments();
    _watchCounts(_countDate);
  }

  void _watchInvoices() {
    _invoicesSub?.cancel();
    _invoicesSub = _repository
        .watchPurchaseInvoicesPage(
      page: _invoicePageNo,
      pageSize: _invoicePageSize,
      from: _invoiceFrom,
      to: _invoiceTo,
    )
        .listen((result) {
      // الصفحة قد تُقَصّ (مثلًا بعد حذف فواتير آخر صفحة): نتبع ما رجع فعلًا.
      _invoicePageNo = result.page;
      if (result == state.invoicePage) return;
      emit(state.copyWith(invoicePage: result));
    });
  }

  void _watchAdjustments() {
    _adjustmentsSub?.cancel();
    _adjustmentsSub = _repository
        .watchAdjustmentsPage(
      page: _adjustmentPageNo,
      pageSize: _adjustmentPageSize,
    )
        .listen((result) {
      _adjustmentPageNo = result.page;
      if (result == state.adjustmentPage) return;
      emit(state.copyWith(adjustmentPage: result));
    });
  }

  /// ينتقل إلى صفحة من فواتير المشتريات.
  void setInvoicePage(int page) {
    if (page < 1) return;
    _invoicePageNo = page;
    _watchInvoices();
  }

  /// يغيّر عدد الفواتير في الصفحة ويعود للصفحة الأولى.
  void setInvoicePageSize(int size) {
    if (size < 1) return;
    _invoicePageSize = size;
    _invoicePageNo = 1;
    _watchInvoices();
  }

  /// فلتر تاريخ فواتير المشتريات: [from] و[to] يومان مشمولان. (null, null)
  /// يلغي الفلتر. يعود للصفحة الأولى.
  void setInvoiceRange(DateTime? from, DateTime? to) {
    _invoiceFrom = from;
    _invoiceTo = to;
    _invoicePageNo = 1;
    emit(state.copyWith(
      invoiceFrom: from,
      invoiceTo: to,
      clearInvoiceRange: from == null && to == null,
    ));
    _watchInvoices();
  }

  void setAdjustmentPage(int page) {
    if (page < 1) return;
    _adjustmentPageNo = page;
    _watchAdjustments();
  }

  void setAdjustmentPageSize(int size) {
    if (size < 1) return;
    _adjustmentPageSize = size;
    _adjustmentPageNo = 1;
    _watchAdjustments();
  }

  void _watchCounts(String date) {
    _countsSub?.cancel();
    _countsSub = _repository.watchCounts(date).listen((list) {
      if (date == state.countDate && listEquals(list, state.todayCounts)) return;
      emit(state.copyWith(todayCounts: list, countDate: date));
    });
  }

  /// يتأكد أن تاريخ الجرد المعروض هو تاريخ اليوم (إن بقي التطبيق مفتوحًا
  /// بعد منتصف الليل). تُستدعى عند فتح تبويب الجرد.
  void refreshCountDate() {
    final today = formatDate(DateTime.now());
    if (today == _countDate) return;
    _countDate = today;
    _watchCounts(today);
  }

  void _requireManager() {
    if (!_isManager()) {
      throw StateError('المخزون والجرد من صلاحيات المدير فقط');
    }
  }

  /// الجرد اليومي والتعديل اليدوي للمخزون: النسخة 3 فقط.
  void _requireStockControl() {
    if (!Edition.hasStockControl) {
      throw StateError('الجرد والتعديل اليدوي للمخزون غير متاحين في هذه النسخة');
    }
  }

  Future<int> saveInvoice(PurchaseInvoiceInput input) {
    _requireManager();
    return _repository.saveInvoice(input);
  }

  Future<void> deleteInvoice(int id) {
    _requireManager();
    return _repository.deleteInvoice(id);
  }

  Future<void> addPayment({
    required int invoiceId,
    required Money amount,
    DateTime? paidAt,
    String? note,
  }) {
    _requireManager();
    return _repository.addPayment(
        invoiceId: invoiceId, amount: amount, paidAt: paidAt, note: note);
  }

  Future<void> deletePayment(int id) {
    _requireManager();
    return _repository.deletePayment(id);
  }

  Future<void> adjustStock({
    required int itemId,
    required int delta,
  }) {
    _requireManager();
    _requireStockControl();
    return _repository.adjustStock(itemId: itemId, delta: delta);
  }

  Future<int> createStockItem({
    required String name,
    required MenuCategory category,
  }) {
    _requireManager();
    return _repository.createStockItem(name: name, category: category);
  }

  Future<void> updateStockSettings({
    required int itemId,
    required bool trackStock,
    required int minStock,
    required bool isSellable,
    Money? price,
  }) {
    _requireManager();
    return _repository.updateStockSettings(
      itemId: itemId,
      trackStock: trackStock,
      minStock: minStock,
      isSellable: isSellable,
      price: price,
    );
  }

  Future<int> saveCounts(List<CountEntry> entries) {
    _requireManager();
    _requireStockControl();
    return _repository.saveCounts(_countDate, entries);
  }

  @override
  Future<void> close() {
    for (final s in _subs) {
      s.cancel();
    }
    _countsSub?.cancel();
    _invoicesSub?.cancel();
    _adjustmentsSub?.cancel();
    return super.close();
  }
}
