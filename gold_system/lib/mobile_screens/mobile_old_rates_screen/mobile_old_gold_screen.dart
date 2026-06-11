import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../../services/old_gold_receipt_pdf_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_add_old_gold_purchase_modal.dart';
import 'mobile_edit_old_gold_purchase_modal.dart';
import 'mobile_view_old_gold_purchase_modal.dart';

/// Modern Atelier mobile old-gold purchases list.
class MobileOldGoldScreen extends StatefulWidget {
  const MobileOldGoldScreen({super.key});

  @override
  State<MobileOldGoldScreen> createState() => _MobileOldGoldScreenState();
}

class _MobileOldGoldScreenState extends State<MobileOldGoldScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CustomerProvider>().loadCustomers();
      context.read<OldGoldProvider>().loadPurchases();
      context.read<SettingsProvider>().loadSettings();
    });
  }

  OldGoldReceiptData _buildReceiptData(
    OldGoldPurchaseModel purchase,
    CustomerModel? customer,
    SettingsProvider stp,
  ) {
    final gross = purchase.grossWeight ?? 0;
    final finalW = purchase.finalWeight ?? 0;
    return OldGoldReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      purchaseId: purchase.id?.toString(),
      date: purchase.createdOn?.split('T').first ?? '',
      customerName: customer?.name,
      customerPhone: customer?.phone,
      grossWeight: gross,
      deductions: gross - finalW,
      finalWeight: finalW,
      rateUsed: purchase.rateUsed ?? 0,
      totalPaid: purchase.totalPaid ?? 0,
    );
  }

  Future<void> _handleWhatsApp(
    OldGoldPurchaseModel purchase,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    final phone = customer?.phone.trim() ?? '';
    if (phone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('WhatsApp not available — phone is missing.'),
          ),
        );
      }
      return;
    }
    try {
      final receiptData = _buildReceiptData(purchase, customer, stp);
      final bytes = await OldGoldReceiptPdfService.generate(receiptData);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/old_gold_${purchase.id ?? DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      await file.writeAsBytes(bytes);
      await _openWhatsAppWithPdf(phone, file.path, stp.settings?.shopName);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('WhatsApp share failed: $e')),
      );
    }
  }

  Future<void> _handlePrint(
    OldGoldPurchaseModel purchase,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    try {
      final receiptData = _buildReceiptData(purchase, customer, stp);
      await Printing.layoutPdf(
        name: 'OldGold_${purchase.id}',
        onLayout: (_) => OldGoldReceiptPdfService.generate(receiptData),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Print failed: $e')),
      );
    }
  }

  Future<void> _openWhatsAppWithPdf(
    String phone,
    String filePath,
    String? shopName,
  ) async {
    var cleanPhone = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    if (!cleanPhone.startsWith('+')) {
      cleanPhone =
          '+92${cleanPhone.startsWith('0') ? cleanPhone.substring(1) : cleanPhone}';
    }
    if (Platform.isAndroid) {
      const platform = MethodChannel('whatsapp_share');
      try {
        await platform.invokeMethod('shareToWhatsApp', {
          'phone': cleanPhone,
          'filePath': filePath,
          'message':
              'Old gold purchase receipt from ${shopName ?? "Assan Jewel"}',
        });
        return;
      } catch (_) {
        // fall through
      }
    }
    final msg = Uri.encodeComponent(
      'Old gold purchase receipt from ${shopName ?? "Assan Jewel"}',
    );
    final waUrl =
        Uri.parse('whatsapp://send?phone=$cleanPhone&text=$msg');
    if (await canLaunchUrl(waUrl)) {
      await launchUrl(waUrl);
    } else {
      throw Exception('WhatsApp is required to share the receipt.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OldGoldProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final purchases = provider.filteredPurchases;

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Old Gold Purchase'),
      title: 'Old gold',
      subtitle: '${purchases.length} purchases',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      fab: PermissionGuard(
        module: 'Sales',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddOldGoldPurchaseModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('Add purchase', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: (val) => provider.setSearchQuery(
                val,
                customerProvider.customers,
              ),
              decoration: const InputDecoration(
                hintText: 'Search customer…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadPurchases(),
                    child: purchases.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.account_balance_outlined,
                                title: 'No old gold purchases',
                                body:
                                    'Customer trade-ins will appear here.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              DsSpacing.md,
                              0,
                              DsSpacing.md,
                              DsSpacing.xxl + 56,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: purchases.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              final purchase = purchases[index];
                              CustomerModel? customer;
                              try {
                                customer = customerProvider.customers
                                    .firstWhere(
                                        (c) => c.id == purchase.customerId);
                              } catch (_) {}
                              return _PurchaseCard(
                                purchase: purchase,
                                customerName:
                                    customer?.name ?? 'Unknown customer',
                                onView: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileViewOldGoldPurchaseModal(
                                    purchase: purchase,
                                  ),
                                ),
                                onWhatsApp: () =>
                                    _handleWhatsApp(purchase, customer),
                                onPrint: () =>
                                    _handlePrint(purchase, customer),
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileEditOldGoldPurchaseModal(
                                    purchase: purchase,
                                  ),
                                ),
                                onDelete: () =>
                                    _confirmDelete(purchase.id!, provider),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, OldGoldProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete purchase', style: DsType.h3()),
        content: Text(
          'Are you sure you want to delete this old-gold purchase?',
          style: DsType.body(),
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
          ),
          AppButton.danger(
            label: 'Delete',
            icon: Icons.delete_outline_rounded,
            onPressed: () async {
              Navigator.pop(context);
              await provider.deletePurchase(id);
            },
          ),
        ],
      ),
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({
    required this.purchase,
    required this.customerName,
    required this.onView,
    required this.onWhatsApp,
    required this.onPrint,
    required this.onEdit,
    required this.onDelete,
  });
  final OldGoldPurchaseModel purchase;
  final String customerName;
  final VoidCallback onView;
  final VoidCallback onWhatsApp;
  final VoidCallback onPrint;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: DsColors.gold500.withValues(alpha: .14),
                  borderRadius: DsRadius.smR,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.account_balance_outlined,
                  color: DsColors.gold700,
                  size: 18,
                ),
              ),
              const SizedBox(width: DsSpacing.sm + 2),
              Expanded(
                child: Text(
                  customerName,
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          Row(
            children: [
              Expanded(
                child: _Meta(
                  label: 'Weight',
                  value:
                      '${purchase.finalWeight?.toStringAsFixed(3) ?? "0"} g',
                ),
              ),
              Expanded(
                child: _Meta(
                  label: 'Rate',
                  value:
                      'Rs ${purchase.rateUsed?.toStringAsFixed(0) ?? "0"}',
                ),
              ),
              Expanded(
                child: _Meta(
                  label: 'Paid',
                  value:
                      'Rs ${purchase.totalPaid?.toStringAsFixed(0) ?? "0"}',
                  tone: DsColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _ActionIcon(
                icon: Icons.visibility_outlined,
                tone: DsColors.gold600,
                onTap: onView,
              ),
              const SizedBox(width: 6),
              _ActionIconFa(
                icon: FontAwesomeIcons.whatsapp,
                tone: const Color(0xFF25D366),
                onTap: onWhatsApp,
              ),
              const SizedBox(width: 6),
              _ActionIcon(
                icon: Icons.print_outlined,
                tone: DsColors.textSecondary,
                onTap: onPrint,
              ),
              const SizedBox(width: 6),
              PermissionGuard(
                module: 'Sales',
                action: PermissionAction.update,
                child: _ActionIcon(
                  icon: Icons.edit_outlined,
                  tone: DsColors.gold700,
                  onTap: onEdit,
                ),
              ),
              const SizedBox(width: 6),
              PermissionGuard(
                module: 'Sales',
                action: PermissionAction.delete,
                child: _ActionIcon(
                  icon: Icons.delete_outline_rounded,
                  tone: DsColors.danger,
                  onTap: onDelete,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.value, this.tone});
  final String label;
  final String value;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: DsType.label(color: DsColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(value, style: DsType.bodyStrong(color: tone)),
      ],
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.tone,
    required this.onTap,
  });
  final IconData icon;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: tone, size: 18),
      ),
    );
  }
}

class _ActionIconFa extends StatelessWidget {
  const _ActionIconFa({
    required this.icon,
    required this.tone,
    required this.onTap,
  });
  final IconData icon;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: FaIcon(icon, color: tone, size: 16),
      ),
    );
  }
}
