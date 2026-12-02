import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/supabase_provider.dart';
import '../../../core/theme.dart';
import '../../../shared/audio_feedback.dart';
import '../../../shared/creator_chip.dart';
import '../../../shared/creator_filter.dart';
import '../../../shared/formatters.dart';
import '../../../shared/glass.dart';
import '../../../shared/transaction_details.dart';
import '../../../shared/logger.dart';
import '../../../shared/pdf_export.dart';
import '../../../shared/pdf_file_name.dart';
import '../../../shared/pending_dispatch.dart';
import '../../clients/data/clients_repository.dart';
import '../../clients/domain/client.dart';
import '../../clients/presentation/add_client_dialog.dart';
import '../../clients/presentation/party_letters_dialog.dart';
import '../../sub_users/domain/employee_permissions.dart';
import '../../clients/presentation/clients_providers.dart';
import '../../clients/presentation/saved_clients_dialog.dart';
import '../../companies/domain/company.dart';
import '../../companies/domain/exchange.dart';
import '../../companies/presentation/companies_providers.dart';
import '../../companies/presentation/no_account_notice.dart';
import '../../exchange_companies/presentation/exchange_companies_providers.dart';
import '../../employee_auth/presentation/employee_auth_providers.dart';
import '../../exchange_rates/domain/exchange_rates.dart';
import '../../exchange_rates/presentation/exchange_rates_providers.dart';
import '../../exchange_rates/presentation/lyd_method_selector.dart';
import '../../exchange_rates/presentation/rate_fields.dart';
import '../../treasury/presentation/treasury_providers.dart';
import '../../exchange_companies/presentation/exchange_companies_screen.dart'
    show AddExchangeCompanyDialog;
import '../../notifications/presentation/notifications_providers.dart';
import '../data/currency_buys_repository.dart';
import '../domain/currency_buy.dart';
import 'currency_buys_providers.dart';
import '../../../shared/request_id.dart';
import '../../../shared/top_message.dart';
import '../../../shared/libya_time.dart';

enum _PendingBuyKind { pending, execute }

/// The reference and value boxes share this height and text style.
const double _kFieldHeight = 48;
// a getter: the colour follows the light / dark mode
TextStyle get _kFieldTextStyle => TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w600,
  color: AppColors.textHigh,
);

/// The "no company" choice of the sender's company list: a merchant who gives
/// an account name and a code but no company. Chosen like any company; the
/// saved senders without a company are then listed under it.
const kNoCompany = '__no_company__';

/// The value of the sender's-company choice for a saved sender.
String _companyChoiceOf(String? company) =>
    (company ?? '').trim().isEmpty ? kNoCompany : company!.trim();

class CurrencyBuyScreen extends ConsumerStatefulWidget {
  const CurrencyBuyScreen({super.key});

  @override
  ConsumerState<CurrencyBuyScreen> createState() => _CurrencyBuyScreenState();
}

class _CurrencyBuyScreenState extends ConsumerState<CurrencyBuyScreen> {
  Client? _client;
  Company? _myCompany;
  Exchange? _exchange;
  String? _exchangeCompanyName;
  String? _senderCompany;
  String _senderCodeTyped = '';
  String? _senderCodeFor;

  final _usd = TextEditingController();
  final _rate = TextEditingController();

  /// How the dinars are paid (migration 0086).
  String _lydMethod = kLydCash;

  /// On credit (0091): what we paid now, and through which pocket. The rest
  /// we owe the sender chosen above.
  final _lydPaid = TextEditingController();
  String _paidPocket = kLydCash;
  final _reference = TextEditingController();

  bool _busy = false;

  /// The request id of the entry being saved, kept while the form is the same
  /// (see [_saveAndOpenBuyMessages]).
  String? _requestId;
  String? _requestSignature;
  int? _activeSection;
  bool _autoPicked = false;
  bool _executedExpanded = false;

  @override
  void initState() {
    super.initState();
    _rate.addListener(_onFormTyped);
    _usd.addListener(_onFormTyped);
    _reference.addListener(_onFormTyped);
  }

  void _onFormTyped() {
    if (mounted) setState(() {});
  }

  /// Enough to SAVE: the company choice, the saved sender and the dollar value.
  /// Neither the code nor the reference is required: a sender known by name
  /// only is as good as one known by code only, and not every merchant has a
  /// reference number.
  bool get _senderSaveable =>
      _senderCompany != null &&
      _client != null &&
      parseMoney(_usd.text) > 0 &&
      _buyRate > 0;

  /// The buy rate this entry is saved with (the administrator's last one for
  /// an employee who may not edit it), 0 when none.
  double get _buyRate => effectiveRate(
        _rate,
        ref.read(exchangeRatesProvider).valueOrNull,
        sell: false,
        book: _book,
      );

  /// The book of this purchase (0093): cash or bank dinars.
  String get _book => lydBookOf(_lydMethod, _paidPocket);

  /// Everything needed to save: my account and the sender. Only then the save
  /// button is ready.
  bool get _readyToSave => _accountComplete && _senderSaveable;

  @override
  void dispose() {
    _usd.removeListener(_onFormTyped);
    _rate.removeListener(_onFormTyped);
    _reference.removeListener(_onFormTyped);
    _usd.dispose();
    _lydPaid.dispose();
    _rate.dispose();
    _reference.dispose();
    super.dispose();
  }

  void _resetBuyForm() {
    _client = null;
    _senderCodeTyped = '';
    _senderCodeFor = null;
    _myCompany = null;
    _exchange = null;
    _exchangeCompanyName = null;
    _senderCompany = null;
    _usd.clear();
    _rate.clear();
    _lydMethod = kLydCash;
    _lydPaid.clear();
    _paidPocket = kLydCash;
    _reference.clear();
    _activeSection = null;
    _autoPicked = false; // a single account is filled in again
  }

