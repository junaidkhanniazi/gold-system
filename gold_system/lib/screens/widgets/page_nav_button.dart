import 'package:flutter/material.dart';

class PageNavButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  const PageNavButton({
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isActive ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive ? const Color(0xffD4A95E) : Colors.grey.shade300,
          ),
        ),
        child: Icon(
          icon,
          color: isActive ? const Color(0xffD4A95E) : Colors.grey.shade400,
          size: 20,
        ),
      ),
    );
  }
}