import 'package:flutter/foundation.dart' show listEquals;

/// حجم الصفحة الافتراضي في كل قوائم التطبيق.
const int kDefaultPageSize = 50;

/// أحجام الصفحة التي يختار منها المستخدم.
const List<int> kPageSizeOptions = [25, 50, 100];

/// صفحة واحدة من قائمة طويلة، مع العدد الكلي ليُبنى ترقيم الصفحات.
class PageResult<T> {
  final List<T> items;

  /// العدد الكلي للعناصر المطابقة (كل الصفحات).
  final int total;

  /// رقم الصفحة (يبدأ من 1) بعد تصحيحه ليقع داخل المدى الصحيح.
  final int page;
  final int pageSize;

  const PageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  PageResult.empty({this.pageSize = kDefaultPageSize})
      : items = <T>[],
        total = 0,
        page = 1;

  /// عدد الصفحات (1 على الأقل حتى والقائمة فارغة).
  int get pageCount => pageCountFor(total, pageSize);

  /// رقم أول عنصر معروض (يبدأ من 1)، أو 0 إن كانت القائمة فارغة.
  int get firstIndex => total == 0 ? 0 : (page - 1) * pageSize + 1;

  /// رقم آخر عنصر معروض.
  int get lastIndex => total == 0 ? 0 : firstIndex + items.length - 1;

  static int pageCountFor(int total, int pageSize) =>
      total <= 0 ? 1 : (total + pageSize - 1) ~/ pageSize;

  /// يقصّ [page] ليقع بين 1 وآخر صفحة (مثلًا بعد حذف عناصر الصفحة الأخيرة).
  static int clampPage(int page, int total, int pageSize) {
    final last = pageCountFor(total, pageSize);
    if (page < 1) return 1;
    if (page > last) return last;
    return page;
  }

  @override
  bool operator ==(Object other) =>
      other is PageResult<T> &&
      other.total == total &&
      other.page == page &&
      other.pageSize == pageSize &&
      listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(total, page, pageSize, items.length);
}
