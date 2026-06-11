import 'package:flutter/material.dart';

class FinanceReportCard extends StatelessWidget {

  final double expenses;

  const FinanceReportCard({
    super.key,
    required this.expenses,
  });

  @override
  Widget build(BuildContext context) {

    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          const Text(
            "Finance Report",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [

              const Text("Total Expenses"),

              Text(
                "Rs ${expenses.toStringAsFixed(0)}",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),

            ],
          ),

        ],
      ),
    );
  }
}