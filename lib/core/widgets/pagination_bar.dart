import 'package:flutter/material.dart';

import '../domain/value_objects/page_result.dart';
import '../theme/app_colors.dart';
import '../theme/dimensions.dart';
import '../theme/text_styles.dart';

/// رمز "..." بين أرقام الصفحات في [paginationTokens].
const int kPaginationGap = -1;

/// الأرقام التي تظهر في شريط الصفحات: دائمًا الأولى والأخيرة والصفحة الحالية
/// وما حولها، و[kPaginationGap] مكان الأرقام المخفية (مثل ترقيم صفحات الويب).
///
/// مثال: صفحة 6 من 20 → 1 … 5 6 7 … 20
List<int> paginationTokens(int page, int pageCount, {int siblings = 1}) {
  if (pageCount <= 1) return const [1];
  final p = page < 1 ? 1 : (page > pageCount ? pageCount : page);
  // كل الصفحات تتّسع: أول + آخر + الحالية وجيرانها + فجوتان.
  if (pageCount <= 2 * siblings + 5) {
    return [for (var i = 1; i <= pageCount; i++) i];
  }
  final start = (p - siblings) < 2 ? 2 : p - siblings;
  final end = (p + siblings) > pageCount - 1 ? pageCount - 1 : p + siblings;
  return [
    1,
    if (start > 2) kPaginationGap,
    for (var i = start; i <= end; i++) i,
    if (end < pageCount - 1) kPaginationGap,
    pageCount,
  ];
}

/// شريط ترقيم الصفحات بالأرقام. يختفي عندما لا حاجة له (قائمة صغيرة).
class PaginationBar extends StatelessWidget {
  /// الصفحة الحالية (تبدأ من 1).
  final int page;
  final int pageSize;
  final int total;
  final ValueChanged<int> onPageChanged;

  /// إن مُرِّر تظهر قائمة اختيار عدد العناصر في الصفحة.
  final ValueChanged<int>? onPageSizeChanged;

  /// نسخة ضيقة لأماكن العرض الصغيرة (أرقام أقل، بلا نص "عرض ... من").
  final bool compact;

  const PaginationBar({
    super.key,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.onPageChanged,
    this.onPageSizeChanged,
    this.compact = false,
  });

  /// من [PageResult] مباشرة.
  PaginationBar.of(
    PageResult<dynamic> result, {
    super.key,
    required this.onPageChanged,
    this.onPageSizeChanged,
    this.compact = false,
  })  : page = result.page,
        pageSize = result.pageSize,
        total = result.total;

  int get _pageCount => PageResult.pageCountFor(total, pageSize);

  bool get _visible {
    if (total <= 0) return false;
    if (onPageSizeChanged != null) return total > kPageSizeOptions.first;
    return _pageCount > 1;
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    final rtl = Directionality.of(context) == TextDirection.rtl;
    final count = _pageCount;
    final current = page < 1 ? 1 : (page > count ? count : page);
    final from = (current - 1) * pageSize + 1;
    final to = current * pageSize > total ? total : current * pageSize;
    final tokens = paginationTokens(current, count, siblings: compact ? 0 : 1);

    // "السابق" يشير نحو بداية القائمة: يمينًا في العربية ويسارًا في الإنجليزية.
    final prevIcon =
        rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded;
    final nextIcon =
        rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded;

    final sizes = <int>{...kPageSizeOptions, pageSize}.toList()..sort();

    return Padding(
      padding: const EdgeInsets.only(top: Dimensions.spaceS),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Dimensions.spaceM,
        runSpacing: Dimensions.spaceXS,
        children: [
          if (!compact)
            Text('عرض $from–$to من $total', style: AppTextStyles.bodySmall()),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PageButton(
                tooltip: 'الصفحة السابقة',
                onTap: current > 1 ? () => onPageChanged(current - 1) : null,
                child: Icon(prevIcon, size: Dimensions.iconS),
              ),
              for (final t in tokens)
                if (t == kPaginationGap)
                  SizedBox(
                    width: 24,
                    child: Center(
                      child: Text('…',
                          style: AppTextStyles.bodyMedium(AppColors.textMuted)),
                    ),
                  )
                else
                  _PageButton(
                    selected: t == current,
                    onTap: t == current ? null : () => onPageChanged(t),
                    child: Text(
                      '$t',
                      style: AppTextStyles.label(
                          t == current ? Colors.white : null),
                    ),
                  ),
              _PageButton(
                tooltip: 'الصفحة التالية',
                onTap: current < count ? () => onPageChanged(current + 1) : null,
                child: Icon(nextIcon, size: Dimensions.iconS),
              ),
            ],
          ),
          if (onPageSizeChanged != null)
            DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: pageSize,
                isDense: true,
                items: [
                  for (final s in sizes)
                    DropdownMenuItem<int>(
                      value: s,
                      child: Text('$s / صفحة', style: AppTextStyles.bodySmall()),
                    ),
                ],
                onChanged: (v) {
                  if (v != null && v != pageSize) onPageSizeChanged!(v);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final String? tooltip;

  const _PageButton({
    required this.child,
    required this.onTap,
    this.selected = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null || selected;
    Widget button = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected ? AppColors.primary : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Dimensions.radiusS),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Dimensions.radiusS),
          ),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: IconTheme(
                data: IconThemeData(
                  color: selected
                      ? Colors.white
                      : (enabled ? AppColors.textPrimary : AppColors.textMuted),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) button = Tooltip(message: tooltip!, child: button);
    return button;
  }
}
