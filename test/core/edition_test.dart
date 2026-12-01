import 'package:flutter_test/flutter_test.dart';
import 'package:gaming_hall/core/security/edition.dart';

void main() {
  tearDown(() => Edition.tier = LicenseTier.basic);

  test('fromLevel يطابق الأرقام 1..3 ويرفض غيرها', () {
    expect(LicenseTier.fromLevel(1), LicenseTier.basic);
    expect(LicenseTier.fromLevel(2), LicenseTier.standard);
    expect(LicenseTier.fromLevel(3), LicenseTier.full);
    expect(LicenseTier.fromLevel(0), isNull);
    expect(LicenseTier.fromLevel(4), isNull);
  });

  test('النسخة 1: تشغيل فقط، بلا طباعة', () {
    Edition.tier = LicenseTier.basic;
    expect(Edition.canPrint, isFalse);
    expect(Edition.hasBookings, isFalse);
    expect(Edition.hasReports, isFalse);
    expect(Edition.hasExpenses, isFalse);
    expect(Edition.hasInventory, isFalse);
    expect(Edition.hasStockControl, isFalse);
    expect(Edition.hasExpenseLog, isFalse);
    expect(Edition.hasMonthlyReport, isFalse);
    expect(Edition.hasArchive, isFalse);
    expect(Edition.hasAutoBackup, isFalse);
  });

  test('النسخة 2: إدارة ومتابعة بلا طباعة ولا رقابة', () {
    Edition.tier = LicenseTier.standard;
    expect(Edition.hasBookings, isTrue);
    expect(Edition.hasReports, isTrue);
    expect(Edition.hasExpenses, isTrue);
    expect(Edition.hasInventory, isTrue);
    expect(Edition.canPrint, isFalse);
    expect(Edition.hasStockControl, isFalse);
    expect(Edition.hasExpenseLog, isFalse);
    expect(Edition.hasMonthlyReport, isFalse);
    expect(Edition.hasArchive, isFalse);
    expect(Edition.hasAutoBackup, isFalse);
  });

  test('النسخة 3: كل شيء، والطباعة فيها وحدها', () {
    Edition.tier = LicenseTier.full;
    expect(Edition.canPrint, isTrue);
    expect(Edition.hasStockControl, isTrue);
    expect(Edition.hasExpenseLog, isTrue);
    expect(Edition.hasMonthlyReport, isTrue);
    expect(Edition.hasArchive, isTrue);
    expect(Edition.hasAutoBackup, isTrue);
    expect(Edition.hasBookings && Edition.hasReports && Edition.hasExpenses && Edition.hasInventory, isTrue);
  });
}
