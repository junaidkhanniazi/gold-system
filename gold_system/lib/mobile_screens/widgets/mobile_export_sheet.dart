import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import 'mobile_kit.dart';

/// Single entry-point for CSV / PDF export from any mobile list screen.
/// Wraps desktop's `ReportExportService` and follows up with the native
/// share sheet so the user can hand the file off via email / WhatsApp /
/// Files / Drive.
class MobileExportSheet extends StatefulWidget {
  const MobileExportSheet({
    super.key,
    required this.title,
    required this.fileName,
    required this.headers,
    required this.rowsBuilder,
  });

  final String title;
  final String fileName;
  final List<String> headers;
  final List<List<dynamic>> Function() rowsBuilder;

  static Future<void> show({
    required BuildContext context,
    required String title,
    required String fileName,
    required List<String> headers,
    required List<List<dynamic>> Function() rowsBuilder,
  }) {
    return MobileSheetShell.show<void>(
      context,
      builder: (_) => MobileExportSheet(
        title: title,
        fileName: fileName,
        headers: headers,
        rowsBuilder: rowsBuilder,
      ),
    );
  }

  @override
  State<MobileExportSheet> createState() => _MobileExportSheetState();
}

class _MobileExportSheetState extends State<MobileExportSheet> {
  bool _busy = false;

  Future<void> _exportCsv() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final rows = [widget.headers, ...widget.rowsBuilder()];
      final file = await ReportExportService().exportCSV(widget.fileName, rows);
      if (!mounted) return;
      Navigator.pop(context);
      await Share.shareXFiles([XFile(file.path)], text: '${widget.title} (CSV)');
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('CSV export failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final rows = [widget.headers, ...widget.rowsBuilder()];
      final file = await ReportExportService().exportPDF(widget.fileName, rows);
      if (!mounted) return;
      Navigator.pop(context);
      await Share.shareXFiles([XFile(file.path)], text: '${widget.title} (PDF)');
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('PDF export failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      icon: Icons.ios_share_rounded,
      title: 'Export ${widget.title}',
      subtitle: 'Save and share as CSV or PDF.',
      onSecondary: _busy ? null : () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _OptionTile(
            icon: Icons.grid_on_outlined,
            title: 'CSV (spreadsheet)',
            subtitle: 'Open in Sheets / Excel / Numbers',
            tone: DsColors.success,
            disabled: _busy,
            onTap: _exportCsv,
          ),
          const SizedBox(height: DsSpacing.sm),
          _OptionTile(
            icon: Icons.picture_as_pdf_outlined,
            title: 'PDF document',
            subtitle: 'Print-friendly tabular layout',
            tone: DsColors.danger,
            disabled: _busy,
            onTap: _exportPdf,
          ),
          if (_busy) ...[
            const SizedBox(height: DsSpacing.md),
            const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: DsColors.gold500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.disabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color tone;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: DsRadius.lgR,
        onTap: disabled ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(DsSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: .12),
                  borderRadius: DsRadius.smR,
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: tone, size: 20),
              ),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: DsType.bodyStrong()),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: DsColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
