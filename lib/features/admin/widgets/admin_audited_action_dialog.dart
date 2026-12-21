import 'package:flutter/material.dart';

import '../../../core/auth/campus_api_client.dart';
import '../../../core/config/app_theme.dart';

String adminLoadFailureMessage(Object error, String resource) =>
    error is CampusApiException
    ? switch (error.statusCode) {
        401 => 'Your session has expired. Sign in again to continue.',
        403 =>
          '$resource access is unavailable. Contact the CampusKart administrator.',
        400 => error.message,
        _ =>
          '$resource is temporarily unavailable. Retry when the service is ready.',
      }
    : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';

/// An audited form owns its controllers through the closing animation.
class AdminAuditedActionDialog<T> extends StatefulWidget {
  const AdminAuditedActionDialog({
    super.key,
    required this.title,
    required this.actionLabel,
    required this.submit,
    this.nameLabel,
    this.isResolution = false,
  });
  final String title;
  final String actionLabel;
  final String? nameLabel;
  final bool isResolution;
  final Future<T> Function(String name, String reason) submit;

  @override
  State<AdminAuditedActionDialog<T>> createState() =>
      _AdminAuditedActionDialogState<T>();
}

class _AdminAuditedActionDialogState<T>
    extends State<AdminAuditedActionDialog<T>> {
  final _name = TextEditingController();
  final _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final reason = _reason.text.trim();
    if (widget.isResolution && (reason.length < 5 || reason.length > 1000)) {
      setState(() => _error = 'Enter a resolution of 5 to 1000 characters.');
      return;
    }
    if ((widget.nameLabel != null && name.isEmpty) || reason.length < 3) {
      setState(
        () => _error = widget.nameLabel != null && name.isEmpty
            ? 'Enter a category name.'
            : 'Enter a reason of at least 3 characters.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.submit(name, reason);
      if (!mounted) return;
      setState(() => _saving = false);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is CampusApiException
            ? error.message
            : 'Unable to confirm the change. Your edits are retained; reconnect and retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.nameLabel != null) ...[
              TextField(
                controller: _name,
                enabled: !_saving,
                decoration: InputDecoration(labelText: widget.nameLabel),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _reason,
              enabled: !_saving,
              minLines: 2,
              maxLines: 4,
              maxLength: widget.isResolution ? 1000 : null,
              decoration: widget.isResolution
                  ? const InputDecoration(
                      labelText: 'Resolution',
                      helperText:
                          'Visible to the staff member. Do not include private payment details.',
                      helperMaxLines: 4,
                    )
                  : const InputDecoration(
                      labelText: 'Audit reason',
                      helperText: 'Required and recorded (min 3 characters).',
                    ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: KartColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: KartColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: KartColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        semanticsLabel: _error,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Saving audited change',
                  ),
                )
              : Text(widget.actionLabel),
        ),
      ],
    ),
  );
}
