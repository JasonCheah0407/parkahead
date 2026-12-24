import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../models/payment_flow.dart';
import '../../models/payment_method.dart';
import '../../providers/demo_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/motion.dart';
import '../../widgets/success_badge.dart';
import 'payment_confirmation_screen.dart';

enum _Phase { choosing, processing, failed }

/// Pick how to pay, watch a short "processing" step, then land on the confirmation page.
/// Payments are simulated: nothing is charged and no account details are asked for.
class PaymentMethodScreen extends StatefulWidget {
  final PaymentRequest request;
  const PaymentMethodScreen({super.key, required this.request});

  @override
  State<PaymentMethodScreen> createState() => _PaymentMethodScreenState();
}

class _PaymentMethodScreenState extends State<PaymentMethodScreen> {
  static const _processingTime = Duration(milliseconds: 2200); // long enough to feel like a real payment

  PaymentMethod? _selected;
  _Phase _phase = _Phase.choosing;
  String? _error;
  bool _paymentFailed = false;
  bool _simulate = false; // debug builds only: force the next payment to fail

  @override
  void initState() {
    super.initState();
    // The method used last time is already chosen
    _selected = paymentMethodByCode(context.read<SettingsProvider>().lastPaymentMethod);
  }

  Future<void> _pay() async {
    final method = _selected;
    if (method == null) return;
    setState(() {
      _phase = _Phase.processing;
      _error = null;
    });

    // "Make the next payment fail" from the demo tools is used up here
    final forceFail = _simulate || context.read<DemoProvider>().consumeFailNextPayment();

    // The real request and the minimum "processing" time run side by side
    final results = await Future.wait<Object?>([
      widget.request.pay(method, simulateFailure: forceFail),
      Future<void>.delayed(_processingTime),
    ]);
    if (!mounted) return;
    final outcome = results[0] as PaymentOutcome;

    if (outcome.ok) {
      context.read<SettingsProvider>().setLastPaymentMethod(method.code);
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => PaymentConfirmationScreen(
          receipt: outcome.receipt!,
          amount: widget.request.amount,
          message: outcome.message,
          details: outcome.details,
        ),
      ));
    } else {
      setState(() {
        _phase = _Phase.failed;
        _error = outcome.error;
        _paymentFailed = outcome.paymentFailed;
      });
    }
  }

  // ---------------------------------------------------------------- choosing

  Widget _summaryCard(ThemeData theme) {
    final r = widget.request;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.title, style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            for (final row in r.summary)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 90, child: Text(row.$1, style: theme.textTheme.bodyMedium)),
                    Expanded(child: Text(row.$2, style: const TextStyle(fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            const Divider(height: 24),
            Row(
              children: [
                Text('Total', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(fmtMoney(r.amount),
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _methodTile(PaymentMethod m) {
    final theme = Theme.of(context);
    final selected = _selected?.code == m.code;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: m.label,
      excludeSemantics: true,
      onTap: () => setState(() => _selected = m),
      child: ListTile(
        key: ValueKey('method-${m.code}'),
        onTap: () {
          Haptics.tap();
          setState(() => _selected = m);
        },
        selected: selected,
        selectedTileColor: theme.colorScheme.primaryContainer.withValues(alpha: 0.55),
        leading: CircleAvatar(
          backgroundColor: selected ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHigh,
          foregroundColor: selected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
          child: Icon(m.icon, size: 22),
        ),
        title: Text(m.label, style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
        trailing: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: Icon(
            selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            key: ValueKey(selected),
            color: selected ? theme.colorScheme.primary : theme.colorScheme.outline,
          ),
        ),
      ),
    );
  }

  Widget _choosing(ThemeData theme) {
    var index = 0;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        RiseIn(index: index++, child: _summaryCard(theme)),
        const SizedBox(height: 12),
        RiseIn(
          index: index++,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: theme.colorScheme.onPrimaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Demo payment. No real money is charged, and no account details are asked for.',
                    style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final group in PaymentGroup.values) ...[
          const SizedBox(height: 20),
          RiseIn(
            index: index++,
            child: Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(paymentGroupTitle(group),
                  style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          ),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final m in kPaymentMethods.where((m) => m.group == group)) ...[
                  _methodTile(m),
                  if (m != kPaymentMethods.where((x) => x.group == group).last) const Divider(height: 1, indent: 72),
                ],
              ],
            ),
          ),
        ],
        if (kDebugMode) ...[
          const SizedBox(height: 12),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Simulate payment failure (debug only)'),
            value: _simulate,
            onChanged: (v) => setState(() => _simulate = v ?? false),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  // -------------------------------------------------------------- processing

  Widget _processing(ThemeData theme) {
    final m = _selected!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PulsingMethod(method: m),
            const SizedBox(height: 28),
            Text('Contacting ${m.label}…', textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(fmtMoney(widget.request.amount),
                style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Text('Please keep this screen open.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ failed

  Widget _failed(ThemeData theme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: SuccessBadge(failure: true)),
            const SizedBox(height: 8),
            Text('Payment failed', textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(_error ?? 'Something went wrong.', textAlign: TextAlign.center),
            const SizedBox(height: 28),
            if (_paymentFailed)
              FilledButton(onPressed: _pay, child: Text('Try again with ${_selected?.label ?? 'the same method'}')),
            if (_paymentFailed) const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => setState(() => _phase = _Phase.choosing),
              child: const Text('Choose another method'),
            ),
            // Not a payment problem (for example the time is taken): going back to change the booking is the fix
            if (!_paymentFailed) ...[
              const SizedBox(height: 10),
              FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Back to change it')),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = switch (_phase) {
      _Phase.choosing => _choosing(theme),
      _Phase.processing => _processing(theme),
      _Phase.failed => _failed(theme),
    };

    return PopScope(
      canPop: _phase != _Phase.processing, // no backing out while the payment is going through
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Payment'),
          automaticallyImplyLeading: _phase != _Phase.processing,
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: KeyedSubtree(key: ValueKey(_phase), child: body),
        ),
        bottomNavigationBar: _phase == _Phase.choosing
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(
                    onPressed: _selected == null ? null : _pay,
                    child: Text(
                      _selected == null
                          ? 'Choose a payment method'
                          : 'Pay ${fmtMoney(widget.request.amount)} with ${_selected!.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

/// The chosen method's icon in a circle that keeps pulsing while the payment goes through
class _PulsingMethod extends StatefulWidget {
  final PaymentMethod method;
  const _PulsingMethod({required this.method});

  @override
  State<_PulsingMethod> createState() => _PulsingMethodState();
}

class _PulsingMethodState extends State<_PulsingMethod> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_c.value);
        return SizedBox(
          width: 150,
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: (1 - t) * 0.5,
                child: Container(
                  width: 96 + 54 * t,
                  height: 96 + 54 * t,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.primaryContainer),
                ),
              ),
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.primary),
                child: Icon(widget.method.icon, size: 46, color: scheme.onPrimary),
              ),
            ],
          ),
        );
      },
    );
  }
}