  /// "دخول لحسابي" is filled: company, account (so its balance row) and, by
  /// the account itself, its code. An account without a code cannot be asked
  /// for one here.
  bool get _accountComplete =>
      _exchangeCompanyName != null && _myCompany != null && _exchange != null;

  void _showSenderBlocked() {
    if (!mounted) return;
    showTopSnackBar(
      context,
      const SnackBar(
        content: Text(
          'عذراً لا يمكن فتح الجهة المرسلة.\n'
          'عليك استكمال بيانات حسابك أولاً.',
        ),
      ),
    );
  }

  bool _validateBuyForm() {
    if (parseMoney(_usd.text) <= 0) {
      _snack('قيمة الدولار غير صحيحة');
      return false;
    }
    if (_myCompany == null || _exchange == null) {
      _snack('اختر شركتك وشركة الصرافة');
      return false;
    }
    if (_client == null) {
      _snack('اختر اسم حساب المرسل');
      return false;
    }
    return true;
  }

  Future<void> _saveDailyAndOpenMessages() async {
    if (_busy || !_validateBuyForm()) return;
    // the rate the database will save with, read now: a locked rate shown
    // since the morning may have been changed by the administrator
    final shownRate = _buyRate;
    ExchangeRates? rates;
    try {
      rates = await ref.refresh(exchangeRatesProvider.future);
    } catch (_) {
      rates = null;
    }
    if (!mounted) return;
    if (rates == null) {
      _snack('تعذّر جلب سعر الصرف. تحقق من الاتصال وحاول مرة أخرى.');
      return;
    }
    final rate = _buyRate;
    if (!rates.canEditBuy && shownRate > 0 && rate != shownRate) {
      _snack('غيّر المدير سعر الشراء إلى ${formatRate(rate)}. '
          'راجع الإجمالي بالدينار ثم احفظ.');
      return;
    }
    if (rate <= 0) {
      _snack(rates.canEditBuy
          ? 'اكتب سعر الصرف'
          : 'لم يحدد المدير سعر الشراء بعد. تواصل مع المدير.');
      return;
    }
    if (!rateInRange(rate)) {
      _snack('سعر الصرف غير معقول: يجب أن يكون بين 1 و 100 دينار للدولار.');
      return;
    }
    final lastBuy = rates.lastFor(sell: false, book: _book);
    if (rates.canEditBuy && rateLooksWrong(rate, lastBuy)) {
      final sure =
          await confirmUnusualRate(context, rate: rate, last: lastBuy!);
      if (!sure || !mounted) return;
    }
    // on credit (0091): we owe the sender, so one must be chosen
    if (lydOnCredit(_lydMethod) && _client == null) {
      _snack('الشراء بالآجل يُسجَّل على الجهة المرسلة: اخترها أولًا.');
      return;
    }
    final lyd = lydFor(parseMoney(_usd.text), rate);
    final partialPaid = parseMoney(_lydPaid.text);
    if (_lydMethod == kLydPartial && (partialPaid <= 0 || partialPaid >= lyd)) {
      _snack('اكتب ما دفعناه الآن: أكثر من صفر وأقل من '
          '${formatMoney(lyd)} د.ل');
      return;
    }
    await _saveAndOpenBuyMessages(kind: _PendingBuyKind.execute);
  }

