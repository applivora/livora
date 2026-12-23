import 'package:flutter/material.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

/// Everything typed or chosen in a form, in a shape that saves as JSON.
class FormAnswers {
  final Map<String, TextEditingController> _texts = {};
  final Map<String, dynamic> _values = {};

  TextEditingController text(String key) =>
      _texts.putIfAbsent(key, TextEditingController.new);

  String trimmed(String key) => text(key).text.trim();
  int? amount(String key) => parseMoney(text(key).text);

  void operator []=(String key, dynamic value) {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }

  String? string(String key) => _values[key] as String?;
  int? number(String key) => (_values[key] as num?)?.toInt();
  double? decimal(String key) => (_values[key] as num?)?.toDouble();
  bool flag(String key) => _values[key] == true;
  List<String> list(String key) => [
    for (final v in (_values[key] as List?) ?? const []) '$v',
  ];
  DateTime? date(String key) => DateTime.tryParse(string(key) ?? '');

  TimeOfDay? time(String key) {
    final parts = (string(key) ?? '').split(':').map(int.tryParse).toList();
    if (parts.length != 2 || parts.contains(null)) return null;
    return TimeOfDay(hour: parts[0]!, minute: parts[1]!);
  }

  Map<String, dynamic> toJson() => {
    'texts': {
      for (final e in _texts.entries)
        if (e.value.text.isNotEmpty) e.key: e.value.text,
    },
    'values': _values,
  };

  void restore(Map<String, dynamic> json) {
    for (final c in _texts.values) {
      c.clear();
    }
    (json['texts'] as Map? ?? {}).forEach((k, v) => text('$k').text = '$v');
    _values
      ..clear()
      ..addAll(Map<String, dynamic>.from(json['values'] as Map? ?? {}));
    if (json['step'] != null) _values['step'] = json['step'];
  }

  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
  }
}

/// PaymentService reports these through its failure callback although money may
/// already have been taken, so they must not lead to a second payment.
bool paymentMayHaveGoneThrough(String error) => const [
  'Payment successful',
  'Payment received',
  'Verification failed',
].any(error.startsWith);
