import 'package:flutter/material.dart';

class GoldReportCard extends StatelessWidget {

  final double oldGoldPurchase;

  const GoldReportCard({
    super.key,
    required this.oldGoldPurchase,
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
            "Gold Report",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [

              const Text("Old Gold Purchase"),

              Text(
                "Rs ${oldGoldPurchase.toStringAsFixed(0)}",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),

            ],
          ),

        ],
      ),
    );
  }
}