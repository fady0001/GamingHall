import 'package:flutter_test/flutter_test.dart';
import 'package:gaming_hall/core/database/app_database.dart';
import 'package:gaming_hall/core/domain/value_objects/money.dart';
import 'package:gaming_hall/features/expenses/data/expense_repository_impl.dart';
import 'package:gaming_hall/features/expenses/domain/entities/expense.dart';
import 'package:gaming_hall/features/reports/data/report_repository_impl.dart';
import 'package:gaming_hall/features/reports/domain/entities/report.dart';

/// الملخص المالي في شاشة التقارير: إجمالي المبيعات، إجمالي المصاريف، صافي الربح.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ReportRepositoryImpl repo;
  late ExpenseRepositoryImpl expenses;

  Future<int> insert(String table, Map<String, Object?> values) =>
      db.raw.insert(table, values);

  Future<void> addExpense(ExpenseKind kind, int amount, DateTime date) async {
    await expenses.add(ExpenseInput(
      kind: kind,
      amount: Money(amount),
      description: 'x',
      date: date,
    ));
  }

  setUp(() async {
    db = await AppDatabase.open(path: ':memory:');
    repo = ReportRepositoryImpl(db);
    expenses = ExpenseRepositoryImpl(db);
  });

  tearDown(() async => db.close());

  Future<void> seed() async {
    final day = await insert('work_days', {'started_at': '2026-10-05T10:00:00.000'});
    // أُغلقت بعد منتصف الليل لكن يوم عملها في تشرين الأول.
    await insert('invoices', {
      'customer_name': 'أ',
      'day_id': day,
      'status': 'closed',
      'created_at': '2026-10-05T11:00:00.000',
      'closed_at': '2026-11-01T01:00:00.000',
      'play_total': 20000,
      'items_total': 10000,
      'minimum_adjustment': 1000,
      'rounding_delta': 1000,
      'final_total': 32000,
    });
    final purchase = await insert('purchase_invoices', {
      'purchased_at': '2026-10-02T10:00:00.000',
      'discount': 0,
      'created_at': '2026-10-02T10:00:00.000',
    });
    await insert('purchase_payments', {
      'invoice_id': purchase,
      'paid_at': '2026-10-10T10:00:00.000',
      'amount': 20000,
    });
    await addExpense(ExpenseKind.maintenance, 3000, DateTime(2026, 10, 6));
    await addExpense(ExpenseKind.salaries, 5000, DateTime(2026, 10, 7));
  }

  test('إجمالي المبيعات − إجمالي المصاريف = صافي الربح', () async {
    await seed();
    final r = await repo.build(DateRange(DateTime(2026, 10, 1), DateTime(2026, 11, 1)));
    expect(r.totalSales, 32000);
    expect(r.expenses.buffetPurchases, 20000);
    expect(r.expenses.maintenance, 3000);
    expect(r.expenses.salaries, 5000);
    expect(r.totalExpenses, 28000);
    expect(r.netProfit, 4000);
  });

  test('الفاتورة تُحسب بيوم عملها لا بوقت إغلاقها', () async {
    await seed();
    final r = await repo.build(DateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 2)));
    expect(r.totalSales, 0);
    expect(r.summary.invoiceCount, 0);
  });

  test('فترة فيها مصاريف بلا مبيعات: خسارة سالبة', () async {
    await seed();
    final r = await repo.build(DateRange(DateTime(2026, 10, 6), DateTime(2026, 10, 7)));
    expect(r.totalSales, 0);
    expect(r.totalExpenses, 3000);
    expect(r.netProfit, -3000);
  });

  test('مصروف اليوم يُحسب حتى لو بدأ يوم العمل بعد منتصف الليل', () async {
    await seed();
    // «يوم العمل الحالي» بدأ الساعة 14:00 ومصروف الصيانة مخزَّن بتاريخ اليوم 00:00.
    final r = await repo.build(
        DateRange(DateTime(2026, 10, 6, 14), DateTime(2026, 10, 7)));
    expect(r.expenses.maintenance, 3000);
  });

  test('فترة فارغة كلها أصفار', () async {
    final r = await repo.build(DateRange(DateTime(2026, 1, 1), DateTime(2026, 2, 1)));
    expect(r.totalSales, 0);
    expect(r.totalExpenses, 0);
    expect(r.netProfit, 0);
    expect(r.expenses.isEmpty, isTrue);
  });
}
