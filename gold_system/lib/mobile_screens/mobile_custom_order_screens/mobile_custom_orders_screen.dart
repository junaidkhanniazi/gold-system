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
import '../../models/custom_order.dart';
import '../../providers/custom_order_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/karigar_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../../services/custom_order_receipt_pdf_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_add_custom_order_modal.dart';
import 'mobile_edit_custom_order_modal.dart';
import 'mobile_view_custom_order_modal.dart';

/// Modern Atelier mobile custom orders list.
class MobileCustomOrdersScreen extends StatefulWidget {
  const MobileCustomOrdersScreen({super.key});

  @override
  State<MobileCustomOrdersScreen> createState() =>
      _MobileCustomOrdersScreenState();
}

class _MobileCustomOrdersScreenState extends State<MobileCustomOrdersScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final customerProvider = context.read<CustomerProvider>();
      final karigarProvider = context.read<KarigarProvider>();
      final orderProvider = context.read<CustomOrderProvider>();
      if (customerProvider.customers.isEmpty) {
        await customerProvider.loadCustomers();
      }
      if (karigarProvider.karigars.isEmpty) {
        await karigarProvider.loadKarigars();
      }
      if (orderProvider.orders.isEmpty) {
        await orderProvider.loadOrders();
      }
    });
  }

  CustomOrderReceiptData _buildReceiptData(
    CustomOrderModel order,
    String customerName,
    String? customerPhone,
    String karigarName,
    SettingsProvider stp,
  ) {
    return CustomOrderReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      orderId: order.id?.toString(),
      date: order.createdOn?.toString().split('T').first ?? '',
      deliveryDate: order.deliveryDate,
      customerName: customerName,
      customerPhone: customerPhone,
      karigarName: karigarName,
      itemDescription: order.designDetails,
      estimatedWeight: (order.estimatedWeight ?? 0).toDouble(),
      advancePaid: (order.advancePayment ?? 0).toDouble(),
      totalAmount: (order.advancePayment ?? 0).toDouble(),
      status: order.status,
    );
  }

  Future<void> _handleWhatsApp(
    CustomOrderModel order,
    String customerName,
    String? customerPhone,
    String karigarName,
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
        order,
        customerName,
        customerPhone,
        karigarName,
        stp,
      );
      final bytes = await CustomOrderReceiptPdfService.generate(receiptData);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/order_${order.id ?? DateTime.now().millisecondsSinceEpoch}.pdf',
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
    CustomOrderModel order,
    String customerName,
    String? customerPhone,
    String karigarName,
  ) async {
    final stp = context.read<SettingsProvider>();
    try {
      final receiptData = _buildReceiptData(
        order,
        customerName,
        customerPhone,
        karigarName,
        stp,
      );
      await Printing.layoutPdf(
        name: 'Order_${order.id}',
        onLayout: (_) =>
            CustomOrderReceiptPdfService.generate(receiptData),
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
              'Custom order receipt from ${shopName ?? "Assan Jewel"}',
        });
        return;
      } catch (_) {
        // fall through
      }
    }
    final msg = Uri.encodeComponent(
      'Custom order receipt from ${shopName ?? "Assan Jewel"}',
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
    final provider = context.watch<CustomOrderProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final karigarProvider = context.watch<KarigarProvider>();
    final orders = provider.filteredOrders;

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Custom Orders'),
      title: 'Custom orders',
      subtitle: '${orders.length} orders',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      fab: PermissionGuard(
        module: 'Work',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddCustomOrderModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('Add order', style: DsType.bodyStrong()),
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
                hintText: 'Search orders…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadOrders(),
                    child: orders.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.design_services_outlined,
                                title: 'No custom orders',
                                body:
                                    'New design orders will appear here.',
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
                            itemCount: orders.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              final order = orders[index];
                              String customerName = 'Unknown customer';
                              String? customerPhone;
                              String karigarName = 'Unknown karigar';
                              try {
                                final c = customerProvider.customers
                                    .firstWhere(
                                        (c) => c.id == order.customerId);
                                customerName = c.name;
                                customerPhone = c.phone;
                              } catch (_) {}
                              try {
                                karigarName = karigarProvider.karigars
                                        .firstWhere(
                                            (k) => k.id == order.karigarId)
                                        .name ??
                                    'Unknown karigar';
                              } catch (_) {}
                              return _OrderCard(
                                order: order,
                                customerName: customerName,
                                karigarName: karigarName,
                                onView: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileViewCustomOrderModal(order: order),
                                ),
                                onWhatsApp: () => _handleWhatsApp(
                                  order,
                                  customerName,
                                  customerPhone,
                                  karigarName,
                                ),
                                onPrint: () => _handlePrint(
                                  order,
                                  customerName,
                                  customerPhone,
                                  karigarName,
                                ),
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileEditCustomOrderModal(order: order),
                                ),
                                onDelete: () =>
                                    _confirmDelete(order.id!, provider),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, CustomOrderProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete order', style: DsType.h3()),
        content: Text(
          'Are you sure you want to delete this custom order?',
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
              await provider.deleteOrder(id);
            },
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.customerName,
    required this.karigarName,
    required this.onView,
    required this.onWhatsApp,
    required this.onPrint,
    required this.onEdit,
    required this.onDelete,
  });
  final CustomOrderModel order;
  final String customerName;
  final String karigarName;
  final VoidCallback onView;
  final VoidCallback onWhatsApp;
  final VoidCallback onPrint;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  Color _statusTone(String? s) {
    switch (s?.toLowerCase()) {
      case 'completed':
      case 'delivered':
        return DsColors.success;
      case 'in progress':
        return DsColors.gold700;
      default:
        return DsColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusTone = _statusTone(order.status);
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
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusTone.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  (order.status ?? 'Pending').toUpperCase(),
                  style: DsType.label(color: statusTone),
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          _InfoRow(
            icon: Icons.precision_manufacturing_outlined,
            label: 'Karigar',
            value: karigarName,
          ),
          const SizedBox(height: 4),
          _InfoRow(
            icon: Icons.scale_outlined,
            label: 'Weight',
            value: '${order.estimatedWeight ?? 0} g',
          ),
          const SizedBox(height: 4),
          _InfoRow(
            icon: Icons.calendar_today_rounded,
            label: 'Delivery',
            value: order.deliveryDate ?? 'Not set',
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PermissionGuard(
                module: 'Work',
                action: PermissionAction.read,
                child: _ActionIcon(
                  icon: Icons.visibility_outlined,
                  tone: DsColors.gold600,
                  onTap: onView,
                ),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: DsColors.textSecondary),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: DsType.small(color: DsColors.textSecondary),
        ),
        Expanded(
          child: Text(
            value,
            style: DsType.smallStrong(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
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
