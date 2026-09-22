import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/old_gold_provider.dart';

/// Compact strip: jewellery + old-gold weight and purchase cost in shop.
/// Exchange is not included.
class ShopStockSummaryBanner extends StatelessWidget {
  const ShopStockSummaryBanner({super.key, this.dense = false});

  final bool dense;

  static final _fmt = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context) {
    final inv = context.watch<InventoryProvider>();
    final oldGold = context.watch<OldGoldProvider>();
    final weight =
        inv.totalNetWeightOnHand + oldGold.totalWeightOnHand;
    final cost =
        inv.totalPurchaseValueOnHand + oldGold.totalPaidOnHand;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? DsSpacing.md : DsSpacing.lg,
        vertical: dense ? DsSpacing.sm : DsSpacing.md,
      ),
      decoration: BoxDecoration(
        color: DsColors.gold50,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.gold200),
      ),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: dense ? 16 : 18,
            color: DsColors.gold700,
          ),
          SizedBox(width: dense ? DsSpacing.sm : DsSpacing.md),
          Expanded(
            child: Text(
              'In shop · ${GoldCalc.trimWeight(weight)} g · '
              'Rs ${_fmt.format(cost.round())} '
              '(jewellery + old gold)',
              style: DsType.smallStrong(color: DsColors.gold700),
            ),
          ),
        ],
      ),
    );
  }
}
