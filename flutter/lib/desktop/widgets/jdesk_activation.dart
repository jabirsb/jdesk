import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';

// Office activation: the same key is asked for again every 30 days.
// This only gates the JDesk window; incoming (unattended) connections keep working.
const String _kJDeskActivationKey = 'JDESK-VIVID-2026';
const String _kJDeskActivatedAt = 'jdesk-activated-at';
const Duration _kJDeskActivationPeriod = Duration(days: 30);

bool _dialogOpen = false;
Timer? _recheckTimer;

bool _isActivationValid() {
  final ms = int.tryParse(bind.mainGetLocalOption(key: _kJDeskActivatedAt));
  if (ms == null) return false;
  final at = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  // A clock moved backwards also asks again.
  return !at.isAfter(now) && now.difference(at) < _kJDeskActivationPeriod;
}

String _normalize(String s) =>
    s.trim().toUpperCase().replaceAll(RegExp(r'[\s_]+'), '-');

void jdeskStartActivationCheck(BuildContext context) {
  _checkNow(context);
  _recheckTimer?.cancel();
  _recheckTimer = Timer.periodic(const Duration(hours: 1), (_) {
    if (context.mounted) _checkNow(context);
  });
}

void _checkNow(BuildContext context) {
  if (_dialogOpen || _isActivationValid()) return;
  _dialogOpen = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _ActivationDialog(),
  ).whenComplete(() => _dialogOpen = false);
}

class _ActivationDialog extends StatefulWidget {
  const _ActivationDialog();

  @override
  State<_ActivationDialog> createState() => _ActivationDialogState();
}

class _ActivationDialogState extends State<_ActivationDialog> {
  final _controller = TextEditingController();
  String? _error;
  final bool _renew = bind
      .mainGetLocalOption(key: _kJDeskActivatedAt)
      .isNotEmpty;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    if (_normalize(_controller.text) != _normalize(_kJDeskActivationKey)) {
      setState(() => _error = 'This activation key is not correct.');
      return;
    }
    await bind.mainSetLocalOption(
        key: _kJDeskActivatedAt,
        value: DateTime.now().millisecondsSinceEpoch.toString());
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(_renew ? 'Renew JDesk activation' : 'Activate JDesk'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_renew
                  ? 'Your 30-day activation has ended. Enter the activation key to continue.'
                  : 'Enter your activation key to start using JDesk.'),
              const SizedBox(height: 16),
              TextField(
                controller: _controller,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Activation key',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _activate(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => exit(0), child: const Text('Quit')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MyTheme.accent),
            onPressed: _activate,
            child: const Text('Activate'),
          ),
        ],
      ),
    );
  }
}
