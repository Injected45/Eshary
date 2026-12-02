import '../../notifications/presentation/notifications_providers.dart';
import '../../notifications/presentation/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_provider.dart';
import '../../../core/theme.dart';
import '../../../shared/app_lock.dart';
import '../../../shared/visual_mode.dart';
import '../../../shared/audio_feedback.dart';
import '../../../shared/screen_security.dart';
import '../../../shared/cache.dart';
import '../../../shared/glass.dart';
import '../../../shared/logger.dart';
import '../../admin/presentation/admin_screen.dart';
import '../../trial/data/trial_admin_repository.dart';
import '../../admin/presentation/backup_screen.dart';
import '../../archive/presentation/archive_providers.dart';
import '../../branches/presentation/branches_screen.dart';
import '../../clients/presentation/clients_screen.dart';
import '../../companies/presentation/companies_providers.dart';
import '../../companies/presentation/companies_screen.dart';
import '../../currency_buy/presentation/currency_buys_providers.dart';
import '../../employee_alerts/presentation/employee_alerts_providers.dart';
import '../../employee_alerts/presentation/employee_alerts_screen.dart';
import '../../exchange_companies/presentation/exchange_companies_screen.dart';
import '../../license/presentation/license_provider.dart';
import '../../logs/presentation/logs_screen.dart';
import '../../profile/presentation/profile_details_screen.dart';
import '../../sub_users/presentation/sub_users_screen.dart';
import '../../transfers/presentation/transfers_providers.dart';
import '../../treasury/presentation/opening_balances_screen.dart';
import '../../treasury/presentation/treasury_providers.dart';
import '../data/wipe_repository.dart';
import '../../../shared/top_message.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin =
        ref.watch(licenseStatusProvider).valueOrNull?.isAdmin ?? false;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, contentTopPadding(context), 16, contentBottomPadding(context)),
        children: [
          _SettingsRow(
            icon: FontAwesomeIcons.user,
            title: 'الملف الشخصي',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ProfileDetailsScreen()),
            ),
          ),
          if (!isAdmin &&
              Supabase.instance.client.auth.currentUser?.isAnonymous !=
                  true) ...[
            const SizedBox(height: 12),
            _SettingsRow(
              icon: FontAwesomeIcons.crown,
              title: 'اشتراكي',
              onTap: () => context.push('/subscription'),
            ),
          ],
          const SizedBox(height: 12),
          const _AppLockRow(),
          const SizedBox(height: 12),
          const _VisualModeRow(),
          const SizedBox(height: 12),
          const _SecureScreenRow(),
          const SizedBox(height: 12),
          _SettingsRow(
            icon: FontAwesomeIcons.shieldHalved,
            title: 'سياسة الخصوصية',
            onTap: () => context.push('/privacy'),
          ),
          const SizedBox(height: 12),
          _SettingsRow(
            icon: FontAwesomeIcons.fileContract,
            title: 'شروط الاستخدام',
            onTap: () => context.push('/terms'),
          ),
          // A subscriber can delete their own account (Google Play requires it
          // inside the app). The platform administrator's account is permanent
          // and an employee's account is removed by the owner.
          if (!isAdmin &&
              Supabase.instance.client.auth.currentUser?.isAnonymous !=
                  true) ...[
            const SizedBox(height: 12),
            _SettingsRow(
              icon: FontAwesomeIcons.userXmark,
              title: 'حذف حسابي',
              onTap: () => context.push('/delete-account'),
            ),
          ],
          if (isAdmin) ...[
            const SizedBox(height: 12),
            _SettingsRow(
              icon: FontAwesomeIcons.userShield,
              title: 'إدارة الحسابات',
              // how many requests wait for a decision
              badge:
                  ref.watch(adminPendingCountsProvider).valueOrNull?.total ?? 0,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AdminScreen()),
              ),
            ),
            const SizedBox(height: 12),
            _SettingsRow(
              icon: FontAwesomeIcons.database,
              title: 'النسخ الاحتياطي',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BackupScreen()),
              ),
            ),
            const SizedBox(height: 12),
            // What the app logged when something failed ("تم تسجيل الحدث").
            _SettingsRow(
              icon: FontAwesomeIcons.fileLines,
              title: 'سجل الأخطاء',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const LogsScreen()),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Notifications from the platform: the list is reached from here (and
          // from the bell at the top of the app).
          _SettingsRow(
            key: const ValueKey('settings-notifications'),
            icon: FontAwesomeIcons.bell,
            title: 'الإشعارات',
            badge: ref.watch(unreadNotificationsProvider),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationsPage(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Everything about the transfers in one place: the exchange
          // companies, my accounts, the clients and the employees.
          _SettingsRow(
            icon: FontAwesomeIcons.moneyBillTransfer,
            title: 'إعدادات الحوالات',
            // the employees' unread alerts stay visible from here
            badge: ref.watch(unreadAlertsCountProvider),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const TransferSettingsScreen(),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _DestructiveSettingsRow(
            icon: FontAwesomeIcons.eraser,
            title: 'حذف المدخلات',
            subtitle:
                'يحذف العمليات المسجلة (الحوالات والمشتريات) فقط — لا يحذف الشركات وشركات الصرافة والعملاء',
            onTap: () => _confirmAndWipeEntries(context, ref),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'شركة الرحالة للبرمجيات . جميع الحقوق محفوظة 2026 ©',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: AppColors.textDim),
            ),
          ),
        ],
      ),
    );
  }
}

