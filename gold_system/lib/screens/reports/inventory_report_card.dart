import 'package:flutter/material.dart';

class InventoryReportCard extends StatelessWidget {

  final double inventoryValue;

  const InventoryReportCard({
    super.key,
    required this.inventoryValue,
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
            "Inventory Report",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [

              const Text("Total Inventory Value"),

              Text(
                "Rs ${inventoryValue.toStringAsFixed(0)}",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),

            ],
          ),

        ],
      ),
    );
  }
}