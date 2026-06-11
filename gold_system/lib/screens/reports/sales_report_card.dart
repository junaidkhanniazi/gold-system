import 'package:flutter/material.dart';

class SalesReportCard extends StatelessWidget {

  final double todaySales;
  final int todayExchanges;

  const SalesReportCard({
    super.key,
    required this.todaySales,
    required this.todayExchanges,
  });

  @override
  Widget build(BuildContext context) {

    return _card(
      title: "Sales Report",
      children: [

        _item("Today Sales", "Rs ${todaySales.toStringAsFixed(0)}"),

        const Divider(),

        _item("Today Exchanges", todayExchanges.toString()),

      ],
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          ...children

        ],
      ),
    );
  }

  Widget _item(String label, String value) {

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [

        Text(label),

        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),

      ],
    );
  }
}