import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_constants.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../services/app_update_service.dart';

/// Modal shown when [AppUpdateService.check] finds a newer build than
/// the one running. Mandatory updates can only be dismissed by quitting
/// the app; optional updates have a "Later" button.
class AppUpdateDialog extends StatelessWidget {
  const AppUpdateDialog({super.key, required this.info});
  final AppUpdateInfo info;

  /// Convenience entry point. Pass the result of `AppUpdateService.check()`.
  static Future<void> show(BuildContext context, AppUpdateInfo info) {
    if (!info.available) return Future.value();
    return showDialog<void>(
      context: context,
      barrierDismissible: !info.isMandatory,
      barrierColor: DsColors.scrim,
      builder: (_) => AppUpdateDialog(info: info),
    );
  }

  String _fmtSize(int? n) {
    if (n == null || n <= 0) return '';
    if (n < 1024) return '$n B';
    if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
    if (n < 1024 * 1024 * 1024) {
      return '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(n / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _openDownload() async {
    final url = info.downloadUrl;
    if (url == null || url.isEmpty) return;
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !info.isMandatory,
      child: Dialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(DsSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [DsColors.gold300, DsColors.gold700],
                        ),
                        borderRadius: DsRadius.mdR,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.system_update_alt_rounded,
                        color: DsColors.ink900,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: DsSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info.isMandatory
                                ? 'Required update'
                                : 'Update available',
                            style: DsType.h2(),
                          ),
                          Text(
                            '${AppConstants.appName} '
                            '${info.latestVersion ?? ""}',
                            style: DsType.small(
                              color: DsColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.lg),
                Container(
                  padding: const EdgeInsets.all(DsSpacing.md),
                  decoration: BoxDecoration(
                    color: DsColors.surface1,
                    borderRadius: DsRadius.mdR,
                    border: Border.all(color: DsColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _miniLabel('Installed'),
                          const SizedBox(width: 6),
                          Text(
                            AppConstants.appVersion,
                            style: DsType.bodyStrong(),
                          ),
                          const SizedBox(width: DsSpacing.md),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: DsColors.textSecondary,
                          ),
                          const SizedBox(width: DsSpacing.md),
                          _miniLabel('New'),
                          const SizedBox(width: 6),
                          Text(
                            info.latestVersion ?? '—',
                            style: DsType.bodyStrong(color: DsColors.gold700),
                          ),
                          if ((info.fileSize ?? 0) > 0) ...[
                            const Spacer(),
                            Text(
                              _fmtSize(info.fileSize),
                              style: DsType.small(
                                color: DsColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if ((info.notes ?? '').isNotEmpty) ...[
                        const SizedBox(height: DsSpacing.sm),
                        const Divider(height: 1, color: DsColors.divider),
                        const SizedBox(height: DsSpacing.sm),
                        Text(
                          'What\'s new',
                          style: DsType.label(
                            color: DsColors.textSecondary,
                          ).copyWith(letterSpacing: 1.4),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          info.notes!,
                          style: DsType.small(),
                        ),
                      ],
                    ],
                  ),
                ),
                if (info.isMandatory) ...[
                  const SizedBox(height: DsSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DsSpacing.md,
                      vertical: DsSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: DsColors.dangerSoft,
                      borderRadius: DsRadius.smR,
                      border: Border.all(
                        color: DsColors.danger.withValues(alpha: .35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: DsColors.danger,
                        ),
                        const SizedBox(width: DsSpacing.sm),
                        Expanded(
                          child: Text(
                            'This update is required to continue using the app.',
                            style: DsType.small(color: DsColors.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: DsSpacing.xxl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!info.isMandatory)
                      AppButton.ghost(
                        label: 'Later',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    const SizedBox(width: DsSpacing.sm),
                    AppButton.primary(
                      label: 'Download update',
                      icon: Icons.download_rounded,
                      onPressed: () async {
                        await _openDownload();
                        if (!info.isMandatory && context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniLabel(String s) => Text(
        s.toUpperCase(),
        style: DsType.label(color: DsColors.textSecondary)
            .copyWith(letterSpacing: 1.4),
      );
}
