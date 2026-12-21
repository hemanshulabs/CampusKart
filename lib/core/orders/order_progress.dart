import 'dart:async';
import 'package:flutter/material.dart';
import 'campus_order.dart';

/// Refresh only visible order screens. Existing manual refresh stays available.
mixin OrderUpdates<T extends StatefulWidget> on State<T> {
  Timer? _updates;

  void announceChanges(List<CampusOrder> previous, List<CampusOrder> current) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    for (final order in current) {
      final old = previous.where((o) => o.id == order.id).firstOrNull;
      final change = order.portions
          .where(
            (part) =>
                old == null ||
                !old.portions.any(
                  (p) => p.id == part.id && p.status == part.status,
                ),
          )
          .firstOrNull;
      if (old != null &&
          change == null &&
          old.status == order.status &&
          old.alert == order.alert) {
        continue;
      }
      final message =
          order.alert ??
          (old == null
              ? 'New order'
              : change == null
              ? order.status
              : '${change.name} - ${change.status}');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${order.orderReference}: $message')),
      );
      break;
    }
  }

  void watchOrders(Future<void> Function() refresh) {
    _updates = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          ModalRoute.of(context)?.isCurrent == true) {
        unawaited(refresh());
      }
    });
  }

  @override
  void dispose() {
    _updates?.cancel();
    super.dispose();
  }
}

class OrderProgress extends StatelessWidget {
  const OrderProgress(
    this.order, {
    super.key,
    this.overrideAction,
    this.showActor = false,
  });
  final CampusOrder order;
  final Widget Function(OrderPortion)? overrideAction;
  final bool showActor;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (order.portions.length > 1)
        const Padding(
          padding: EdgeInsets.only(bottom: 2),
          child: Text(
            'Supplier progress',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
          ),
        ),
      for (final part in order.portions)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F1F3),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${part.name}  /  ${part.status == 'placed' ? 'Awaiting acceptance' : part.status[0].toUpperCase() + part.status.substring(1)}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: part.excluded
                      ? Theme.of(context).colorScheme.error
                      : null,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                part.items,
                style: const TextStyle(fontSize: 13, height: 1.35),
              ),
              const SizedBox(height: 4),
              Text(
                '${part.amount}  ·  ${part.excluded
                    ? 'Removed from order'
                    : part.collected > 0
                    ? 'Collected at pickup'
                    : order.paymentStatus == 'paid'
                    ? 'Paid'
                    : order.paymentMethod == 'pay_at_pickup'
                    ? 'Pay at pickup'
                    : 'Online payment pending'}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (part.reason != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Reason: ${part.reason}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              if (showActor)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${part.actorRole ?? "Staff"}  ·  ${MaterialLocalizations.of(context).formatShortDate(part.updated)} ${TimeOfDay.fromDateTime(part.updated).format(context)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (overrideAction != null) ...[
                const SizedBox(height: 8),
                overrideAction!(part),
              ],
            ],
          ),
        ),
    ],
  );
}
