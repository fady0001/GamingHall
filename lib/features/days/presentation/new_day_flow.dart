import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/backup/backup_service.dart';
import '../../../core/security/edition.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/friendly_error.dart';
import '../../../core/widgets/snackbars.dart';
import '../../invoices/presentation/cubit/invoices_cubit.dart';
import '../domain/repositories/work_day_repository.dart';
import 'cubit/work_day_cubit.dart';

/// تدفق "يوم عمل جديد": يُستدعى من الشريط الجانبي (يظهر في كل الصفحات).
/// لا يبدأ يوم جديد وفيه فواتير مفتوحة.
Future<void> startNewWorkDayFlow(BuildContext context) async {
  final dayCubit = context.read<WorkDayCubit>();
  final open = context.read<InvoicesCubit>().state.open;

  if (open.isNotEmpty) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AppDialog(
        title: 'لا يمكن بدء يوم عمل جديد الآن',
        icon: Icons.warning_amber_rounded,
        iconColor: AppColors.warning,
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('حسنًا'),
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'يوجد ${open.length} فاتورة مفتوحة. حاسِب كل فاتورة أولًا ثم ابدأ يوم عمل جديد، '
              'حتى لا يُحسب لعب أي زبون بشكل خاطئ.',
              style: AppTextStyles.bodyLarge(AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final i in open.take(8))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('• #${i.id}  ${i.customerName}',
                    style: AppTextStyles.bodyLarge()),
              ),
            if (open.length > 8)
              Text('... و${open.length - 8} أخرى', style: AppTextStyles.bodyMedium()),
          ],
        ),
      ),
    );
    return;
  }

  if (!context.mounted) return;

  // النسخ 1 و2: النسخ الاحتياطي يدوي فقط، فنذكّر المدير به عند إغلاق يوم العمل.
  if (!Edition.hasAutoBackup) {
    final proceed = await _backupReminder(context);
    if (!proceed || !context.mounted) return;
  }

  final ok = await showConfirmDialog(
    context,
    title: 'بدء يوم عمل جديد؟',
    message: 'سيُغلق يوم العمل الحالي ويُحفظ في السجل، وتبدأ صفحة جديدة فارغة '
        'من الفواتير. لن يُحذف أي شيء.',
    confirmLabel: 'ابدأ يوم عمل جديد',
    icon: Icons.event_repeat_rounded,
  );
  if (!ok || !context.mounted) return;

  try {
    final day = await dayCubit.startNewDay();
    if (context.mounted) showAppSnack(context, 'بدأ يوم عمل جديد: ${day.label}');
  } on OpenInvoicesException catch (e) {
    if (context.mounted) showAppSnack(context, e.toString(), error: true);
  } catch (e) {
    if (context.mounted) showAppSnack(context, friendlyError(e), error: true);
  }
}

enum _BackupChoice { backupNow, skip, cancel }

/// تذكير النسخ الاحتياطي عند إغلاق يوم العمل (النسخ 1 و2). يعيد true للمتابعة
/// إلى بدء اليوم الجديد، و false إن ألغى المستخدم.
Future<bool> _backupReminder(BuildContext context) async {
  final backup = context.read<BackupService>();
  DateTime? last;
  try {
    last = await backup.lastBackupTime();
  } catch (_) {}
  if (!context.mounted) return false;

  final stale = last == null || DateTime.now().difference(last) > const Duration(hours: 20);
  final choice = await showDialog<_BackupChoice>(
    context: context,
    builder: (ctx) => AppDialog(
      title: 'نسخة احتياطية قبل إغلاق اليوم',
      icon: Icons.backup_rounded,
      iconColor: stale ? AppColors.warning : AppColors.success,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(_BackupChoice.cancel),
          child: const Text('إلغاء'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(ctx).pop(_BackupChoice.skip),
          child: const Text('متابعة بدون نسخة'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(ctx).pop(_BackupChoice.backupNow),
          icon: const Icon(Icons.backup_rounded),
          label: const Text('نسخة احتياطية الآن'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            last == null
                ? 'لم تُؤخذ أي نسخة احتياطية بعد.'
                : 'آخر نسخة احتياطية: ${formatDateTime(last)}',
            style: AppTextStyles.bodyLarge(stale ? AppColors.warning : AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            'النسخ الاحتياطي في هذه النسخة يدوي. خذ نسخة الآن حتى لا تضيع بيانات '
            'اليوم إذا تعطّل الجهاز.',
            style: AppTextStyles.bodyLarge(AppColors.textSecondary),
          ),
        ],
      ),
    ),
  );

  switch (choice) {
    case _BackupChoice.backupNow:
      final result = await backup.runBackup(trigger: BackupTrigger.manual);
      if (!context.mounted) return false;
      if (result.success) {
        showAppSnack(context, 'تم حفظ النسخة الاحتياطية: ${result.filePath}');
        return true;
      }
      showAppSnack(context, result.errorMessage ?? 'فشل النسخ الاحتياطي', error: true);
      // فشلت النسخة: لا نتابع تلقائيًا؛ يقرر المدير (يعيد المحاولة أو يتابع من التذكير).
      return false;
    case _BackupChoice.skip:
      return true;
    case _BackupChoice.cancel:
    case null:
      return false;
  }
}
