import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/domain/checkout_draft.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';
import 'package:biletflow/features/attendee/presentation/attendee_refresh.dart';
import 'package:biletflow/features/attendee/presentation/public_event_screen.dart'
    show eventDetailProvider, promoErrorText;
import 'package:biletflow/features/attendee/presentation/widgets/countdown_chip.dart';
import 'package:biletflow/features/attendee/presentation/widgets/refund_policy.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Friendly text for order-creation failures.
String checkoutErrorText(ApiException e) {
  final code = e.code;
  if (code != null && code.startsWith('promo_')) {
    return promoErrorText(code, e.message);
  }
  return switch (code) {
    'email_not_verified' =>
      'Please verify your email address before buying tickets. Open the '
          'verification link we sent you, then come back.',
    'seat_unavailable' =>
      'One of the seats was just taken. Choose seats again.',
    'seat_hold_expired' ||
    'seat_hold_invalid' ||
    'duplicate_seat_hold' => 'Your seat hold expired. Choose your seats again.',
    'validation_error' =>
      'Some of the details aren’t valid. Check the attendee fields.',
    'sold_out' => 'Not enough tickets are left. Choose fewer tickets.',
    'max_per_order_exceeded' => 'You chose more tickets than one order allows.',
    'registration_closed' => 'Registration for this event is closed.',
    'ticket_type_not_on_sale' => 'These tickets aren’t on sale right now.',
    'reservation_expired' || 'order_expired' => 'Your reservation expired',
    _ => e.message,
  };
}