  Future<void> _saveAndOpenBuyMessages({
    required _PendingBuyKind kind,
  }) async {
    // the same entry pressed again (the network dropped after the server saved
    // it) keeps its request id, so it is not saved a second time
    final signature = [
      _myCompany!.id,
      _exchange!.id,
      _client?.id,
      _client?.company,
      parseMoney(_usd.text),
      _buyRate,
      _fullReference,
      _lydMethod,
      _lydPaid.text,
      _paidPocket,
    ].join('|');
    if (_requestSignature != signature) {
      _requestSignature = signature;
      _requestId = newRequestId();
    }

    final payment = lydPaymentArgs(
      _lydMethod,
      partialPaid: parseMoney(_lydPaid.text),
      pocket: _paidPocket,
    );

    // kept from here: the form is locked while saving
    final myCompanyId = _myCompany!.id;
    setState(() => _busy = true);
    try {
      final repo = ref.read(currencyBuysRepositoryProvider);
      final saved = kind == _PendingBuyKind.pending
          ? await repo.createPending(
              myCompanyId: myCompanyId,
              exchangeId: _exchange!.id,
              clientId: _client?.id,
              clientFromAccount: _client?.company,
              usdAmount: parseMoney(_usd.text),
              rate: _buyRate,
              lydAmount: lydFor(parseMoney(_usd.text), _buyRate),
              reference: _fullReference,
            )
          : await repo.createDaily(
              myCompanyId: myCompanyId,
              exchangeId: _exchange!.id,
              clientId: _client?.id,
              clientFromAccount: _client?.company,
              usdAmount: parseMoney(_usd.text),
              rate: _buyRate,
              reference: _fullReference,
              lydMethod: payment.method,
              lydPaid: payment.paid,
              book: payment.book,
              requestId: _requestId,
            );
      _requestSignature = null;
      _requestId = null;

      await _persistSenderCode();

      if (kind == _PendingBuyKind.pending) {
        ref.invalidate(pendingBuysProvider);
      } else {
        ref.invalidate(exchangeRatesProvider);
        ref.invalidate(accountCostsProvider);
        ref.invalidate(accountBooksProvider);
        ref.invalidate(todayBuysProvider);
        ref.invalidate(archivedBuysProvider);
        ref.invalidate(allExchangesProvider);
        ref.invalidate(exchangesByCompanyProvider(myCompanyId));
      }

      final messages = _composeBuyMessages();
      await ref.read(pendingDispatchProvider.notifier).begin(
            PendingDispatch(
              kind: kind == _PendingBuyKind.pending
                  ? DispatchKind.buyPending
                  : DispatchKind.buyDaily,
              savedRecordId: saved.id,
              messages: messages,
              openedIndices: const <int>{},
              cardTitles: const ['للشركة المرسلة', 'لقسم الحسابات'],
              savedAt: DateTime.now(),
            ),
          );

      if (!mounted) return;
      playAlert();
      setState(_resetBuyForm);
      context.push('/messages-dispatch');
    } catch (e, st) {
      AppLogger.error(
        kind == _PendingBuyKind.pending
            ? 'currencyBuy.savePending'
            : 'currencyBuy.saveDaily',
        e,
        st,
      );
      if (mounted) _snack(friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _senderCodeStored => (_client?.code ?? '').trim().isNotEmpty;

  /// The letters this sender's reference always starts with (TRC ...), shown
  /// fixed in the reference field.
  String get _refPrefix => (_client?.refPrefix ?? '').trim();

  /// The reference to record: the fixed letters plus the number typed.
  String get _fullReference => fullReference(_refPrefix, _reference.text);

  /// The code to use for the selected sender: the stored (official) one, or
  /// the one just typed for a sender that has none yet.
  String get _effectiveSenderCode {
    if (_senderCodeStored) return _client!.code!.trim();
    if (_client != null && _senderCodeFor == _client!.id) {
      return _senderCodeTyped.trim();
    }
    return '';
  }

  /// First code typed for a sender without one becomes its official code.
  /// Never overwrites an existing code; a failure here must not fail the entry.
  Future<void> _persistSenderCode() async {
    final c = _client;
    if (c == null || _senderCodeStored) return;
    final code = _effectiveSenderCode;
    if (code.isEmpty) return;
    try {
      await ref.read(clientsRepositoryProvider).update(
            id: c.id,
            name: c.name,
            company: c.company,
            code: code,
          );
      ref.invalidate(clientsListProvider);
    } catch (e, st) {
      AppLogger.error('currencyBuy.persistSenderCode', e, st);
    }
  }

  List<String> _composeBuyMessages() {
    final amount = formatMoney(parseMoney(_usd.text));
    final exchangeCompany = _exchangeCompanyName ?? '—';
    // No company (a merchant known by account name / code): the line is left
    // out, not printed empty.
    final senderCompany =
        (_senderCompany == null || _senderCompany == kNoCompany)
            ? (_client?.company ?? '').trim()
            : _senderCompany!;
    // A sender saved by its code only is called "كود 5521": that is not an
    // account name, so the "حساب" line is left out (the code line says it).
    final savedName = (_client?.name ?? '').trim();
    final senderAccount = (savedName.isEmpty ||
            savedName == nameForCode((_client?.code ?? '').trim()))
        ? ''
        : savedName;
    // No code: the line is left out, not printed empty.
    final senderCode = _effectiveSenderCode;
    final myCompany = _myCompany?.name ?? '—';
    final myCode = (_exchange?.ourCode ?? '').trim();
    // No reference: the line is left out, not printed empty.
    final reference = _fullReference;

    final m1 = '🇹🇷 السادة شركة $exchangeCompany\n'
        'نرجوا منكم تأكيد الدخول\n'
        '${senderCompany.isEmpty ? '' : 'القادم من شركة * $senderCompany *\n'}'
        '${senderAccount.isEmpty ? '' : 'حساب : $senderAccount\n'}'
        '${senderCode.isEmpty ? '' : 'كود : $senderCode\n'}'
        '${reference.isEmpty ? '' : 'اشاري ( $reference )\n'}'
        '———————————————-\n'
        '🏦 لحساب: $myCompany\n'
        '${myCode.isEmpty ? '' : '🔢  كود: $myCode\n'}'
        '💵 المبلغ: ( $amount ) \$🇹🇷\n'
        '———————————————-\n'
        'مع خالص الشكر 🤝';

    final m2 = '‏يطلب تسجيل دخول ( $amount ) \$🇹🇷\n'
        '🧾في حسابنا لدى* $exchangeCompany *🇹🇷\n'
        '🏦 لحساب: $myCompany\n'
        '${myCode.isEmpty ? '' : '🔢  كود : $myCode\n'}'
        '———————————————-\n'
        '${senderCompany.isEmpty ? '' : 'مرسلة من شركة $senderCompany 🇹🇷\n'}'
        '${senderAccount.isEmpty ? '' : 'حساب : $senderAccount 🇹🇷\n'}'
        '${senderCode.isEmpty ? '' : '🔢  كود : $senderCode\n'}'
        '${reference.isEmpty ? '' : 'الرقم الإشاري : $reference\n'}'
        '———————————————-\n'
        'شاكر لكم حسن انتباهكم 🫡';

    return [m1, m2];
  }

  Future<bool?> _showBuyConfirmDialog({
    required double amountUsd,
  }) {
    final amountText = '${formatMoney(amountUsd)} \$';
    final tint = AppColors.positive;
    const title = 'تأكيد تنفيذ الشراء';
    const confirmLabel = 'تنفيذ';
    return showGlassDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: tint, width: 2),
                      color: tint.withValues(alpha: 0.10),
                    ),
                    child: FaIcon(
                      FontAwesomeIcons.circleCheck,
                      color: tint,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textHigh,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textMid,
                        height: 1.5,
                      ),
                      children: [
                        const TextSpan(
                          text: 'هل تريد إتمام عملية الشراء بقيمة ',
                        ),
                        TextSpan(
                          text: amountText,
                          style: TextStyle(
                            color: tint,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const TextSpan(text: ' ؟'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Divider(color: AppColors.glassBorder, height: 1),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      icon: const FaIcon(
                        FontAwesomeIcons.circleXmark,
                        size: 14,
                      ),
                      label: const Text('إلغاء'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.negative,
                        side: BorderSide(
                          color: AppColors.negative.withValues(alpha: 0.6),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      icon: const FaIcon(
                        FontAwesomeIcons.circleCheck,
                        size: 14,
                      ),
                      label: Text(confirmLabel),
                      style: FilledButton.styleFrom(
                        backgroundColor: tint,
                        foregroundColor: AppColors.onAccent,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmExecuteBuy() async {
    if (_busy || !_validateBuyForm()) return;
    final ok = await _showBuyConfirmDialog(
      amountUsd: parseMoney(_usd.text),
    );
    if (ok != true || !mounted) return;
    await _saveDailyAndOpenMessages();
  }

  void _snack(String text) {
    if (!mounted) return;
    showTopSnackBar(context, SnackBar(content: Text(text)));
  }

  Future<void> _exportDailyPdf(List<CurrencyBuy> rows) async {
    if (rows.isEmpty) {
      _snack('لا توجد سجلات للتصدير');
      return;
    }
    try {
      final companies = ref.read(companiesListProvider).value ?? const [];
      final exchanges = ref.read(allExchangesProvider).value ?? const [];
      final clients = ref.read(clientsListProvider).value ?? const [];
      final companyNameById = <String, String>{
        for (final c in companies) c.id: c.name,
      };
      final exchangeById = <String, Exchange>{
        for (final e in exchanges) e.id: e,
      };
      final clientById = <String, Client>{
        for (final c in clients) c.id: c,
      };

      final user = ref.read(supabaseClientProvider).auth.currentUser;
      final meta = user?.userMetadata ?? const <String, dynamic>{};
      final exportedBy =
          (meta['full_name'] as String?)?.trim().isNotEmpty == true
              ? meta['full_name'] as String
              : (meta['name'] as String?)?.trim().isNotEmpty == true
                  ? meta['name'] as String
                  : (user?.email ?? 'admin');

      final pdf = await PdfExport.load();
      String? notif;
      try {
        final n = await ref.read(latestNotificationProvider.future);
        notif = n?.body;
      } catch (_) {
        notif = null;
      }
      final employeeName =
          ref.read(currentEmployeeProvider).value?.employeeName;
      final bytes = await pdf.buildDailyBuysReport(
        rows: rows,
        companyNameById: companyNameById,
        exchangeById: exchangeById,
        clientById: clientById,
        notificationText: notif,
        exportedBy: exportedBy,
        employeeName: employeeName,
      );
      await PdfExport.sharePdf(
        bytes,
        pdfFileName(
          'سجل شراء الحوالات اليوم',
          who: employeeName == null ? null : 'الموظف $employeeName',
        ),
      );
    } catch (e, st) {
      AppLogger.error('currencyBuy.exportDailyPdf', e, st);
      _snack(friendlyError(e));
    }
  }

  void _onExchangeCompanyChanged(String? name) {
    setState(() {
      _exchangeCompanyName = name;
      _myCompany = null;
      _exchange = null;
    });
    // A single account under this company: pick it (and so fill the account
    // name and code) without another tap.
    if (name == null) return;
    final matches = (ref.read(allExchangesProvider).value ?? const <Exchange>[])
        .where((e) => e.name == name)
        .toList();
    if (matches.length != 1) return;
    final companies =
        ref.read(companiesListProvider).value ?? const <Company>[];
    for (final c in companies) {
      if (c.id == matches.first.companyId) {
        setState(() {
          _myCompany = c;
          _exchange = matches.first;
        });
        break;
      }
    }
  }

  Future<void> _openAddClientDialog() async {
    await showGlassDialog<void>(
      context: context,
      builder: (_) => AddClientDialog(
        onSaved: () => ref.invalidate(clientsListProvider),
      ),
    );
    if (!mounted) return;
    final updated = await ref.read(clientsListProvider.future);
    if (!mounted) return;
    if (updated.isNotEmpty) {
      setState(() {
        _client = updated.first;
        _senderCompany = _companyChoiceOf(updated.first.company);
      });
    }
  }

  Future<void> _openAddExchangeCompanyDialog() async {
    await showGlassDialog<void>(
      context: context,
      builder: (_) => AddExchangeCompanyDialog(
        onSaved: () => ref.invalidate(exchangeCompaniesListProvider),
      ),
    );
    if (!mounted) return;
    final updated = [
      for (final c in await ref.read(exchangeCompaniesListProvider.future))
        if (c.isMine) c,
    ];
    if (!mounted) return;
    if (updated.isNotEmpty) {
      _onExchangeCompanyChanged(updated.first.name);
    }
  }

  /// Opens the selected sender to set or change the letters its references
  /// start with, then takes the saved version back into the form.
  Future<void> _editSenderLetters() async {
    final c = _client;
    if (c == null) return;
    if (ref.read(isEmployeeProvider)) {
      // an employee granted the permission changes the letters only
      final letters = await showPartyLettersDialog(
        context,
        initial: _refPrefix,
        party: c.name,
      );
      if (letters == null || !mounted) return;
      try {
        await ref
            .read(clientsRepositoryProvider)
            .setPartyLetters(c.id, letters);
        ref.invalidate(clientsListProvider);
      } catch (e, st) {
        AppLogger.error('currencyBuy.setPartyLetters', e, st);
        if (mounted) _snack(friendlyError(e));
        return;
      }
    } else {
      await showGlassDialog<void>(
        context: context,
        builder: (_) => AddClientDialog(
          existing: c,
          onSaved: () => ref.invalidate(clientsListProvider),
        ),
      );
    }
    if (!mounted) return;
    final list = await ref.read(clientsListProvider.future);
    final fresh = list.where((x) => x.id == c.id).firstOrNull;
    if (fresh != null && mounted) setState(() => _client = fresh);
  }

  Future<void> _openSavedClientsDialog() async {
    final picked = await showGlassDialog<Client>(
      context: context,
      builder: (_) => const SavedClientsDialog(),
    );
    if (picked != null && mounted) {
      setState(() {
        _client = picked;
        _senderCompany = _companyChoiceOf(picked.company);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientsAsync = ref.watch(clientsListProvider);
    final companiesAsync = ref.watch(companiesListProvider);
    // only MY exchange companies: a customer's company is never offered here
    final exchangeCompaniesAsync = ref.watch(myExchangeCompaniesProvider);
    final allExchangesAsync = ref.watch(allExchangesProvider);
    final dailyAsync = ref.watch(todayBuysProvider);

    // Exactly one account in total: fill the company, account and code as
    // soon as the screen opens (and again after each save) and go straight
    // to the sender section. With several accounts nothing is chosen for me.
    final loadedExchanges = allExchangesAsync.value;
    final loadedCompanies = companiesAsync.value;
    final loadedExchangeCompanies = exchangeCompaniesAsync.value;
    if (!_autoPicked &&
        loadedExchanges != null &&
        loadedCompanies != null &&
        loadedExchangeCompanies != null) {
      _autoPicked = true;
      if (_exchange == null && _exchangeCompanyName == null) {
        final names = {for (final ec in loadedExchangeCompanies) ec.name};
        final mine =
            loadedExchanges.where((e) => names.contains(e.name)).toList();
        if (mine.length == 1) {
          final only = mine.first;
          Company? owner;
          for (final c in loadedCompanies) {
            if (c.id == only.companyId) {
              owner = c;
              break;
            }
          }
          if (owner != null) {
            final company = owner;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _exchange != null) return;
              setState(() {
                _exchangeCompanyName = only.name;
                _myCompany = company;
                _exchange = only;
                // the containers stay closed: they open only when tapped
              });
            });
          }
        }
      }
    }

    // nothing on the form changes while it is being saved
    return AbsorbPointer(
      absorbing: _busy,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
            16, contentTopPadding(context), 16, contentBottomPadding(context)),
        children: [
          _CollapsibleSection(
            color: AppColors.positive,
            header: _AccentSectionTitle(
              text: 'شراء لحسابي',
              color: AppColors.positive,
              icon: FontAwesomeIcons.userTie,
            ),
            expanded: _activeSection == 1,
            onToggle: () => setState(
              () => _activeSection = _activeSection == 1 ? null : 1,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LabeledField(
                  label: 'اسم الشركة',
                  child: exchangeCompaniesAsync.when(
                    skipLoadingOnReload: true,
                    skipError: true,
                    data: (items) {
                      if (items.isEmpty) {
                        return _EmptyExchangeCompaniesState(
                          onAdd: _openAddExchangeCompanyDialog,
                        );
                      }
                      if (allExchangesAsync.isLoading &&
                          !allExchangesAsync.hasValue) {
                        return const LinearProgressIndicator();
                      }
                      // Only companies where I actually hold an account
                      // (an exchange with the same name), sorted by name.
                      final accountNames = {
                        for (final e
                            in allExchangesAsync.value ?? const <Exchange>[])
                          e.name,
                      };
                      final names = items
                          .map((ec) => ec.name)
                          .where(accountNames.contains)
                          .toSet()
                          .toList()
                        ..sort();
                      if (names.isEmpty) {
                        return NoAccountNotice(
                          exchanges: allExchangesAsync,
                          exchangeCompanyNames: [
                            for (final ec in items) ec.name
                          ],
                        );
                      }
                      final liveValue = names.contains(_exchangeCompanyName)
                          ? _exchangeCompanyName
                          : null;
                      if (liveValue == null && _exchangeCompanyName != null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _onExchangeCompanyChanged(null);
                        });
                      }
                      return DropdownButtonFormField<String>(
                        value: liveValue,
                        isExpanded: true,
                        decoration: InputDecoration(
                          hintText: 'اسم الشركة',
                          suffixIcon: _IconBox(
                            FontAwesomeIcons.building,
                            color: AppColors.warning,
                          ),
                        ),
                        items: names
                            .map((n) => DropdownMenuItem<String>(
                                  value: n,
                                  child: Text(n),
                                ))
                            .toList(),
                        onChanged: _onExchangeCompanyChanged,
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text(friendlyError(e)),
                  ),
                ),
                const SizedBox(height: 12),
                _LabeledField(
                  label: 'اسم حسابي',
                  child: companiesAsync.when(
                    skipLoadingOnReload: true,
                    skipError: true,
                    data: (companies) {
                      final allExchanges =
                          allExchangesAsync.value ?? const <Exchange>[];
                      final filteredExchanges = _exchangeCompanyName == null
                          ? const <Exchange>[]
                          : allExchanges
                              .where((e) => e.name == _exchangeCompanyName)
                              .toList();
                      final filteredCompanies = <Company>[];
                      for (final ex in filteredExchanges) {
                        for (final c in companies) {
                          if (c.id == ex.companyId &&
                              !filteredCompanies.contains(c)) {
                            filteredCompanies.add(c);
                            break;
                          }
                        }
                      }
                      final liveCompany =
                          filteredCompanies.any((x) => x == _myCompany)
                              ? _myCompany
                              : null;
                      if (liveCompany == null && _myCompany != null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            setState(() {
                              _myCompany = null;
                              _exchange = null;
                            });
                          }
                        });
                      }
                      return DropdownButtonFormField<Company>(
                        value: liveCompany,
                        isExpanded: true,
                        decoration: InputDecoration(
                          hintText: _exchangeCompanyName == null
                              ? 'اختر شركة الصرافة أولاً'
                              : 'اسم الحساب',
                          suffixIcon: _IconBox(
                            FontAwesomeIcons.wallet,
                            color: AppColors.warning,
                          ),
                        ),
                        items: filteredCompanies
                            .map((c) => DropdownMenuItem<Company>(
                                  value: c,
                                  child: Text(c.name),
                                ))
                            .toList(),
                        onChanged: _exchangeCompanyName == null
                            ? null
                            : (c) {
                                Exchange? matched;
                                for (final ex in filteredExchanges) {
                                  if (c != null && ex.companyId == c.id) {
                                    matched = ex;
                                    break;
                                  }
                                }
                                setState(() {
                                  _myCompany = c;
                                  _exchange = matched;
                                });
                              },
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text(friendlyError(e)),
                  ),
                ),
                const SizedBox(height: 12),
                _LabeledField(
                  label: 'رقم حسابي',
                  child: TextField(
                    readOnly: true,
                    controller: TextEditingController(
                      text: _exchange?.ourCode ?? '',
                    ),
                    decoration: InputDecoration(
                      hintText: 'كود الحساب',
                      suffixIcon: _IconBox(
                        FontAwesomeIcons.user,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _CollapsibleSection(
            color: AppColors.accent,
            header: _AccentSectionTitle(
              text: 'الجهة المرسلة',
              color: AppColors.accent,
              icon: FontAwesomeIcons.paperPlane,
            ),
            // Never open while "دخول لحسابي" is incomplete, even if the header
            // is tapped by hand.
            expanded: _activeSection == 2 && _accountComplete,
            onToggle: () {
              if (_activeSection == 2) {
                setState(() => _activeSection = null);
                return;
              }
              if (!_accountComplete) {
                _showSenderBlocked();
                return;
              }
              setState(() => _activeSection = 2);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ref.watch(isEmployeeProvider) &&
                    ref.watch(canProvider(kPermClientsAdd))) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const ValueKey('employee-add-party'),
                      onPressed: _openAddClientDialog,
                      icon: const FaIcon(FontAwesomeIcons.userPlus, size: 14),
                      label: const Text('إضافة جهة جديدة'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        side: BorderSide(
                          color: AppColors.accent.withValues(alpha: 0.5),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (!ref.watch(isEmployeeProvider)) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _openSavedClientsDialog,
                      icon: const FaIcon(
                        FontAwesomeIcons.bookmark,
                        size: 14,
                      ),
                      label: const Text('الجهات المحفوظة'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        side: BorderSide(
                          color: AppColors.accent.withValues(alpha: 0.5),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                _LabeledField(
                  label: 'الشركة المرسلة',
                  child: clientsAsync.when(
                    skipLoadingOnReload: true,
                    skipError: true,
                    data: (clients) {
                      if (clients.isEmpty) {
                        return _EmptyClientsState(
                          onAdd: _openAddClientDialog,
                        );
                      }
                      final companyNames = [
                        if (clients
                            .any((c) => (c.company ?? '').trim().isEmpty))
                          kNoCompany,
                        ...(<String>{}..addAll(clients
                            .where((c) =>
                                c.company != null && c.company!.isNotEmpty)
                            .map((c) => c.company!)))
                      ];
                      final liveValue = companyNames.contains(_senderCompany)
                          ? _senderCompany
                          : null;
                      if (liveValue == null && _senderCompany != null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            setState(() {
                              _senderCompany = null;
                              _client = null;
                            });
                          }
                        });
                      }
                      return DropdownButtonFormField<String>(
                        value: liveValue,
                        isExpanded: true,
                        decoration: InputDecoration(
                          hintText: 'اسم الشركة المرسلة',
                          suffixIcon: _IconBox(
                            FontAwesomeIcons.building,
                            color: AppColors.accent,
                          ),
                        ),
                        items: companyNames
                            .map((n) => DropdownMenuItem<String>(
                                  value: n,
                                  child:
                                      Text(n == kNoCompany ? 'بدون شركة' : n),
                                ))
                            .toList(),
                        onChanged: (n) => setState(() {
                          _senderCompany = n;
                          _client = null;
                        }),
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text(friendlyError(e)),
                  ),
                ),
                const SizedBox(height: 12),
                _LabeledField(
                  label: 'اسم حساب المرسل',
                  child: clientsAsync.when(
                    skipLoadingOnReload: true,
                    skipError: true,
                    data: (clients) {
                      final filtered = _senderCompany == null
                          ? const <Client>[]
                          : clients
                              .where((c) =>
                                  _companyChoiceOf(c.company) == _senderCompany)
                              .toList();
                      final liveValue =
                          filtered.any((x) => x == _client) ? _client : null;
                      if (liveValue == null && _client != null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) setState(() => _client = null);
                        });
                      }
                      return DropdownButtonFormField<Client>(
                        value: liveValue,
                        isExpanded: true,
                        decoration: InputDecoration(
                          hintText: _senderCompany == null
                              ? 'اختر الشركة المرسلة أولاً'
                              : 'اسم حساب المرسل',
                          suffixIcon: _IconBox(
                            FontAwesomeIcons.wallet,
                            color: AppColors.accent,
                          ),
                        ),
                        items: filtered
                            .map((c) => DropdownMenuItem<Client>(
                                  value: c,
                                  child: Text(c.name),
                                ))
                            .toList(),
                        onChanged: _senderCompany == null
                            ? null
                            : (c) => setState(() => _client = c),
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text(friendlyError(e)),
                  ),
                ),
                const SizedBox(height: 12),
                _LabeledField(
                  label: 'كود حساب المرسل',
                  // A stored code is official and locked. Only a sender with no
                  // code yet may have one typed — once, saved with the entry.
                  child: TextFormField(
                    key: ValueKey('sender-code-${_client?.id}'),
                    initialValue: _client?.code ?? '',
                    readOnly: _client == null || _senderCodeStored,
                    onChanged: (v) {
                      setState(() {
                        _senderCodeTyped = v;
                        _senderCodeFor = _client?.id;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: _client == null
                          ? 'كود حساب المرسل'
                          : (_senderCodeStored
                              ? 'كود رسمي — لا يمكن تعديله'
                              : 'كود المرسل (اختياري)'),
                      suffixIcon: _IconBox(
                        _senderCodeStored
                            ? FontAwesomeIcons.lock
                            : FontAwesomeIcons.user,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Two identical boxes side by side: same width, same height,
                // text centred. No icons: they only squeeze the value.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _LabeledField(
                        label: 'الرقم الإشاري',
                        // A pencil beside the label sets this sender's fixed
                        // letters (TRC ...) without leaving the form.
                        trailing: (_client == null ||
                                !ref.watch(canProvider(kPermPartyLetters)))
                            ? null
                            : Tooltip(
                                message: _refPrefix.isEmpty
                                    ? 'إضافة حروف ثابتة للإشاري'
                                    : 'تعديل الحروف الثابتة للإشاري',
                                child: InkWell(
                                  key: const ValueKey('ref-prefix-edit'),
                                  onTap: _editSenderLetters,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: EdgeInsets.all(5),
                                    child: FaIcon(
                                      FontAwesomeIcons.penToSquare,
                                      size: 13,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ),
                              ),
                        child: SizedBox(
                          height: _kFieldHeight,
                          child: TextField(
                            controller: _reference,
                            expands: true,
                            minLines: null,
                            maxLines: null,
                            textAlign: TextAlign.center,
                            textAlignVertical: TextAlignVertical.center,
                            style: _kFieldTextStyle,
                            // The sender's fixed letters stay in front; only the
                            // changing number is typed.
                            decoration: InputDecoration(
                              hintText: _refPrefix.isEmpty
                                  ? 'الإشاري (اختياري)'
                                  : 'الرقم (اختياري)',
                              hintMaxLines: 1,
                              prefixText:
                                  _refPrefix.isEmpty ? null : _refPrefix,
                              prefixStyle: _kFieldTextStyle.copyWith(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _LabeledField(
                        label: 'القيمة \$',
                        child: SizedBox(
                          height: _kFieldHeight,
                          child: TextField(
                            controller: _usd,
                            keyboardType: TextInputType.number,
                            expands: true,
                            minLines: null,
                            maxLines: null,
                            textAlign: TextAlign.center,
                            textAlignVertical: TextAlignVertical.center,
                            style: _kFieldTextStyle.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'القيمة بالدولار',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                RateFields(
                  controller: _rate,
                  usd: parseMoney(_usd.text),
                  rates: ref.watch(exchangeRatesProvider).valueOrNull,
                  sell: false,
                  enabled: true,
                  onDisabledTap: () {},
                  height: _kFieldHeight,
                  textStyle: _kFieldTextStyle,
                  book: _book,
                  // the cost after this purchase, in its book (0093)
                  accountCost: _exchange == null
                      ? null
                      : ref
                          .watch(accountBooksProvider)
                          .valueOrNull?[_exchange!.id]
                          ?.of(_book)
                          .costRate,
                  accountBalance: _exchange == null
                      ? null
                      : ref
                          .watch(accountBooksProvider)
                          .valueOrNull?[_exchange!.id]
                          ?.of(_book)
                          .balance,
                ),
                const SizedBox(height: 10),
                LydMethodSelector(
                  value: _lydMethod,
                  sell: false,
                  onChanged: (m) => setState(() => _lydMethod = m),
                  allowCredit: true,
                  paidController: _lydPaid,
                  pocket: _paidPocket,
                  onPocketChanged: (p) => setState(() => _paidPocket = p),
                  onPaidChanged: () => setState(() {}),
                  total: _buyRate > 0
                      ? lydFor(parseMoney(_usd.text), _buyRate)
                      : null,
                ),
                if (lydOnCredit(_lydMethod) && _client == null)
                  Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'الشراء بالآجل يُسجَّل على الجهة المرسلة: اخترها أولًا.',
                      style: TextStyle(fontSize: 12, color: AppColors.warning),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('save-buy'),
              // Active (bright) only when my account and the sender are filled.
              onPressed: (_readyToSave && !_busy) ? _confirmExecuteBuy : null,
              icon: const FaIcon(
                FontAwesomeIcons.paperPlane,
                size: 14,
              ),
              label: Text(_busy ? '...' : 'حفظ'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.positive,
                foregroundColor: AppColors.onAccent,
                disabledBackgroundColor: AppColors.glassFillStrong,
                disabledForegroundColor: AppColors.textDim,
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: const TextStyle(
                  fontFamily: 'Almarai',
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _CollapsibleSection(
            header: Row(children: [
              Expanded(
                child: _AccentSectionTitle(
                  text: 'شراء منفذ',
                  color: AppColors.positive,
                  icon: FontAwesomeIcons.circleCheck,
                ),
              ),
              IconButton(
                tooltip: 'تصدير PDF',
                icon: const FaIcon(FontAwesomeIcons.filePdf, size: 16),
                onPressed: () => _exportDailyPdf(dailyAsync.value ?? const []),
              ),
              if (!_executedExpanded)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: _CountBadge(
                    count: dailyAsync.value?.length ?? 0,
                    color: AppColors.positive,
                  ),
                ),
            ]),
            expanded: _executedExpanded,
            onToggle: () =>
                setState(() => _executedExpanded = !_executedExpanded),
            child: dailyAsync.when(
              skipLoadingOnReload: true,
              skipError: true,
              data: (rows) => _DailyBuysTable(rows: rows),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(friendlyError(e)),
            ),
          ),
          const SizedBox(height: 16),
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

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.color});
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        '($count)',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CollapsibleSection extends StatelessWidget {
  const _CollapsibleSection({
    required this.header,
    required this.child,
    required this.expanded,
    required this.onToggle,
    this.color,
  });

  final Widget header;
  final Widget child;
  final bool expanded;
  final VoidCallback onToggle;

  /// Optional tint that sets this section apart from its neighbour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      fill: color?.withValues(alpha: 0.16) ?? AppColors.glassFill,
      border: color?.withValues(alpha: 0.55) ?? AppColors.glassBorder,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Row(
              children: [
                Expanded(child: header),
                FaIcon(
                  expanded
                      ? FontAwesomeIcons.chevronUp
                      : FontAwesomeIcons.chevronDown,
                  size: 14,
                  color: AppColors.textLow,
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: expanded ? child : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _AccentSectionTitle extends StatelessWidget {
  const _AccentSectionTitle({
    required this.text,
    required this.color,
    required this.icon,
  });

  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        FaIcon(icon, color: color, size: 16),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textHigh,
            ),
          ),
        ),
        Container(
          width: 3,
          height: 18,
          margin: const EdgeInsetsDirectional.only(start: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.child,
    this.trailing,
  });
  final String label;
  final Widget child;

  /// A small action on the label line, beside the label (outside the box).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      style: TextStyle(
        fontSize: 12,
        color: AppColors.textMid,
        fontWeight: FontWeight.w500,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
          child: trailing == null
              ? text
              : Row(children: [text, const SizedBox(width: 6), trailing!]),
        ),
        child,
      ],
    );
  }
}

/// Empty-state for the "الشركة المرسلة" clients dropdown when the admin
/// has no clients saved. Employees can't insert clients (RLS blocks).
class _EmptyClientsState extends ConsumerWidget {
  const _EmptyClientsState({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isEmployeeProvider) &&
        !ref.watch(canProvider(kPermClientsAdd))) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.glassFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(
          children: [
            FaIcon(
              FontAwesomeIcons.circleInfo,
              size: 14,
              color: AppColors.textLow,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'لا توجد جهات مرسلة محفوظة. تواصل مع المدير لإضافتها.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textMid,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onAdd,
        icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
        label: const Text('إضافة عميل جديد'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accent,
          side: BorderSide(color: AppColors.accent.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}

/// Empty-state for the "اسم الشركة" dropdown when the admin has no
/// exchange_companies saved. Employees can't insert exchange_companies
/// (RLS blocks), so they see a hint instead of the "+" button.
class _EmptyExchangeCompaniesState extends ConsumerWidget {
  const _EmptyExchangeCompaniesState({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isEmployeeProvider)) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.glassFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(
          children: [
            FaIcon(
              FontAwesomeIcons.circleInfo,
              size: 14,
              color: AppColors.textLow,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'لا توجد شركات صرافة. تواصل مع المدير لإضافتها.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textMid,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onAdd,
        icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
        label: const Text('إضافة شركة صرافة جديدة'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accent,
          side: BorderSide(color: AppColors.accent.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox(this.icon, {Color? color}) : _color = color;
  final IconData icon;
  // the default follows the light / dark mode
  final Color? _color;
  Color get color => _color ?? AppColors.accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.glassFill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: FaIcon(icon, size: 14, color: color),
      ),
    );
  }
}

class _DailyBuysTable extends ConsumerStatefulWidget {
  const _DailyBuysTable({required this.rows});
  final List<CurrencyBuy> rows;

  @override
  ConsumerState<_DailyBuysTable> createState() => _DailyBuysTableState();
}

class _DailyBuysTableState extends ConsumerState<_DailyBuysTable> {
  String _filter = kCreatorAll;

  @override
  Widget build(BuildContext context) {
    final clients = ref.watch(clientsListProvider);
    final companies = ref.watch(companiesListProvider);
    final clientById = <String, Client>{
      for (final c in (clients.value ?? const <Client>[])) c.id: c,
    };
    final companyById = <String, String>{
      for (final c in (companies.value ?? const <Company>[])) c.id: c.name,
    };
    final tf = LibyaDateFormat('HH:mm');
    String fmt(DateTime t) => tf.format(_tripoliTime(t));
    final visible = widget.rows
        .where((b) => creatorPasses(_filter, b.createdByEmployeeId))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CreatorFilter<CurrencyBuy>(
          selected: _filter,
          onChanged: (v) => setState(() => _filter = v),
          rows: widget.rows,
          amountOf: (b) => b.netAmount,
          creatorOf: (b) => b.createdByEmployeeId,
          amountColor: AppColors.positive,
        ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('لا توجد عمليات منفذة'),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              showCheckboxColumn: false,
              columns: const [
                DataColumn(label: Text('من شركة')),
                DataColumn(label: Text('المرسل')),
                DataColumn(label: Text('القيمة')),
                DataColumn(label: Text('السعر')),
                DataColumn(label: Text('بالدينار')),
                DataColumn(label: Text('في حسابي')),
                DataColumn(label: Text('التوقيت')),
                DataColumn(label: Text('المنفّذ')),
              ],
              rows: visible
                  .map((b) => DataRow(
                          onSelectChanged: (_) =>
                              showCurrencyBuyDetails(context, ref, buy: b),
                          cells: [
                            DataCell(Text(
                              clientById[b.clientId]?.company ??
                                  b.clientFromAccount ??
                                  '—',
                            )),
                            DataCell(Text(
                              clientById[b.clientId]?.name ?? '—',
                            )),
                            DataCell(Text(
                              b.isCancelled
                                  ? '\$${formatMoney(b.usdAmount)} ملغاة'
                                  : '\$${formatMoney(b.usdAmount)}',
                              style: TextStyle(
                                color: b.isCancelled
                                    ? AppColors.cancelled
                                    : AppColors.positive,
                                fontWeight: FontWeight.w700,
                              ),
                            )),
                            DataCell(Text(
                              b.rate == null ? '—' : formatRate(b.rate!),
                            )),
                            DataCell(Text(
                              b.lydAmount == null
                                  ? '—'
                                  : '${formatMoney(b.lydAmount!)} د.ل',
                              style: TextStyle(
                                color: b.isCancelled
                                    ? AppColors.cancelled
                                    : AppColors.textHigh,
                              ),
                            )),
                            DataCell(Text(companyById[b.myCompanyId] ?? '—')),
                            DataCell(Text(fmt(b.createdAt))),
                            DataCell(CreatorChip(
                              createdByEmployeeId: b.createdByEmployeeId,
                            )),
                          ]))
                  .toList(),
            ),
          ),
      ],
    );
  }
}

DateTime _tripoliTime(DateTime t) => t.toUtc().add(const Duration(hours: 2));