/// "إعدادات الحوالات": everything that controls the transfers, in one place.
class TransferSettingsScreen extends ConsumerWidget {
  const TransferSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('إعدادات الحوالات'),
        backgroundColor: AppColors.bgDeep.withValues(alpha: 0.35),
        elevation: 0,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, contentBottomPadding(context)),
        children: [
          _SettingsRow(
            icon: FontAwesomeIcons.buildingColumns,
            title: 'شركات الصرافة',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const ExchangeCompaniesScreen(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SettingsRow(
            icon: FontAwesomeIcons.building,
            title: 'حساباتي',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CompaniesScreen()),
            ),
          ),
          const SizedBox(height: 12),
          // where the company starts: the dollars of each account (cash /
          // bank, at cost) and the dinars of the box and the bank (0094)
          _SettingsRow(
            icon: FontAwesomeIcons.scaleBalanced,
            title: 'رصيد أول المدة',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const OpeningBalancesScreen(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SettingsRow(
            icon: FontAwesomeIcons.users,
            title: 'العملاء',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ClientsScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _SettingsRow(
            icon: FontAwesomeIcons.codeBranch,
            title: 'الفروع',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const BranchesScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _SettingsRow(
            icon: FontAwesomeIcons.userTie,
            title: 'إدارة الموظفين',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SubUsersScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _SettingsRow(
            icon: FontAwesomeIcons.bell,
            title: 'إشعارات الموظفين',
            badge: ref.watch(unreadAlertsCountProvider),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const EmployeeAlertsScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The administrator's password when confirmed (the word "احذف" typed and the
/// password given), null when cancelled.
Future<String?> _showWipeConfirmDialog(
  BuildContext context, {
  required String title,
  required String body,
}) {
  final controller = TextEditingController();
  final password = TextEditingController();
  return showGlassDialog<String>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: GlassCard(
          padding: const EdgeInsets.all(20),
          child: StatefulBuilder(
            builder: (ctx, setLocal) {
              final typed = controller.text.trim();
              final canDelete = typed == 'احذف' && password.text.isNotEmpty;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textHigh,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textLow,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'للتأكيد اكتب: احذف',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMid,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    textAlign: TextAlign.center,
                    onChanged: (_) => setLocal(() {}),
                    decoration: const InputDecoration(
                      hintText: 'احذف',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('wipe-password'),
                    controller: password,
                    obscureText: true,
                    textAlign: TextAlign.center,
                    onChanged: (_) => setLocal(() {}),
                    decoration: const InputDecoration(
                      labelText: 'كلمة مرور حسابك',
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.negative,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: canDelete
                            ? () =>
                                Navigator.of(dialogContext).pop(password.text)
                            : null,
                        child: const Text('حذف'),
                      ),
                    ),
                  ]),
                ],
              );
            },
          ),
        ),
      ),
    ),
  ).whenComplete(() {
    controller.dispose();
    password.dispose();
  });
}

