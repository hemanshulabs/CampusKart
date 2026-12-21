import 'package:flutter/material.dart';
import '../../core/orders/campus_order.dart';

String supplierAction(String next, String label) => switch (next) {
  'accepted' => 'Accept order',
  'completed' => 'Confirm collection',
  _ => 'Mark $label',
};

Future<bool> confirmPickup(BuildContext context, CampusOrder order) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Confirm collection?'),
        content: Text(
          order.needsCash
              ? 'Confirm you received ${order.formattedTotal} for your items and handed them to the customer.'
              : 'Payment already recorded. Confirm you handed over your items. Do not collect payment again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(order.needsCash ? 'Paid and collected' : 'Collected'),
          ),
        ],
      ),
    ) ??
    false;

Future<String?> rejectionReason(BuildContext context) {
  String reason = '';
  return showDialog<String>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('Reject your items?'),
        content: TextField(
          autofocus: true,
          maxLength: 300,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Reason visible to staff',
            helperText: 'At least 3 characters',
          ),
          onChanged: (value) => update(() => reason = value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: reason.length < 3
                ? null
                : () => Navigator.pop(dialog, reason),
            child: const Text('Reject order'),
          ),
        ],
      ),
    ),
  );
}
