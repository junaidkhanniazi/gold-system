import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CustomFormField extends StatelessWidget {
  final TextEditingController controller;
  final String labelEn;
  final String labelUr;
  final IconData icon;

  final String? hintText;
  final String? Function(String?)? validator;

  final int maxLines;
  final bool readOnly;
  final bool enabled;

  final TextInputType keyboardType;
  final Function(String)? onChanged;

  final Widget? suffixIcon;
  final List<TextInputFormatter>? inputFormatters;

  const CustomFormField({
    super.key,
    required this.controller,
    required this.labelEn,
    required this.labelUr,
    required this.icon,
    this.validator,
    this.maxLines = 1,
    this.hintText,
    this.readOnly = false,
    this.enabled = true,
    this.keyboardType = TextInputType.text,
    this.onChanged,
    this.suffixIcon,
    this.inputFormatters, 
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        /// LABEL
        // ✅ FittedBox and Wrap prevent the 19px overflow error on tight desktop/tablet layouts
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              // --- ENGLISH LABEL ---
              Text(
                labelEn,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Color(0xff1E1E2D),
                ),
              ),

              // --- URDU LABEL ---
              Text.rich(
                TextSpan(
                  // Style for the brackets
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                  children: [
                    const TextSpan(text: "( "),
                    TextSpan(
                      text: labelUr,
                      // Style specifically for the Urdu text
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const TextSpan(text: " )"),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        /// FIELD
        TextFormField(
          controller: controller,
          validator: validator,
          maxLines: maxLines,
          readOnly: readOnly,
          enabled: enabled,
          keyboardType: keyboardType,
          onChanged: onChanged,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: Icon(icon, color: const Color(0xffD4A95E)),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: Colors.grey.shade50,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Colors.grey),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Colors.grey),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xffD4A95E), width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Colors.red),
            ),
          ),
        ),
      ],
    );
  }
}
