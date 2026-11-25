import 'dart:async';

import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';

/// "mm:ss" until [deadline]; calls [onExpired] once when it reaches zero.
class CountdownChip extends StatefulWidget {
  const CountdownChip({
    required this.deadline,
    this.label = 'Held for',
    this.onExpired,
    this.clock = DateTime.now,
    super.key,
  });

  final DateTime deadline;
  final String label;
  final VoidCallback? onExpired;
  final DateTime Function() clock;

  @override
  State<CountdownChip> createState() => _CountdownChipState();
}

class _CountdownChipState extends State<CountdownChip> {
  Timer? _timer;
  late Duration _left;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _left = _remaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (_left == Duration.zero) _fire();
  }

  Duration _remaining() {
    final d = widget.deadline.difference(widget.clock());
    return d.isNegative ? Duration.zero : d;
  }

  void _tick() {
    if (!mounted) return;
    setState(() => _left = _remaining());
    if (_left == Duration.zero) _fire();
  }

  void _fire() {
    if (_fired) return;
    _fired = true;
    _timer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onExpired?.call();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = _left.inMinutes.toString().padLeft(2, '0');
    final s = (_left.inSeconds % 60).toString().padLeft(2, '0');
    final urgent = _left < const Duration(minutes: 2);
    final color = urgent ? Brand.danger : Brand.accentStrong;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: urgent ? Brand.dangerSoft : Brand.pale,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            '${context.tr(widget.label)} $m:$s',
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
