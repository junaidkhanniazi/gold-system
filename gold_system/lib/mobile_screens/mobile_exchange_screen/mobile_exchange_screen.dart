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
import '../../models/exchange_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/exchange_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../../services/exchange_receipt_pdf_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_add_exchange_modal.dart';
import 'mobile_edit_exchange_modal.dart';
import 'mobile_exchange_view_modal.dart';

/// Modern Atelier mobile gold-exchanges list (grouped by customer).
class MobileExchangeScreen extends StatefulWidget {
  const MobileExchangeScreen({super.key});

  @override
  State<MobileExchangeScreen> createState() => _MobileExchangeScreenState();
}

class _MobileExchangeScreenState extends State<MobileExchangeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CustomerProvider>().loadCustomers();
      context.read<ExchangeProvider>().loadExchanges();
      context.read<SettingsProvider>().loadSettings();
    });
  }

  ExchangeReceiptData _buildReceiptData(
    ExchangeModel exchange,
    CustomerModel? customer,
    SettingsProvider stp,
  ) {
    return ExchangeReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      exchangeId: exchange.id?.toString(),
      date: exchange.createdOn?.split('T').first ?? '',
      customerName: customer?.name,
      customerPhone: customer?.phone,
      oldGoldWeight: exchange.oldGoldWeight ?? 0,
      oldGoldPurity: exchange.oldGoldPurity,
      oldGoldRate: exchange.oldGoldRate ?? 0,
      oldGoldValue: exchange.oldGoldValue ?? 0,
      newItemPrice: exchange.newItemPrice ?? 0,
      balanceAmount: exchange.balanceAmount ?? 0,
      notes: exchange.notes,
    );
  }

  Future<void> _handleWhatsApp(
    ExchangeModel exchange,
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
      final receiptData = _buildReceiptData(exchange, customer, stp);
      final bytes = await ExchangeReceiptPdfService.generate(receiptData);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/exchange_${exchange.id ?? DateTime.now().millisecondsSinceEpoch}.pdf',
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
              'Exchange receipt from ${shopName ?? "Assan Jewel"}',
        });
        return;
      } catch (_) {
        // fall through
      }
    }
    final msg = Uri.encodeComponent(
      'Exchange receipt from ${shopName ?? "Assan Jewel"}',
    );
    final waUrl =
        Uri.parse('whatsapp://send?phone=$cleanPhone&text=$msg');
    if (await canLaunchUrl(waUrl)) {
      await launchUrl(waUrl);
    } else {
      throw Exception('WhatsApp is required to share the receipt.');
    }
  }

  Future<void> _handlePrint(
    ExchangeModel exchange,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    try {
      final receiptData = _buildReceiptData(exchange, customer, stp);
      await Printing.layoutPdf(
        name: 'Exchange_${exchange.id}',
        onLayout: (_) => ExchangeReceiptPdfService.generate(receiptData),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Print failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final exchangeProvider = context.watch<ExchangeProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final exchanges = exchangeProvider.filteredExchanges;

    // Group by customer — show only the latest per customer.
    final Map<int, List<ExchangeModel>> grouped = {};
    for (final e in exchanges) {
      grouped.putIfAbsent(e.customerId ?? 0, () => []).add(e);
    }
    final groupedList = grouped.entries.toList();

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Gold Exchange'),
      title: 'Gold exchange',
      subtitle: '${groupedList.length} customers',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      fab: PermissionGuard(
        module: 'Sales',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddExchangeModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('Add exchange', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: (val) => exchangeProvider.setSearchQuery(
                val,
                customerProvider.customers,
              ),
              decoration: const InputDecoration(
                hintText: 'Search customer or balance…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: exchangeProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => exchangeProvider.loadExchanges(),
                    child: groupedList.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.swap_horiz_rounded,
                                title: 'No exchanges yet',
                                body: 'Recorded trade-ins will show up here.',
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
                            itemCount: groupedList.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              final entry = groupedList[index];
                              final latest = entry.value.last;
                              CustomerModel? customer;
                              try {
                                customer = customerProvider.customers
                                    .firstWhere((c) => c.id == entry.key);
                              } catch (_) {}
                              return _ExchangeCard(
                                exchange: latest,
                                customerName:
                                    customer?.name ?? 'Unknown customer',
                                onView: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) => MobileExchangeViewModal(
                                    exchange: latest,
                                  ),
                                ),
                                onWhatsApp: () =>
                                    _handleWhatsApp(latest, customer),
                                onPrint: () => _handlePrint(latest, customer),
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) => MobileEditExchangeModal(
                                    exchange: latest,
                                  ),
                                ),
                                onDelete: () => _confirmDelete(
                                  latest.id!,
                                  exchangeProvider,
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, ExchangeProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete exchange', style: DsType.h3()),
        content: Text(
          'Are you sure you want to delete this exchange?',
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
              await provider.deleteExchange(id);
              await provider.loadExchanges();
            },
          ),
        ],
      ),
    );
  }
}

class _ExchangeCard extends StatelessWidget {
  const _ExchangeCard({
    required this.exchange,
    required this.customerName,
    required this.onView,
    required this.onWhatsApp,
    required this.onPrint,
    required this.onEdit,
    required this.onDelete,
  });
  final ExchangeModel exchange;
  final String customerName;
  final VoidCallback onView;
  final VoidCallback onWhatsApp;
  final VoidCallback onPrint;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final balance = exchange.balanceAmount ?? 0;
    final balanceTone = balance > 0
        ? DsColors.success
        : balance < 0
            ? DsColors.danger
            : DsColors.textPrimary;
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
                  Icons.swap_horiz_rounded,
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
          Container(
            padding: const EdgeInsets.all(DsSpacing.sm + 2),
            decoration: BoxDecoration(
              color: DsColors.surface1,
              borderRadius: DsRadius.smR,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _Money(
                    label: 'Old gold',
                    value: exchange.oldGoldValue ?? 0,
                  ),
                ),
                Expanded(
                  child: _Money(
                    label: 'New item',
                    value: exchange.newItemPrice ?? 0,
                  ),
                ),
                Expanded(
                  child: _Money(
                    label: 'Balance',
                    value: balance,
                    tone: balanceTone,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PermissionGuard(
                module: 'Sales',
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

class _Money extends StatelessWidget {
  const _Money({required this.label, required this.value, this.tone});
  final String label;
  final num value;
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
        Text(
          'Rs ${value.toStringAsFixed(0)}',
          style: DsType.bodyStrong(color: tone),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
