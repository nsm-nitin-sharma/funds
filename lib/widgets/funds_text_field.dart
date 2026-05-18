import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FundsTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;
  final onChanged;

  /// Optional colour overrides (otherwise they default to onBackground)
  final Color? labelColor;
  final Color? borderColor;

  const FundsTextField({
    Key? key,
    required this.label,
    required this.controller,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.done,
    this.validator,
    this.inputFormatters,
    this.labelColor,
    this.borderColor,
    this.onChanged,
  }) : super(key: key);

  InputDecoration _decoration(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onBg = scheme.onBackground;
    final bColor = borderColor ?? onBg;
    final lColor = labelColor ?? onBg;

    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(fontSize: 16, color: lColor),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      border: OutlineInputBorder(
        borderSide: BorderSide(color: bColor, width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: bColor, width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: bColor, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: _decoration(context),
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
    );
  }
}
