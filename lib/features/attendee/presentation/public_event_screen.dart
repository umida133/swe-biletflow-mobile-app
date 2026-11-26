import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/seating_repository.dart';
import 'package:biletflow/features/attendee/domain/checkout_draft.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';
import 'package:biletflow/features/attendee/domain/seat_models.dart';
import 'package:biletflow/features/attendee/presentation/widgets/calendar_buttons.dart';
import 'package:biletflow/features/attendee/presentation/widgets/countdown_chip.dart';
import 'package:biletflow/features/attendee/presentation/widgets/event_cover.dart';
import 'package:biletflow/features/attendee/presentation/widgets/refund_policy.dart';
import 'package:biletflow/features/attendee/presentation/widgets/seat_picker.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final eventDetailProvider = FutureProvider.autoDispose
    .family<EventDetail, String>(
      (ref, id) => ref.watch(catalogRepositoryProvider).event(id),
    );

final ticketTypesProvider = FutureProvider.autoDispose
    .family<List<TicketType>, String>(
      (ref, id) => ref.watch(catalogRepositoryProvider).ticketTypes(id),
    );

final seatMapProvider = FutureProvider.autoDispose.family<SeatMap, String>(
  (ref, id) => ref.watch(seatingRepositoryProvider).seatMap(id),
);

/// Friendly texts for the promo rejection codes (same as the web app).
String promoErrorText(String? code, String? serverMessage) => switch (code) {
  'promo_not_found' => 'This promo code doesn’t exist for this event.',
  'promo_not_started' => 'This promo code isn’t valid yet.',
  'promo_expired' => 'This promo code has expired.',
  'promo_disabled' => 'This promo code is no longer active.',
  'promo_exhausted' => 'This promo code has reached its usage limit.',
  'promo_not_applicable' =>
    'This promo code doesn’t apply to the tickets you chose.',
  _ => serverMessage ?? 'This promo code can’t be used.',
};

/// Event details, ticket selection, promo code, seat picking.
class PublicEventScreen extends ConsumerStatefulWidget {
  const PublicEventScreen({
    required this.eventId,
    this.campaignToken,
    super.key,
  });

  final String eventId;

  /// Opaque token from a Campaign QR / link (`?c=`); resolved to a promo code.
  final String? campaignToken;

  @override
  ConsumerState<PublicEventScreen> createState() => _PublicEventScreenState();
}

class _PublicEventScreenState extends ConsumerState<PublicEventScreen> {
  final _promo = TextEditingController();
  final Map<String, int> _quantities = {};
  PromoQuote? _quote;
  String? _promoError;
  String? _appliedCode;
  bool _checkingPromo = false;
  int _promoGeneration = 0;
  bool _inCheckout = false;

  /// Promo code that came from a campaign link, waiting for tickets to be
  /// chosen so it can be quoted.
  String? _linkCode;
  bool _linkPending = false;
  String? _linkError;

  final List<SeatChoice> _seats = [];
  List<SeatHold> _holds = const [];
  bool _holding = false;
  late final SeatingRepository _seating;

  @override
  void initState() {
    super.initState();
    _seating = ref.read(seatingRepositoryProvider);
    final token = widget.campaignToken;
    if (token != null && token.isNotEmpty) unawaited(_resolveLink(token));
  }

