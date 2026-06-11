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
import '../../models/repair_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/repair_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../../services/repair_receipt_pdf_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_add_repair_modal.dart';
import 'mobile_edit_repair_modal.dart';
import 'mobile_view_repair_modal.dart';

/// Modern Atelier mobile repairs list.
class MobileRepairsScreen extends StatefulWidget {
  const MobileRepairsScreen({super.key});

  @override
  State<MobileRepairsScreen> createState() => _MobileRepairsScreenState();
}

class _MobileRepairsScreenState extends State<MobileRepairsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final customerProvider = context.read<CustomerProvider>();
      final repairProvider = context.read<RepairProvider>();
      final settingsProvider = context.read<SettingsProvider>();
      await Future.wait([
        if (customerProvider.customers.isEmpty)
          customerProvider.loadCustomers(),
        if (repairProvider.repairs.isEmpty) repairProvider.loadRepairs(),
        if (settingsProvider.settings == null)
          settingsProvider.loadSettings(),
      ]);
    });
  }

  RepairReceiptData _buildReceiptData(
    RepairModel repair,
    String customerName,
    String? customerPhone,
    SettingsProvider stp,
  ) {
    return RepairReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      repairId: repair.id?.toString(),
      date: repair.createdOn?.split('T').first ?? '',
      customerName: customerName,
      customerPhone: customerPhone,
      itemDescription: repair.itemDescription,
      weight: (repair.weight ?? 0).toDouble(),
      charges: (repair.charges ?? 0).toDouble(),
      status: repair.status,
      notes: repair.problem,
    );
  }

  Future<void> _handleWhatsApp(
    RepairModel repair,
    String customerName,
    String? customerPhone,
  ) async {
    final stp = context.read<SettingsProvider>();
    final phone = customerPhone?.trim() ?? '';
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
      final receiptData = _buildReceiptData(
        repair,
        customerName,
        customerPhone,
        stp,
      );
      final bytes = await RepairReceiptPdfService.generate(receiptData);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/repair_${repair.id ?? DateTime.now().millisecondsSinceEpoch}.pdf',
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
    RepairModel repair,
    String customerName,
    String? customerPhone,
  ) async {
    final stp = context.read<SettingsProvider>();
    try {
      final receiptData = _buildReceiptData(
        repair,
        customerName,
        customerPhone,
        stp,
      );
      await Printing.layoutPdf(
        name: 'Repair_${repair.id}',
        onLayout: (_) => RepairReceiptPdfService.generate(receiptData),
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
          'message': 'Repair receipt from ${shopName ?? "Assan Jewel"}',
        });
        return;
      } catch (_) {
        // fall through
      }
    }
    final msg = Uri.encodeComponent(
      'Repair receipt from ${shopName ?? "Assan Jewel"}',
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
    final provider = context.watch<RepairProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final repairs = provider.filteredRepairs;

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Repairs'),
      title: 'Repairs',
      subtitle: '${repairs.length} jobs',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      fab: PermissionGuard(
        module: 'Work',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddRepairModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('Add repair', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: provider.setSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Search repairs…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadRepairs(),
                    child: repairs.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.build_outlined,
                                title: 'No repairs yet',
                                body:
                                    'Logged repair jobs will show up here.',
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
                            itemCount: repairs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              final repair = repairs[index];
                              final customer = customerProvider.customers
                                  .where((c) => c.id == repair.customerId)
                                  .firstOrNull;
                              final customerName =
                                  customer?.name ?? 'Unknown';
                              final customerPhone = customer?.phone;
                              return _RepairCard(
                                repair: repair,
                                customerName: customerName,
                                onView: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileViewRepairModal(repair: repair),
                                ),
                                onWhatsApp: () => _handleWhatsApp(
                                  repair,
                                  customerName,
                                  customerPhone,
                                ),
                                onPrint: () => _handlePrint(
                                  repair,
                                  customerName,
                                  customerPhone,
                                ),
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileEditRepairModal(repair: repair),
                                ),
                                onDelete: () =>
                                    _confirmDelete(repair.id!, provider),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, RepairProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete repair', style: DsType.h3()),
        content: Text(
          'Are you sure you want to delete this repair record?',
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
              await provider.deleteRepair(id);
            },
          ),
        ],
      ),
    );
  }
}

class _RepairCard extends StatelessWidget {
  const _RepairCard({
    required this.repair,
    required this.customerName,
    required this.onView,
    required this.onWhatsApp,
    required this.onPrint,
    required this.onEdit,
    required this.onDelete,
  });
  final RepairModel repair;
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
              Expanded(
                child: Text(
                  customerName,
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _StatusChip(status: repair.status ?? 'Pending'),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            repair.itemDescription ?? 'No description',
            style: DsType.small(color: DsColors.textSecondary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          Row(
            children: [
              Expanded(
                child: _Meta(
                  label: 'Weight',
                  value: '${repair.weight ?? 0} g',
                ),
              ),
              Expanded(
                child: _Meta(
                  label: 'Charges',
                  value: 'Rs ${repair.charges ?? 0}',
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
                module: 'Work',
                action: PermissionAction.update,
                child: _ActionIcon(
                  icon: Icons.edit_outlined,
                  tone: DsColors.gold700,
                  onTap: onEdit,
                ),
              ),
              const SizedBox(width: 6),
              PermissionGuard(
                module: 'Work',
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    Color tone;
    switch (status.toLowerCase()) {
      case 'completed':
      case 'delivered':
        tone = DsColors.success;
        break;
      case 'in progress':
        tone = DsColors.gold700;
        break;
      default:
        tone = DsColors.textSecondary;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.toUpperCase(),
        style: DsType.label(color: tone),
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