/// Attendee details, server-priced summary and (simulated) payment.
///
/// Pops with a [CheckoutOutcome] when the order ended or the seat holds were
/// lost, so the event page can drop its stale holds. Built from
/// [CheckoutDraft.resume] it continues an existing pending order.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({required this.eventId, this.draft, super.key});

  final String eventId;
  final CheckoutDraft? draft;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final List<TextEditingController> _names = [];
  final List<TextEditingController> _emails = [];
  final List<String> _ticketNames = [];
  final Map<int, String> _nameErrors = {};
  final Map<int, String> _emailErrors = {};
  late final OrdersRepository _orders;

  Order? _order;
  bool _busy = false;
  bool _expired = false;
  bool _cancelled = false;
  bool _dropPromo = false;
  String? _error;
  String? _declined;
  String? _promoRejected;

  @override
  void initState() {
    super.initState();
    _orders = ref.read(ordersRepositoryProvider);
    final draft = widget.draft;
    if (draft == null) return;
    _order = draft.resumeOrder;
    if (_order != null) return;
    final user = ref.read(authControllerProvider).user;
    for (final line in draft.lines) {
      for (var i = 0; i < line.quantity; i++) {
        _ticketNames.add(line.name);
        final first = _names.isEmpty;
        _names.add(TextEditingController(text: first ? user?.name : null));
        _emails.add(TextEditingController(text: first ? user?.email : null));
      }
    }
  }

  @override
  void dispose() {
    for (final c in [..._names, ..._emails]) {
      c.dispose();
    }
    super.dispose();
  }

  CheckoutDraft get _d => widget.draft!;

  bool get _resumed => _d.resumeOrder != null;
  bool get _ended => _expired || _cancelled;

  int get _estimatedTotal =>
      _dropPromo ? _d.subtotalMinor : _d.estimatedTotalMinor;

  Future<void> _reserve() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _promoRejected = null;
      _nameErrors.clear();
      _emailErrors.clear();
    });
    final Order order;
    try {
      order = await _orders.create(
        eventId: _d.eventId,
        quantities: {for (final l in _d.lines) l.ticketTypeId: l.quantity},
        attendees: [
          for (var i = 0; i < _names.length; i++)
            AttendeeInput(
              fullName: _names[i].text.trim(),
              email: _emails[i].text.trim(),
            ),
        ],
        promoCode: _dropPromo ? null : _d.promoCode,
        seatHoldIds: _d.seatHoldIds,
      );
    } on ApiException catch (e) {
      if (mounted) _onCreateError(e);
      return;
    }
    if (!mounted) {
      // The buyer left while the order was being made: don't strand it.
      if (order.isPending) _orders.cancelPending(order.id).ignore();
      return;
    }
    // Remember the order before anything else can fail, so a retry never
    // creates a second one.
    setState(() => _order = order);
    ref.read(ticketsRefreshProvider.notifier).bump();
    if (order.isPaid) {
      _openOrder(order.id);
    } else if (order.isFree) {
      await _registerFree(order);
    } else {
      setState(() => _busy = false);
    }
  }

  void _onCreateError(ApiException e) {
    final code = e.code;
    if (code == 'seat_hold_expired' ||
        code == 'seat_hold_invalid' ||
        code == 'duplicate_seat_hold') {
      showMessage(context, checkoutErrorText(e));
      _backToEvent(CheckoutOutcome.holdsLost);
      return;
    }
    setState(() {
      _busy = false;
      if (code != null && code.startsWith('promo_') && _d.promoCode != null) {
        _promoRejected = checkoutErrorText(e);
      } else if (code == 'reservation_expired') {
        _expired = true;
      } else if (!(code == 'validation_error' && _showFieldErrors(e))) {
        _error = checkoutErrorText(e);
      }
    });
  }

  /// Puts 422 `details[].loc` messages on the matching attendee field.
  /// Returns false when none of them belongs to an attendee field.
  bool _showFieldErrors(ApiException e) {
    final details = e.details;
    if (details is! List) return false;
    var matched = false;
    for (final d in details) {
      if (d is! Map || d['loc'] is! List) continue;
      final loc = d['loc'] as List;
      final at = loc.indexOf('attendees');
      if (at < 0 || loc.length < at + 3 || loc[at + 1] is! int) continue;
      final index = loc[at + 1] as int;
      final message = d['msg'] as String? ?? e.message;
      switch (loc[at + 2]) {
        case 'email':
          _emailErrors[index] = message;
        case 'full_name':
          _nameErrors[index] = message;
        default:
          continue;
      }
      matched = true;
    }
    return matched;
  }

  Future<void> _registerFree(Order order) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = await _orders.registerFree(order.id);
      if (!mounted) return;
      if (done.isPaid) {
        _openOrder(done.id);
        return;
      }
      setState(() {
        _order = done;
        _busy = false;
      });
    } on ApiException catch (e) {
      if (mounted) await _onOrderError(e, order);
    }
  }

  Future<void> _pay({required bool succeed}) async {
    final order = _order!;
    setState(() {
      _busy = true;
      _error = null;
      _declined = null;
    });
    try {
      final result = await _orders.pay(order.id, succeed: succeed);
      if (!mounted) return;
      // A success wins even if the countdown ran out while it was in flight.
      if (result.succeeded) {
        _openOrder(order.id);
        return;
      }
      setState(() {
        _busy = false;
        _declined = result.failureReason;
      });
    } on ApiException catch (e) {
      if (mounted) await _onOrderError(e, order);
    }
  }

  /// Shared failure handling of pay and register-free.
  Future<void> _onOrderError(ApiException e, Order order) async {
    switch (e.code) {
      case 'reservation_expired' || 'order_expired':
        setState(() {
          _busy = false;
          _expired = true;
        });
      case 'order_already_paid':
        _openOrder(order.id);
      case 'order_not_pending':
        await _routeByStatus(order);
      default:
        setState(() {
          _busy = false;
          _error = checkoutErrorText(e);
        });
    }
  }

  /// The order changed under us: look at its real status.
  Future<void> _routeByStatus(Order order) async {
    try {
      final fresh = await _orders.get(order.id);
      if (!mounted) return;
      if (fresh.isPaid) {
        _openOrder(fresh.id);
      } else {
        setState(() {
          _busy = false;
          if (fresh.status == 'cancelled') {
            _cancelled = true;
          } else {
            _expired = true;
          }
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = checkoutErrorText(e);
      });
    }
  }

  Future<void> _cancelOrder({bool leave = false}) async {
    final order = _order;
    if (order == null) return;
    setState(() => _busy = true);
    try {
      await _orders.cancelPending(order.id);
      if (!mounted) return;
      ref.read(ticketsRefreshProvider.notifier).bump();
      if (leave) {
        _backToEvent(CheckoutOutcome.orderEnded);
      } else {
        setState(() {
          _busy = false;
          _cancelled = true;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }

  Future<void> _confirmLeave() async {
    final ok = await confirmDialog(
      context,
      title: 'Cancel this order?',
      message: 'Your reserved tickets will be released.',
      confirmLabel: 'Cancel order',
      destructive: true,
    );
    if (ok && mounted) await _cancelOrder(leave: true);
  }

  /// Shows the finished order with Home underneath, so Back always works.
  void _openOrder(String orderId) {
    ref.read(ticketsRefreshProvider.notifier).bump();
    context
      ..go(AppRoutes.home)
      ..push(AppRoutes.order(orderId));
  }

  void _backToEvent([CheckoutOutcome? outcome]) => context.canPop()
      ? context.pop(outcome)
      : context.go(AppRoutes.event(widget.eventId));

  @override
  Widget build(BuildContext context) {
    if (widget.draft == null) {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('Checkout'))),
        body: EmptyView(
          icon: Icons.shopping_bag_outlined,
          title: context.tr('Nothing to check out'),
          message: context.tr(
            'This checkout link is incomplete. Choose your tickets again.',
          ),
          action: FilledButton(
            onPressed: _backToEvent,
            child: Text(context.tr('Back to the event')),
          ),
        ),
      );
    }
    // Leaving mid-request is blocked; leaving a held order asks first, and a
    // finished one reports back to the event page.
    final holdsOrder = _order != null && !_ended && !_resumed;
    return PopScope(
      canPop: !_busy && !holdsOrder && !_ended,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        if (_ended) {
          _backToEvent(CheckoutOutcome.orderEnded);
        } else {
          unawaited(_confirmLeave());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            context.tr(
              _estimatedTotal == 0 ? 'Complete registration' : 'Checkout',
            ),
          ),
        ),
        body: _expired
            ? _closed(
                'Your reservation expired',
                'The tickets were released and no order was made. You can '
                    'choose them again if they’re still available.',
              )
            : _cancelled
            ? _closed(
                'Checkout cancelled',
                'The tickets were released and no order was made.',
              )
            : _order == null
            ? _form(context)
            : _payment(context, _order!),
      ),
    );
  }

  /// Read from the event (cached while its page is underneath), so a resumed
  /// order shows it too. Nothing is shown while it loads or if it fails.
  Widget _refundPolicy() {
    final policy = ref
        .watch(eventDetailProvider(widget.eventId))
        .value
        ?.refundPolicy
        ?.trim();
    return policy == null || policy.isEmpty
        ? const SizedBox.shrink()
        : RefundPolicy(policy);
  }

  Widget _closed(String title, String body) => EmptyView(
    icon: Icons.timer_off_outlined,
    title: context.tr(title),
    message: context.tr(body),
    action: FilledButton(
      onPressed: () => _backToEvent(CheckoutOutcome.orderEnded),
      child: Text(context.tr('Back to the event')),
    ),
  );

  Widget _summary(BuildContext context, {Order? order}) {
    final currency = order?.currency ?? _d.currency;
    Widget row(String label, String value, {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: bold ? FontWeight.w700 : null,
                    color: color,
                  ),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : null,
                  fontSize: bold ? 17 : null,
                  color: color,
                ),
              ),
            ],
          ),
        );
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_d.eventTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final l in _d.lines)
            row(
              '${l.name} × ${l.quantity}',
              formatMoney(
                l.subtotalMinor,
                currency: currency,
                free: context.tr('Free'),
              ),
            ),
          for (final s in _d.seats)
            if (s.label.isNotEmpty)
              Text(s.label, style: Theme.of(context).textTheme.bodySmall),
          const Divider(height: 20),
          if (order != null) ...[
            row(
              context.tr('Subtotal'),
              formatMoney(order.subtotalMinor, currency: currency, free: '0'),
            ),
            if (order.discountMinor > 0)
              row(
                '${context.tr('Discount')}${order.promoCode == null ? '' : ' (${order.promoCode})'}',
                '-${formatMoney(order.discountMinor, currency: currency)}',
                color: Brand.success,
              ),
            if (order.feesMinor > 0)
              row(
                context.tr('Fees'),
                formatMoney(order.feesMinor, currency: currency),
              ),
            row(
              context.tr('Total'),
              formatMoney(
                order.totalMinor,
                currency: currency,
                free: context.tr('Free'),
              ),
              bold: true,
            ),
          ] else ...[
            row(
              context.tr('Estimated total'),
              formatMoney(
                _estimatedTotal,
                currency: currency,
                free: context.tr('Free'),
              ),
              bold: true,
            ),
            Text(
              context.tr('The final price is calculated by the server.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _errorBanner(BuildContext context, String text) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Brand.dangerSoft,
      borderRadius: BorderRadius.circular(Brand.radiusSm),
    ),
    child: Text(
      context.tr(text),
      style: const TextStyle(color: Brand.danger, fontWeight: FontWeight.w600),
    ),
  );

  /// A promo code the server refused: let the buyer go on without it.
  Widget _promoBanner(BuildContext context, String text) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Brand.dangerSoft,
      borderRadius: BorderRadius.circular(Brand.radiusSm),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(text),
          style: const TextStyle(
            color: Brand.danger,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy
              ? null
              : () {
                  setState(() {
                    _dropPromo = true;
                    _promoRejected = null;
                  });
                  unawaited(_reserve());
                },
          child: Text(context.tr('Continue without promo')),
        ),
      ],
    ),
  );

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final free = _estimatedTotal == 0;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (_error != null) _errorBanner(context, _error!),
          if (_promoRejected != null) _promoBanner(context, _promoRejected!),
          _summary(context),
          _refundPolicy(),
          SectionTitle(context.tr('Attendees')),
          Text(
            context.tr('Each ticket admits one person and shows their name.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _names.length; i++)
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${context.tr('Ticket')} ${i + 1} · ${_ticketNames[i]}',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _names[i],
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: context.tr('Attendee name'),
                      counterText: '',
                      errorText: _nameErrors[i],
                    ),
                    onChanged: (_) {
                      if (_nameErrors.containsKey(i)) {
                        setState(() => _nameErrors.remove(i));
                      }
                    },
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? context.tr('Enter the attendee’s name.')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _emails[i],
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: context.tr('Attendee email'),
                      errorText: _emailErrors[i],
                    ),
                    onChanged: (_) {
                      if (_emailErrors.containsKey(i)) {
                        setState(() => _emailErrors.remove(i));
                      }
                    },
                    validator: (v) => !_emailPattern.hasMatch((v ?? '').trim())
                        ? context.tr('Enter a valid email address.')
                        : null,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          GradientButton(
            label: context.tr(
              free ? 'Complete registration' : 'Reserve tickets',
            ),
            busy: _busy,
            onPressed: _reserve,
          ),
          if (!free)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.tr(
                  'Your tickets are held for a few minutes while you pay.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Widget _payment(BuildContext context, Order order) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (order.reservedUntil != null)
          Align(
            alignment: Alignment.centerLeft,
            child: CountdownChip(
              deadline: order.reservedUntil!,
              label: 'Tickets held for',
              onExpired: () {
                if (mounted) setState(() => _expired = true);
              },
            ),
          ),
        const SizedBox(height: 12),
        if (_error != null) _errorBanner(context, _error!),
        if (_declined != null)
          _errorBanner(
            context,
            'Payment declined (simulated). No money moved and no tickets were '
            'issued. Your tickets are still held, so you can try again before '
            'the timer runs out.',
          ),
        _summary(context, order: order),
        _refundPolicy(),
        SectionTitle(context.tr('Payment')),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Brand.infoSoft,
            borderRadius: BorderRadius.circular(Brand.radiusSm),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.science_outlined, color: Brand.info, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr(
                    'Test payment: this environment simulates payments. No '
                    'card details are needed and no money moves.',
                  ),
                  style: const TextStyle(color: Brand.info),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (order.isFree)
          GradientButton(
            label: context.tr('Complete registration'),
            busy: _busy,
            onPressed: () => _registerFree(order),
          )
        else ...[
          GradientButton(
            label:
                '${context.tr('Pay')} ${formatMoney(order.totalMinor, currency: order.currency)} (${context.tr('test: success')})',
            busy: _busy,
            onPressed: () => _pay(succeed: true),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _busy ? null : () => _pay(succeed: false),
            child: Text(context.tr('Simulate failed payment')),
          ),
        ],
        const SizedBox(height: 10),
        TextButton(
          onPressed: _busy ? null : _confirmLeave,
          style: TextButton.styleFrom(foregroundColor: Brand.danger),
          child: Text(context.tr('Cancel and release tickets')),
        ),
        Text(
          '${context.tr('Order')} ${order.number}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
