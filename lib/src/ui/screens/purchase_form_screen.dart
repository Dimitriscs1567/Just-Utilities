import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/shared/local_date.dart';
import '../../models/stocks/purchase.dart';
import '../../models/stocks/stock.dart';
import '../../providers/shared/formats_providers.dart';
import '../../providers/shared/today_providers.dart';
import '../../providers/stocks/stock_actions.dart';
import '../../providers/stocks/stocks_providers.dart';
import '../../utils/formatting.dart';
import '../../utils/ids.dart';
import '../widgets/shared/centered_list_view.dart';
import '../widgets/shared/confirm_dialog.dart';
import '../widgets/shared/empty_state.dart';

/// Adds a purchase to a stock, or edits one ([purchaseId]).
class PurchaseFormScreen extends ConsumerWidget {
  const PurchaseFormScreen({required this.stockId, this.purchaseId, super.key});

  final int stockId;
  final int? purchaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holdings = ref.watch(holdingsProvider).value;
    if (holdings == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final holding = holdings.where((h) => h.stock.id == stockId).firstOrNull;
    final purchase = purchaseId == null
        ? null
        : holding?.purchases
              .map((result) => result.purchase)
              .where((purchase) => purchase.id == purchaseId)
              .firstOrNull;
    if (holding == null || (purchaseId != null && purchase == null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Stocks')),
        body: EmptyState(
          icon: Icons.search_off,
          title: holding == null
              ? "This stock isn't here"
              : "This purchase isn't here",
          message: 'It may have been deleted.',
          action: FilledButton(
            onPressed: () =>
                context.go(holding == null ? '/stocks' : '/stocks/$stockId'),
            child: const Text('Go back'),
          ),
        ),
      );
    }
    return _PurchaseForm(
      key: ValueKey(purchaseId),
      stock: holding.stock,
      purchase: purchase,
    );
  }
}

class _PurchaseForm extends ConsumerStatefulWidget {
  const _PurchaseForm({required this.stock, this.purchase, super.key});

  final Stock stock;
  final Purchase? purchase;

  @override
  ConsumerState<_PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends ConsumerState<_PurchaseForm> {
  final _formKey = GlobalKey<FormState>();

  /// The purchase's uuid; an edited purchase keeps its own.
  late final _uuid = widget.purchase?.uuid ?? newUuid();
  late final LocalDate _initialDate;
  late final String _initialAmount;
  late final String _initialShares;
  late LocalDate _date;
  late final TextEditingController _amount;
  late final TextEditingController _shares;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final formats = ref.read(formatsProvider);
    final purchase = widget.purchase;
    _initialDate = purchase?.date ?? ref.read(todayProvider);
    _initialAmount = purchase == null ? '' : formats.input(purchase.amount);
    _initialShares = purchase == null ? '' : formats.input(purchase.shares);
    _date = _initialDate;
    _amount = TextEditingController(text: _initialAmount)
      ..addListener(_changed);
    _shares = TextEditingController(text: _initialShares)
      ..addListener(_changed);
  }

  @override
  void dispose() {
    _amount.dispose();
    _shares.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  bool get _dirty =>
      _date != _initialDate ||
      _amount.text != _initialAmount ||
      _shares.text != _initialShares;

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(1970),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (picked != null) setState(() => _date = LocalDate.fromDateTime(picked));
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final stock = widget.stock;
    await ref
        .read(stockActionsProvider)
        .savePurchase(
          Purchase(
            id: widget.purchase?.id,
            uuid: _uuid,
            stockId: stock.id!,
            date: _date,
            amount: parseDecimal(_amount.text)!,
            shares: parseDecimal(_shares.text)!,
          ),
          stock,
        );
    if (mounted) context.pop();
  }

  Future<void> _confirmLeave() async {
    if (await confirmDiscard(context) && mounted) context.pop();
  }

  String? _positive(String? text, String missing) {
    if (text == null || text.trim().isEmpty) return missing;
    final value = parseDecimal(text);
    if (value == null) return 'Enter a number, like 530.92';
    if (value <= 0) return 'Enter a number above zero';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = ref.watch(formatsProvider);
    final stock = widget.stock;
    final amount = parseDecimal(_amount.text);
    final shares = parseDecimal(_shares.text);
    final price = amount != null && shares != null && amount > 0 && shares > 0
        ? amount / shares
        : null;
    final numbers = [FilteringTextInputFormatter.allow(RegExp(r"[0-9.,\s']"))];
    const keyboard = TextInputType.numberWithOptions(decimal: true);

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.maybePop(context)),
          title: Text(
            widget.purchase == null
                ? 'New ${stock.ticker} purchase'
                : 'Edit ${stock.ticker} purchase',
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: CenteredListView(
              children: [
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Date',
                      prefixIcon: Icon(Icons.calendar_today_outlined),
                    ),
                    child: Text(formats.date(_date)),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amount,
                  keyboardType: keyboard,
                  inputFormatters: numbers,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText:
                        'Amount (${formats.currencySymbol(stock.currency)})',
                  ),
                  validator: (text) => _positive(text, 'Enter the amount'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _shares,
                  keyboardType: keyboard,
                  inputFormatters: numbers,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  decoration: const InputDecoration(labelText: 'Shares'),
                  validator: (text) => _positive(text, 'Enter the shares'),
                ),
                const SizedBox(height: 16),
                if (price != null)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Text(
                        'Price per share: '
                        '${formats.money(price, stock.currency)} '
                        '(amount ÷ shares)',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