Future<void> _confirmAndWipeEntries(
  BuildContext context,
  WidgetRef ref,
) async {
  final password = await _showWipeConfirmDialog(
    context,
    title: 'حذف المدخلات؟',
    body:
        'ستُحذف كل العمليات المالية: عمليات البيع والشراء وما يتصل بها من إلغاءات '
        'وإشعارات وتسويات، وسعر التكلفة وخزينة الدينار، وتُصفَّر أرصدة الحسابات. '
        'تبقى الشركات وشركات الصرافة والعملاء كما هي، ويستمر ترقيم الإشاري بعد آخر '
        'رقم استُخدم. تُحفظ نسخة احتياطية قبل الحذف.',
  );
  if (password == null) return;

  final uid = ref.read(currentUserIdProvider);
  if (uid == null) {
    if (!context.mounted) return;
    showTopSnackBar(
      context,
      const SnackBar(content: Text('لم يتم تسجيل الدخول')),
    );
    return;
  }

  // One database transaction: a safety backup first, then every exit, entry,
  // cancellation and alert about them goes, and the balances return to 0.
  WipeResult? result;
  Object? failure;
  try {
    result = await ref.read(wipeRepositoryProvider).wipeOperations(password);
  } catch (e, st) {
    AppLogger.error('settings.wipeOperations', e, st);
    failure = e;
  }

  // refused (the password): nothing was deleted
  if (result != null && !result.ok) {
    if (!context.mounted) return;
    showTopSnackBar(
      context,
      SnackBar(content: Text(wipeRefusedMessage(result))),
    );
    return;
  }

  await ref.read(jsonCacheProvider).clear();

  ref.invalidate(treasuryProvider);
  ref.invalidate(accountCostsProvider);
  ref.invalidate(allExchangesProvider);
  ref.invalidate(dailyTransfersProvider);
  ref.invalidate(todayTransfersProvider);
  ref.invalidate(todayBuysProvider);
  ref.invalidate(archivedTransfersProvider);
  ref.invalidate(dailyBuysProvider);
  ref.invalidate(pendingBuysProvider);
  ref.invalidate(archivedBuysProvider);
  ref.invalidate(archivedSoldTotalProvider);
  ref.invalidate(archivedBoughtTotalProvider);

  if (failure == null) playAlert();

  if (!context.mounted) return;
  showTopSnackBar(
    context,
    SnackBar(
      content: Text(
        failure != null
            ? friendlyError(failure)
            : 'تم حذف كل العمليات المالية: '
                '${result!.transfers} بيع و${result.currencyBuys} شراء. '
                'حُفظت نسخة احتياطية قبل الحذف.',
      ),
    ),
  );
}

/// Why a wipe was refused, in the words of the balance adjustment.
String wipeRefusedMessage(WipeResult r) => switch (r.error) {
      'wrong_password' => r.remaining > 0
          ? 'كلمة المرور غير صحيحة. بقي ${r.remaining} محاولات. لم يُحذف شيء.'
          : 'كلمة المرور غير صحيحة. تم الإيقاف 15 دقيقة. لم يُحذف شيء.',
      'locked' => 'تم الإيقاف مؤقتاً بسبب محاولات خاطئة. حاول بعد 15 دقيقة.',
      _ => 'حسابك بلا كلمة مرور (الدخول بجوجل). '
          'عيّن كلمة مرور من الإعدادات أولاً.',
    };

/// "القفل بالبصمة": asks for the fingerprint / face / screen lock when the app
/// opens and after a minute in the background. Off by default.
class _AppLockRow extends ConsumerWidget {
  const _AppLockRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(appLockEnabledProvider);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: SwitchListTile(
        key: const ValueKey('app-lock-switch'),
        contentPadding: EdgeInsets.zero,
        secondary: FaIcon(
          FontAwesomeIcons.fingerprint,
          size: 18,
          color: AppColors.accent,
        ),
        title: const Text('القفل بالبصمة'),
        subtitle: Text(
          'يُطلب عند فتح التطبيق وبعد دقيقة في الخلفية',
          style: TextStyle(fontSize: 11.5, color: AppColors.textLow),
        ),
        value: on,
        onChanged: (v) async {
          final auth = ref.read(deviceAuthProvider);
          if (v) {
            if (!await auth.isAvailable()) {
              if (context.mounted) {
                showTopSnackBar(
                  context,
                  const SnackBar(
                    content:
                        Text('فعّل بصمة أو قفل شاشة في إعدادات الهاتف أولاً.'),
                  ),
                );
              }
              return;
            }
            // Proves it works before turning it on, so nobody is locked out.
            if (!await auth.authenticate('أكّد لتفعيل القفل')) return;
          }
          await ref.read(appLockEnabledProvider.notifier).set(v);
        },
      ),
    );
  }
}