  Future<void> _resolveLink(String token) async {
    try {
      final link = await ref
          .read(catalogRepositoryProvider)
          .resolveCampaign(token);
      if (!mounted) return;
      if (link.eventId != widget.eventId) {
        setState(
          () => _linkError = 'This promo link is for a different event.',
        );
        return;
      }
      setState(() {
        _linkCode = link.code;
        _linkPending = true;
        _promo.text = link.code;
      });
      if (_totalQuantity > 0) _quantitiesChanged();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _linkError = e.code == 'campaign_not_found' || e.statusCode == 404
            ? 'This promo link is invalid or has expired.'
            : e.message;
      });
    }
  }

  @override
  void dispose() {
    _promo.dispose();
    // Give unused holds back; seats already in an order answer 409, ignored.
    for (final hold in _holds) {
      unawaited(_seating.release(hold.id).catchError((Object _) {}));
    }
    super.dispose();
  }

  int get _totalQuantity => _quantities.values.fold(0, (a, b) => a + b);

  void _setQuantity(String id, int value) {
    setState(() {
      if (value <= 0) {
        _quantities.remove(id);
      } else {
        _quantities[id] = value;
      }
    });
    _quantitiesChanged();
  }

  /// Keeps seats and promo in line with the chosen tickets: holds made for a
  /// different total are given back, extra seat picks dropped, and the promo
  /// re-quoted (the old quote stays on screen until the new one arrives).
  void _quantitiesChanged() {
    if (_holds.isNotEmpty && _holds.length != _totalQuantity) {
      _releaseSeats();
    } else if (_seats.length > _totalQuantity) {
      setState(() => _seats.removeRange(_totalQuantity, _seats.length));
    }
    if (_totalQuantity == 0) {
      _promoGeneration++;
      setState(() {
        _quote = null;
        _checkingPromo = false;
      });
    } else if (_linkPending && _appliedCode == null) {
      _linkPending = false;
      unawaited(_applyPromo());
    } else if (_appliedCode != null) {
      unawaited(_applyPromo(silent: true));
    }
  }

  /// Lowers quantities that the refreshed ticket types no longer allow.
  void _clampQuantities(List<TicketType> types) {
    final max = {for (final t in types) t.id: t.purchasableMax};
    var changed = false;
    for (final id in _quantities.keys.toList()) {
      final allowed = max[id] ?? 0;
      if (_quantities[id]! > allowed) {
        changed = true;
        if (allowed > 0) {
          _quantities[id] = allowed;
        } else {
          _quantities.remove(id);
        }
      }
    }
    if (changed) {
      setState(() {});
      _quantitiesChanged();
    }
  }

  Future<void> _applyPromo({bool silent = false}) async {
    final code = (_appliedCode != null && silent ? _appliedCode! : _promo.text)
        .trim();
    if (code.isEmpty) {
      setState(() => _promoError = 'Enter a promo code.');
      return;
    }
    if (_quantities.isEmpty) {
      setState(() => _promoError = 'Choose your tickets first.');
      return;
    }
    final generation = ++_promoGeneration;
    setState(() {
      _checkingPromo = true;
      _promoError = null;
    });
    try {
      final quote = await ref
          .read(catalogRepositoryProvider)
          .validatePromo(
            eventId: widget.eventId,
            code: code,
            quantities: Map.of(_quantities),
          );
      if (!mounted || generation != _promoGeneration) return;
      setState(() {
        _checkingPromo = false;
        if (quote.valid) {
          _quote = quote;
          _appliedCode = code;
          _promoError = null;
        } else {
          _quote = null;
          _appliedCode = null;
          _promoError = promoErrorText(quote.errorCode, quote.message);
        }
      });
    } on ApiException catch (e) {
      if (!mounted || generation != _promoGeneration) return;
      setState(() {
        _checkingPromo = false;
        _quote = null;
        _appliedCode = null;
        _promoError = promoErrorText(e.code, e.message);
      });
    }
  }

  void _removePromo() {
    _promoGeneration++;
    setState(() {
      _promo.clear();
      _quote = null;
      _appliedCode = null;
      _promoError = null;
      _checkingPromo = false;
    });
  }

  Future<void> _toggleSeat(SeatChoice choice, int max) async {
    if (_holds.isNotEmpty || _holding) return;
    final index = _seats.indexWhere((s) => s.seatId == choice.seatId);
    setState(() {
      if (index >= 0) {
        _seats.removeAt(index);
      } else if (_seats.length < max) {
        _seats.add(choice);
      } else {
        showMessage(context, 'You can choose as many seats as tickets.');
      }
    });
  }

  Future<void> _holdSeats() async {
    setState(() => _holding = true);
    try {
      final holds = await _seating.hold(widget.eventId, [
        for (final s in _seats) s.seatId,
      ]);
      if (!mounted) {
        for (final h in holds) {
          unawaited(_seating.release(h.id).catchError((Object _) {}));
        }
        return;
      }
      setState(() {
        _holds = holds;
        _holding = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _holding = false);
      if (e.code == 'seat_unavailable') {
        ref.invalidate(seatMapProvider(widget.eventId));
        setState(_seats.clear);
        showMessage(
          context,
          'Someone just took one of those seats. Pick again.',
        );
      } else {
        showError(context, e);
      }
    }
  }

  /// Gives the held seats back (server side) and clears the picker.
  void _releaseSeats() {
    final holds = _holds;
    setState(() {
      _holds = const [];
      _seats.clear();
    });
    for (final h in holds) {
      unawaited(_seating.release(h.id).catchError((Object _) {}));
    }
    ref.invalidate(seatMapProvider(widget.eventId));
  }

  void _holdsExpired() {
    if (!mounted || _holds.isEmpty) return;
    setState(() {
      _holds = const [];
      _seats.clear();
    });
    ref.invalidate(seatMapProvider(widget.eventId));
    // Checkout reports its own expiry; don't show this over its pay screen.
    if (!_inCheckout) {
      showMessage(context, 'Your seat hold expired. Choose your seats again.');
    }
  }

  Future<void> _continue(EventDetail event, List<TicketType> types) async {
    final lines = [
      for (final t in types)
        if ((_quantities[t.id] ?? 0) > 0)
          DraftLine(
            ticketTypeId: t.id,
            name: t.name,
            quantity: _quantities[t.id]!,
            unitPriceMinor: t.priceMinor,
          ),
    ];
    final draft = CheckoutDraft(
      eventId: event.id,
      eventTitle: event.title,
      lines: lines,
      currency: types.isEmpty ? 'KZT' : types.first.currency,
      promoCode: _appliedCode,
      promoDiscountMinor: _quote?.discountMinor ?? 0,
      seats: [
        for (var i = 0; i < _holds.length; i++)
          DraftSeat(
            holdId: _holds[i].id,
            label: _seats
                .firstWhere(
                  (s) => s.seatId == _holds[i].seatId,
                  orElse: () => SeatChoice(
                    seatId: _holds[i].seatId,
                    section: '',
                    row: '',
                    seat: '',
                  ),
                )
                .label,
          ),
      ],
    );
    _inCheckout = true;
    final outcome = await context.push<CheckoutOutcome>(
      AppRoutes.checkout(event.id),
      extra: draft,
    );
    _inCheckout = false;
    if (!mounted || outcome == null) return;
    // The order ended or the server dropped the holds: they are useless now.
    setState(() {
      _holds = const [];
      _seats.clear();
    });
    ref
      ..invalidate(seatMapProvider(widget.eventId))
      ..invalidate(ticketTypesProvider(widget.eventId));
    if (outcome == CheckoutOutcome.holdsLost) {
      showMessage(context, 'Your seat hold expired. Choose your seats again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = ref.watch(eventDetailProvider(widget.eventId));
    ref.listen(ticketTypesProvider(widget.eventId), (_, next) {
      final list = next.value;
      if (list != null) _clampQuantities(list);
    });
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Event'))),
      body: AsyncBody<EventDetail>(
        value: event,
        onRetry: () => ref.invalidate(eventDetailProvider(widget.eventId)),
        builder: _content,
      ),
    );
  }

  Widget _content(BuildContext context, EventDetail event) {
    final types = ref.watch(ticketTypesProvider(widget.eventId));
    final theme = Theme.of(context);
    final typeList = types.value ?? const <TicketType>[];
    final subtotal = typeList.fold<int>(
      0,
      (sum, t) => sum + t.priceMinor * (_quantities[t.id] ?? 0),
    );
    final discount = _quote?.discountMinor ?? 0;
    final currency = typeList.isEmpty ? 'KZT' : typeList.first.currency;
    final seatsOk =
        !event.isAssignedSeating ||
        (_holds.isNotEmpty && _holds.length == _totalQuantity);
    final now = DateTime.now();
    final canBuy = event.isOpenForSales && event.isRegistrationOpen(now);
    final canContinue =
        canBuy && _totalQuantity > 0 && seatsOk && !_holding && !_checkingPromo;

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(eventDetailProvider(widget.eventId))
          ..invalidate(ticketTypesProvider(widget.eventId));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (event.coverImageUrl != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Brand.radiusMd),
                child: EventCover(event.coverImageUrl!),
              ),
            ),
          if (event.category != null)
            Text(
              context
                  .tr(
                    '${event.category![0].toUpperCase()}${event.category!.substring(1)}',
                  )
                  .toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: Brand.accentStrong,
                letterSpacing: 0.8,
              ),
            ),
          const SizedBox(height: 4),
          Text(event.title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 10),
          ..._notices(context, event),
          ..._linkBanner(context),
          InfoCard(
            child: Column(
              children: [
                InfoRow(
                  context.tr('When'),
                  [
                    formatDateTime(event.startsAt, event.timezone),
                    if (event.endsAt != null)
                      formatDateTime(event.endsAt!, event.timezone),
                  ].join(' → '),
                ),
                if (event.locationLine.isNotEmpty)
                  InfoRow(context.tr('Where'), event.locationLine),
                if (event.organizerName != null)
                  InfoRow(context.tr('Organizer'), event.organizerName!),
                if (event.capacity != null)
                  InfoRow(context.tr('Capacity'), '${event.capacity}'),
                if (event.isAssignedSeating)
                  InfoRow(
                    context.tr('Seating'),
                    context.tr('Assigned seating'),
                  ),
              ],
            ),
          ),
          if (event.description != null && event.description!.isNotEmpty) ...[
            SectionTitle(context.tr('About this event')),
            Text(event.description!, style: theme.textTheme.bodyLarge),
          ],
          if (event.refundPolicy?.trim().isNotEmpty ?? false)
            RefundPolicy(event.refundPolicy!.trim()),
          if (!event.calendarLinks.isEmpty && !event.isCancelled) ...[
            SectionTitle(context.tr('Add to calendar')),
            CalendarButtons(links: event.calendarLinks),
          ],
          SectionTitle(context.tr('Tickets')),
          types.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: LoadingView(),
            ),
            error: (e, _) => ErrorView(
              error: e,
              onRetry: () =>
                  ref.invalidate(ticketTypesProvider(widget.eventId)),
            ),
            data: (list) => list.isEmpty
                ? Text(
                    context.tr('Tickets coming soon'),
                    style: const TextStyle(color: Brand.muted),
                  )
                : Column(
                    children: [
                      for (final t in list)
                        _TicketTypeTile(
                          type: t,
                          event: event,
                          quantity: _quantities[t.id] ?? 0,
                          enabled: canBuy,
                          onChanged: (v) => _setQuantity(t.id, v),
                        ),
                    ],
                  ),
          ),
          if (canBuy && _totalQuantity > 0) ...[
            if (event.isAssignedSeating) _seatSection(context, event),
            SectionTitle(context.tr('Promo code')),
            _promoSection(context),
            const SizedBox(height: 16),
            InfoCard(
              child: Column(
                children: [
                  _TotalRow(
                    context.tr('Subtotal'),
                    formatMoney(subtotal, currency: currency),
                  ),
                  if (discount > 0)
                    _TotalRow(
                      context.tr('Discount'),
                      '-${formatMoney(discount, currency: currency)}',
                      color: Brand.success,
                    ),
                  _TotalRow(
                    context.tr('Total'),
                    formatMoney(subtotal - discount, currency: currency),
                    bold: true,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          GradientButton(
            label: context.tr('Continue to checkout'),
            icon: Icons.arrow_forward,
            onPressed: canContinue ? () => _continue(event, typeList) : null,
          ),
          if (event.isAssignedSeating && _totalQuantity > 0 && !seatsOk)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.tr('Choose and hold one seat for each ticket.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Brand.muted),
              ),
            ),
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              onPressed: () => context.push(
                '${AppRoutes.supportNew}?event=${event.id}&kind=attendee'
                '&about=${Uri.encodeQueryComponent(event.title)}',
              ),
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: Text(context.tr('Report this event')),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _linkBanner(BuildContext context) {
    final code = _linkCode;
    final String? text;
    var danger = false;
    if (_linkError != null) {
      text = context.tr(_linkError!);
      danger = true;
    } else if (code == null) {
      text = null;
    } else if (_appliedCode == code) {
      text =
          '${context.tr('Promo code')} $code '
          '${context.tr('applied from your link')}';
    } else if (_linkPending) {
      text =
          '${context.tr('Promo code')} $code '
          '${context.tr('from your link will be applied once you choose tickets')}';
    } else {
      text = null;
    }
    if (text == null) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          key: const ValueKey('campaign-banner'),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: danger ? Brand.dangerSoft : Brand.pale,
            borderRadius: BorderRadius.circular(Brand.radiusSm),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: danger ? Brand.danger : Brand.accentStrong,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _notices(BuildContext context, EventDetail event) {
    Widget banner(String text, PillTone tone) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tone == PillTone.danger ? Brand.dangerSoft : Brand.pale,
          borderRadius: BorderRadius.circular(Brand.radiusSm),
        ),
        child: Text(
          context.tr(text),
          style: TextStyle(
            color: tone == PillTone.danger ? Brand.danger : Brand.accentStrong,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
    return [
      if (event.isCancelled)
        banner(
          'This event was cancelled. Tickets can no longer be bought.',
          PillTone.danger,
        )
      else if (event.isSuspended)
        banner(
          'This event is temporarily suspended. Ticket sales are paused.',
          PillTone.danger,
        )
      else if (event.isCompleted)
        banner('This event has ended.', PillTone.accent)
      else if (event.registrationNotOpenYet(DateTime.now()))
        banner(
          '${context.tr('Registration opens')} '
          '${formatDateTime(event.registrationOpensAt!, event.timezone)}',
          PillTone.accent,
        )
      else if (event.registrationClosed(DateTime.now()))
        banner('Registration closed', PillTone.danger),
    ];
  }

  Widget _seatSection(BuildContext context, EventDetail event) {
    final map = ref.watch(seatMapProvider(event.id));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          context.tr('Choose your seats'),
          trailing: _holds.isEmpty
              ? null
              : CountdownChip(
                  key: ValueKey(_holds.first.id),
                  deadline: _holds
                      .map((h) => h.expiresAt)
                      .reduce((a, b) => a.isBefore(b) ? a : b),
                  onExpired: _holdsExpired,
                ),
        ),
        AsyncBody<SeatMap>(
          value: map,
          onRetry: () => ref.invalidate(seatMapProvider(event.id)),
          builder: (context, m) => SeatPicker(
            map: m,
            selectedIds: {for (final s in _seats) s.seatId},
            onToggle: (c) => _toggleSeat(c, _totalQuantity),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _seats.isEmpty
              ? context.tr('No seats chosen yet.')
              : '${context.tr('Your seats')}: ${_seats.map((s) => s.label).join('; ')}',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 10),
        if (_holds.isEmpty)
          OutlinedButton.icon(
            onPressed: _seats.length == _totalQuantity && !_holding
                ? _holdSeats
                : null,
            icon: _holding
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.event_seat_outlined),
            label: Text(
              '${context.tr('Hold seats')} (${_seats.length}/$_totalQuantity)',
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: _releaseSeats,
            icon: const Icon(Icons.lock_open_outlined),
            label: Text(context.tr('Release seats')),
          ),
      ],
    );
  }

  Widget _promoSection(BuildContext context) {
    final applied = _appliedCode != null && _quote != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _promo,
                enabled: !applied,
                textCapitalization: TextCapitalization.characters,
                maxLength: 32,
                decoration: InputDecoration(
                  hintText: context.tr('Promo code'),
                  counterText: '',
                  errorText: _promoError == null
                      ? null
                      : context.tr(_promoError!),
                ),
                onSubmitted: (_) => _applyPromo(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 52,
              child: applied
                  ? OutlinedButton(
                      onPressed: _removePromo,
                      child: Text(context.tr('Remove')),
                    )
                  : FilledButton(
                      onPressed: _checkingPromo ? null : _applyPromo,
                      child: _checkingPromo
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(context.tr('Apply')),
                    ),
            ),
          ],
        ),
        if (applied)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${_appliedCode!} ${context.tr('applied')}: -${formatMoney(_quote!.discountMinor, currency: _quote!.currency)}',
              style: const TextStyle(
                color: Brand.success,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.value, {this.bold = false, this.color});

  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      fontSize: bold ? 17 : 15,
      color: color,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _TicketTypeTile extends StatelessWidget {
  const _TicketTypeTile({
    required this.type,
    required this.event,
    required this.quantity,
    required this.enabled,
    required this.onChanged,
  });

  final TicketType type;
  final EventDetail event;
  final int quantity;
  final bool enabled;
  final ValueChanged<int> onChanged;

  /// Why this ticket cannot be bought right now, or null if it can.
  String? _unavailableReason() {
    if (type.sellable && !type.soldOut) return null;
    if (type.soldOut) return 'Sold out';
    if (!type.isFree && !event.paidSalesActive) {
      return 'Paid tickets are not on sale yet: the organizer has not '
          'activated paid sales for this event.';
    }
    final now = DateTime.now();
    if (type.salesStartAt != null && type.salesStartAt!.isAfter(now)) {
      return 'Sales start ${formatDateTime(type.salesStartAt!, event.timezone)}';
    }
    if (type.salesEndAt != null && type.salesEndAt!.isBefore(now)) {
      return 'Sales ended';
    }
    return 'Not on sale';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reason = _unavailableReason();
    final max = type.purchasableMax;
    final active = enabled && reason == null;
    return InfoCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(type.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  formatMoney(
                    type.priceMinor,
                    currency: type.currency,
                    free: context.tr('Free'),
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Brand.accentStrong,
                  ),
                ),
                if (type.description != null && type.description!.isNotEmpty)
                  Text(
                    type.description!,
                    style: const TextStyle(color: Brand.muted),
                  ),
                if (reason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      context.tr(
                        reason.startsWith('Sales start')
                            ? 'Sales not started yet'
                            : reason,
                      ),
                      style: const TextStyle(color: Brand.danger),
                    ),
                  )
                else
                  Text(
                    '${type.quantityAvailable} ${context.tr('left')} · '
                    '${context.tr('max')} ${type.maxPerOrder} ${context.tr('per order')}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (active)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.outlined(
                  tooltip: context.tr('Remove one'),
                  onPressed: quantity > 0
                      ? () => onChanged(quantity - 1)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    '$quantity',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton.outlined(
                  tooltip: context.tr('Add one'),
                  onPressed: quantity < max
                      ? () => onChanged(quantity + 1)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
