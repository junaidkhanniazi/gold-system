import 'package:flutter/material.dart';

class CustomDropdownField<T> extends StatelessWidget {

  final String labelEn;
  final String labelUr;
  final IconData icon;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final Function(T?) onChanged;

  const CustomDropdownField({
    super.key,
    required this.labelEn,
    required this.labelUr,
    required this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        /// LABEL
        Text(
          "$labelEn ($labelUr)",
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),

        const SizedBox(height:6),

        /// DROPDOWN
        DropdownButtonFormField<T>(
          dropdownColor: Colors.white,
          

          value: value,

          items: items,

          onChanged: onChanged,

          decoration: InputDecoration(
            fillColor: Colors.white,
          

            prefixIcon: Icon(icon),

            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),

            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),

          ),
        ),

      ],
    );
  }
}