/// "منع لقطات الشاشة": blocks screenshots and recording and hides the app in the
/// recent-apps list. Off by default.
class _SecureScreenRow extends ConsumerWidget {
  const _SecureScreenRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(secureScreenProvider);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: SwitchListTile(
        key: const ValueKey('secure-screen-switch'),
        contentPadding: EdgeInsets.zero,
        secondary: FaIcon(
          FontAwesomeIcons.eyeSlash,
          size: 18,
          color: AppColors.accent,
        ),
        title: const Text('منع لقطات الشاشة'),
        subtitle: Text(
          'يحمي أرقامك من التصوير ويخفي التطبيق في قائمة التطبيقات الأخيرة',
          style: TextStyle(fontSize: 11.5, color: AppColors.textLow),
        ),
        value: on,
        onChanged: (v) => ref.read(secureScreenProvider.notifier).set(v),
      ),
    );
  }
}

/// "شكل التطبيق": light (white, the default), dark (the original deep OLED
/// black) or navy (a softer dark). The whole app repaints in place.
class _VisualModeRow extends ConsumerWidget {
  const _VisualModeRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(visualModeProvider);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FaIcon(
                FontAwesomeIcons.palette,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'شكل التطبيق',
                  style: TextStyle(
                    color: AppColors.textHigh,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ModeChoice(
                  key: const ValueKey('visual-mode-light'),
                  label: 'فاتح',
                  // each swatch shows its own mode, whatever the current one
                  swatch: LightColors.bgPanel,
                  selected: mode == AppVisualMode.light,
                  onTap: () => ref
                      .read(visualModeProvider.notifier)
                      .set(AppVisualMode.light),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeChoice(
                  key: const ValueKey('visual-mode-deep'),
                  label: 'داكن',
                  swatch: DarkColors.bgDeep,
                  selected: mode == AppVisualMode.deep,
                  onTap: () => ref
                      .read(visualModeProvider.notifier)
                      .set(AppVisualMode.deep),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeChoice(
                  key: const ValueKey('visual-mode-calm'),
                  label: 'كحلي',
                  swatch: DarkColors.bgCalm,
                  selected: mode == AppVisualMode.calm,
                  onTap: () => ref
                      .read(visualModeProvider.notifier)
                      .set(AppVisualMode.calm),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeChoice extends StatelessWidget {
  const _ModeChoice({
    super.key,
    required this.label,
    required this.swatch,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color swatch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = selected ? AppColors.accent : AppColors.glassBorder;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.12)
              : Colors.transparent,
          border: Border.all(color: border, width: selected ? 1.4 : 1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            // The actual base colour of each mode, so the choice is visual.
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.glassBorderStrong),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.accent : AppColors.textMid,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            if (selected)
              FaIcon(
                FontAwesomeIcons.check,
                size: 13,
                color: AppColors.accent,
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  /// Unread count shown as a red pill before the chevron; hidden at 0.
  final int badge;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accent.withValues(alpha: 0.15),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.4),
                  ),
                ),
                child: FaIcon(icon, size: 16, color: AppColors.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: AppColors.textHigh,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (badge > 0) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.negative,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badge > 99 ? '99+' : '$badge',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              FaIcon(
                FontAwesomeIcons.chevronLeft,
                size: 14,
                color: AppColors.textLow,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DestructiveSettingsRow extends StatelessWidget {
  const _DestructiveSettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.negative.withValues(alpha: 0.15),
                  border: Border.all(
                    color: AppColors.negative.withValues(alpha: 0.4),
                  ),
                ),
                child: FaIcon(icon, size: 16, color: AppColors.negative),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.negative,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: AppColors.textLow,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              FaIcon(
                FontAwesomeIcons.chevronLeft,
                size: 14,
                color: AppColors.textLow,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
