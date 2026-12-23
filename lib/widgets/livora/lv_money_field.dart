import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/livora_tokens.dart';

/// Groups digits the Indian way: 1,00,000.
String formatIndian(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return digits;
  final head = digits.substring(0, digits.length - 3);
  final tail = digits.substring(digits.length - 3);
  final grouped = head.replaceAllMapped(
    RegExp(r'(\d)(?=(\d\d)+$)'),
    (m) => '${m[1]},',
  );
  return '$grouped,$tail';
}

int? parseMoney(String text) =>
    int.tryParse(text.replaceAll(RegExp(r'[^0-9]'), ''));

class IndianNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 9) digits = digits.substring(0, 9);
    final text = digits.isEmpty ? '' : formatIndian(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class LvMoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;
  final String? errorText;

  const LvMoneyField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [IndianNumberFormatter()],
      onChanged: onChanged,
      style: t.body,
      decoration: InputDecoration(
        labelText: label,
        prefixText: '₹ ',
        errorText: errorText,
      ),
    );
  }
}
