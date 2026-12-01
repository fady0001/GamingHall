import 'package:flutter_test/flutter_test.dart';
import 'package:gaming_hall/core/domain/value_objects/page_result.dart';
import 'package:gaming_hall/core/widgets/pagination_bar.dart';

/// ترقيم الصفحات: حساب الأرقام المعروضة (مثل ويب) وأعداد الصفحات.
void main() {
  const gap = kPaginationGap;

  group('paginationTokens', () {
    test('صفحة واحدة أو أقل', () {
      expect(paginationTokens(1, 1), [1]);
      expect(paginationTokens(1, 0), [1]);
    });

    test('صفحات قليلة تظهر كلها', () {
      expect(paginationTokens(1, 5), [1, 2, 3, 4, 5]);
      expect(paginationTokens(4, 7), [1, 2, 3, 4, 5, 6, 7]);
    });

    test('صفحات كثيرة: الأولى والأخيرة والحالية وجيرانها', () {
      expect(paginationTokens(1, 20), [1, 2, gap, 20]);
      expect(paginationTokens(3, 20), [1, 2, 3, 4, gap, 20]);
      expect(paginationTokens(6, 20), [1, gap, 5, 6, 7, gap, 20]);
      expect(paginationTokens(18, 20), [1, gap, 17, 18, 19, 20]);
      expect(paginationTokens(20, 20), [1, gap, 19, 20]);
    });

    test('الصفحة الحالية تُقَصّ إلى المدى الصحيح', () {
      expect(paginationTokens(0, 20), paginationTokens(1, 20));
      expect(paginationTokens(99, 20), paginationTokens(20, 20));
    });

    test('النسخة الضيقة (بلا جيران)', () {
      expect(paginationTokens(1, 5, siblings: 0), [1, 2, 3, 4, 5]);
      expect(paginationTokens(6, 20, siblings: 0), [1, gap, 6, gap, 20]);
      expect(paginationTokens(1, 6, siblings: 0), [1, gap, 6]);
    });

    test('الأولى والأخيرة موجودتان دائمًا، والأرقام بلا تكرار وبترتيب', () {
      for (var count = 1; count <= 40; count++) {
        for (var page = 1; page <= count; page++) {
          final t = paginationTokens(page, count);
          expect(t.first, 1);
          expect(t.last, count);
          expect(t, contains(page));
          final numbers = t.where((x) => x != gap).toList();
          expect(numbers, [...numbers]..sort());
          expect(numbers.toSet().length, numbers.length);
        }
      }
    });
  });

  group('PageResult', () {
    test('عدد الصفحات', () {
      expect(PageResult.pageCountFor(0, 50), 1);
      expect(PageResult.pageCountFor(50, 50), 1);
      expect(PageResult.pageCountFor(51, 50), 2);
      expect(PageResult.pageCountFor(120, 50), 3);
    });

    test('تصحيح رقم الصفحة', () {
      expect(PageResult.clampPage(0, 120, 50), 1);
      expect(PageResult.clampPage(2, 120, 50), 2);
      expect(PageResult.clampPage(9, 120, 50), 3);
      expect(PageResult.clampPage(5, 0, 50), 1);
    });

    test('أرقام أول وآخر عنصر معروض', () {
      const p = PageResult<int>(items: [9], total: 5, page: 3, pageSize: 2);
      expect(p.pageCount, 3);
      expect(p.firstIndex, 5);
      expect(p.lastIndex, 5);
      expect(PageResult<int>.empty().firstIndex, 0);
    });

    test('المساواة تعتمد المحتوى', () {
      const a = PageResult<int>(items: [1, 2], total: 4, page: 1, pageSize: 2);
      const b = PageResult<int>(items: [1, 2], total: 4, page: 1, pageSize: 2);
      const c = PageResult<int>(items: [1, 3], total: 4, page: 1, pageSize: 2);
      expect(a == b, isTrue);
      expect(a == c, isFalse);
    });
  });
}
