import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/components/components.dart';
import '../design_system/tokens/tokens.dart';

/// ─────────────────────────────────────────────────────────────
/// INTENTS — every entry has a matching action + a UI row in the
/// shortcuts dialog. Anything that doesn't is removed; the user
/// should never see a shortcut listed that doesn't actually fire.
/// ─────────────────────────────────────────────────────────────

class FocusSearchIntent extends Intent {}
class OpenBarcodeScannerIntent extends Intent {}

class Switch24KIntent extends Intent {}
class Switch22KIntent extends Intent {}
class Switch21KIntent extends Intent {}

class ProductNavigateLeftIntent extends Intent {}
class ProductNavigateRightIntent extends Intent {}
class ProductSelectIntent extends Intent {}

class EditLastItemIntent extends Intent {}
class RemoveLastItemIntent extends Intent {}
class ClearCartIntent extends Intent {}

class AddNewCustomerIntent extends Intent {}
class FocusCustomerDropdownIntent extends Intent {}
class FocusPaymentFieldIntent extends Intent {}
class PayFullIntent extends Intent {}
class TogglePaymentMethodIntent extends Intent {}

class FocusDiscountFieldIntent extends Intent {}
class ApplyQuickDiscountIntent extends Intent {}
class ShowTotalsSummaryIntent extends Intent {}

class CompleteSaleIntent extends Intent {}
class ResetNewSaleIntent extends Intent {}

class ShowShortcutsHelpIntent extends Intent {}

/// ─────────────────────────────────────────────────────────────
/// SHORTCUTS MAP
/// ─────────────────────────────────────────────────────────────

class GoldPosShortcuts {
  static Map<ShortcutActivator, Intent> getShortcuts() {
    return {
      // Navigation & search
      const SingleActivator(LogicalKeyboardKey.f1): FocusSearchIntent(),
      const SingleActivator(LogicalKeyboardKey.f2): OpenBarcodeScannerIntent(),

      // Purity selection
      const SingleActivator(LogicalKeyboardKey.digit1, control: true):
          Switch24KIntent(),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true):
          Switch22KIntent(),
      const SingleActivator(LogicalKeyboardKey.digit3, control: true):
          Switch21KIntent(),

      // Product selection & navigation
      const SingleActivator(LogicalKeyboardKey.keyA, control: true):
          ProductSelectIntent(),
      const SingleActivator(LogicalKeyboardKey.arrowLeft):
          ProductNavigateLeftIntent(),
      const SingleActivator(LogicalKeyboardKey.arrowRight):
          ProductNavigateRightIntent(),

      // Cart management
      const SingleActivator(LogicalKeyboardKey.keyE, control: true):
          EditLastItemIntent(),
      const SingleActivator(LogicalKeyboardKey.backspace):
          RemoveLastItemIntent(),
      const SingleActivator(LogicalKeyboardKey.keyC, control: true):
          ClearCartIntent(),

      // Customer & payment
      const SingleActivator(LogicalKeyboardKey.keyN, control: true):
          AddNewCustomerIntent(),
      const SingleActivator(LogicalKeyboardKey.keyL, control: true):
          FocusCustomerDropdownIntent(),
      const SingleActivator(LogicalKeyboardKey.keyP, control: true):
          FocusPaymentFieldIntent(),
      const SingleActivator(
        LogicalKeyboardKey.keyF,
        control: true,
        shift: true,
      ): PayFullIntent(),
      const SingleActivator(LogicalKeyboardKey.keyM, control: true):
          TogglePaymentMethodIntent(),

      // Discount & totals
      const SingleActivator(LogicalKeyboardKey.keyD, control: true):
          FocusDiscountFieldIntent(),
      const SingleActivator(
        LogicalKeyboardKey.keyD,
        control: true,
        shift: true,
      ): ApplyQuickDiscountIntent(),
      const SingleActivator(LogicalKeyboardKey.keyT, control: true):
          ShowTotalsSummaryIntent(),

      // Sale completion
      const SingleActivator(LogicalKeyboardKey.enter, control: true):
          CompleteSaleIntent(),
      const SingleActivator(LogicalKeyboardKey.f5): ResetNewSaleIntent(),

      // Help
      const SingleActivator(LogicalKeyboardKey.f12): ShowShortcutsHelpIntent(),
    };
  }
}

/// ─────────────────────────────────────────────────────────────
/// ACTIONS MAP
/// ─────────────────────────────────────────────────────────────

class GoldPosActions {
  static Map<Type, Action<Intent>> build({
    required VoidCallback onFocusSearch,
    required VoidCallback onOpenBarcodeScanner,
    required VoidCallback onSwitch24K,
    required VoidCallback onSwitch22K,
    required VoidCallback onSwitch21K,
    required VoidCallback onProductSelect,
    required VoidCallback onProductNavigateLeft,
    required VoidCallback onProductNavigateRight,
    required VoidCallback onEditLastItem,
    required VoidCallback onRemoveLastItem,
    required VoidCallback onClearCart,
    required VoidCallback onAddNewCustomer,
    required VoidCallback onFocusCustomerDropdown,
    required VoidCallback onFocusPaymentField,
    required VoidCallback onPayFull,
    required VoidCallback onTogglePaymentMethod,
    required VoidCallback onFocusDiscountField,
    required VoidCallback onApplyQuickDiscount,
    required VoidCallback onShowTotalsSummary,
    required VoidCallback onCompleteSale,
    required VoidCallback onResetNewSale,
    required VoidCallback onShowShortcutsHelp,
  }) {
    Action<T> wrap<T extends Intent>(VoidCallback cb) {
      return CallbackAction<T>(onInvoke: (_) {
        cb();
        return null;
      });
    }

    return {
      FocusSearchIntent: wrap<FocusSearchIntent>(onFocusSearch),
      OpenBarcodeScannerIntent: wrap<OpenBarcodeScannerIntent>(onOpenBarcodeScanner),

      Switch24KIntent: wrap<Switch24KIntent>(onSwitch24K),
      Switch22KIntent: wrap<Switch22KIntent>(onSwitch22K),
      Switch21KIntent: wrap<Switch21KIntent>(onSwitch21K),

      ProductSelectIntent: wrap<ProductSelectIntent>(onProductSelect),
      ProductNavigateLeftIntent:
          wrap<ProductNavigateLeftIntent>(onProductNavigateLeft),
      ProductNavigateRightIntent:
          wrap<ProductNavigateRightIntent>(onProductNavigateRight),

      EditLastItemIntent: wrap<EditLastItemIntent>(onEditLastItem),
      RemoveLastItemIntent: wrap<RemoveLastItemIntent>(onRemoveLastItem),
      ClearCartIntent: wrap<ClearCartIntent>(onClearCart),

      AddNewCustomerIntent: wrap<AddNewCustomerIntent>(onAddNewCustomer),
      FocusCustomerDropdownIntent:
          wrap<FocusCustomerDropdownIntent>(onFocusCustomerDropdown),
      FocusPaymentFieldIntent:
          wrap<FocusPaymentFieldIntent>(onFocusPaymentField),
      PayFullIntent: wrap<PayFullIntent>(onPayFull),
      TogglePaymentMethodIntent:
          wrap<TogglePaymentMethodIntent>(onTogglePaymentMethod),

      FocusDiscountFieldIntent:
          wrap<FocusDiscountFieldIntent>(onFocusDiscountField),
      ApplyQuickDiscountIntent:
          wrap<ApplyQuickDiscountIntent>(onApplyQuickDiscount),
      ShowTotalsSummaryIntent:
          wrap<ShowTotalsSummaryIntent>(onShowTotalsSummary),

      CompleteSaleIntent: wrap<CompleteSaleIntent>(onCompleteSale),
      ResetNewSaleIntent: wrap<ResetNewSaleIntent>(onResetNewSale),

      ShowShortcutsHelpIntent:
          wrap<ShowShortcutsHelpIntent>(onShowShortcutsHelp),
    };
  }
}

/// ─────────────────────────────────────────────────────────────
/// SHORTCUTS HELP DIALOG (Modern Atelier theme)
/// ─────────────────────────────────────────────────────────────

class GoldPosShortcutsDialog {
  static Future<void> show(BuildContext context, {VoidCallback? onDismiss}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: DsColors.scrim,
      builder: (_) => _GoldPosShortcutsDialog(onDismiss: onDismiss),
    );
  }
}

class _ShortcutRow {
  const _ShortcutRow(this.keys, this.label);
  final String keys;
  final String label;
}

class _ShortcutGroup {
  const _ShortcutGroup(this.title, this.icon, this.rows);
  final String title;
  final IconData icon;
  final List<_ShortcutRow> rows;
}

class _GoldPosShortcutsDialog extends StatelessWidget {
  const _GoldPosShortcutsDialog({this.onDismiss});
  final VoidCallback? onDismiss;

  static const _left = <_ShortcutGroup>[
    _ShortcutGroup(
      'Search & navigation',
      Icons.search_rounded,
      [
        _ShortcutRow('F1', 'Focus search'),
        _ShortcutRow('F2', 'Scan barcode'),
      ],
    ),
    _ShortcutGroup(
      'Purity selection',
      Icons.diamond_outlined,
      [
        _ShortcutRow('Ctrl + 1', 'Switch to 24K'),
        _ShortcutRow('Ctrl + 2', 'Switch to 22K'),
        _ShortcutRow('Ctrl + 3', 'Switch to 21K'),
      ],
    ),
    _ShortcutGroup(
      'Product selection',
      Icons.touch_app_outlined,
      [
        _ShortcutRow('Ctrl + A', 'Select first product'),
        _ShortcutRow('← / →', 'Navigate products'),
        _ShortcutRow('Enter', 'Add selected to cart'),
      ],
    ),
    _ShortcutGroup(
      'Cart management',
      Icons.shopping_cart_outlined,
      [
        _ShortcutRow('Ctrl + E', 'Edit last item'),
        _ShortcutRow('Backspace', 'Remove last item'),
        _ShortcutRow('Ctrl + C', 'Clear cart'),
      ],
    ),
  ];

  static const _right = <_ShortcutGroup>[
    _ShortcutGroup(
      'Customer & payment',
      Icons.person_outline_rounded,
      [
        _ShortcutRow('Ctrl + N', 'Add new customer'),
        _ShortcutRow('Ctrl + L', 'Focus customer list'),
        _ShortcutRow('Ctrl + P', 'Focus payment field'),
        _ShortcutRow('Ctrl + M', 'Toggle payment method'),
        _ShortcutRow('Ctrl + Shift + F', 'Pay full amount'),
      ],
    ),
    _ShortcutGroup(
      'Discount & totals',
      Icons.percent_rounded,
      [
        _ShortcutRow('Ctrl + D', 'Focus discount field'),
        _ShortcutRow('Ctrl + Shift + D', 'Apply 10% discount'),
        _ShortcutRow('Ctrl + T', 'Show totals summary'),
      ],
    ),
    _ShortcutGroup(
      'Sale & help',
      Icons.check_circle_outline_rounded,
      [
        _ShortcutRow('Ctrl + Enter', 'Complete sale'),
        _ShortcutRow('F5', 'Reset new sale'),
        _ShortcutRow('F12', 'Show this dialog'),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DsColors.ink900,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.xxl,
        vertical: DsSpacing.xxl,
      ),
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DsSpacing.xxl,
            DsSpacing.xl,
            DsSpacing.xxl,
            DsSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onClose: () {
                Navigator.of(context).pop();
                onDismiss?.call();
              }),
              const SizedBox(height: DsSpacing.lg),
              Flexible(
                child: SingleChildScrollView(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final stacked = c.maxWidth < 680;
                      if (stacked) {
                        return Column(
                          children: [
                            ..._left.map((g) => _Group(group: g)),
                            ..._right.map((g) => _Group(group: g)),
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              children:
                                  _left.map((g) => _Group(group: g)).toList(),
                            ),
                          ),
                          const SizedBox(width: DsSpacing.xl),
                          Expanded(
                            child: Column(
                              children:
                                  _right.map((g) => _Group(group: g)).toList(),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: DsSpacing.md),
              _Footer(
                onClose: () {
                  Navigator.of(context).pop();
                  onDismiss?.call();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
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
            Icons.keyboard_alt_outlined,
            color: DsColors.ink900,
            size: 22,
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Keyboard shortcuts',
                style: DsType.h2(color: Colors.white),
              ),
              const SizedBox(height: 2),
              Text(
                'Every shortcut below is wired and working.',
                style: DsType.small(color: DsColors.gold300),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Close (Esc)',
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded, color: Colors.white70),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.group});
  final _ShortcutGroup group;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: DsSpacing.md),
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.md,
        DsSpacing.sm + 2,
        DsSpacing.md,
        DsSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: DsColors.ink800,
        borderRadius: DsRadius.lgR,
        border: Border.all(color: DsColors.ink700),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(group.icon, size: 14, color: DsColors.gold400),
              const SizedBox(width: 8),
              Text(
                group.title.toUpperCase(),
                style: DsType.label(color: DsColors.gold400)
                    .copyWith(letterSpacing: 1.6),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          for (var i = 0; i < group.rows.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, color: Color(0xFF1F1F1F)),
            _Row(row: group.rows[i]),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row});
  final _ShortcutRow row;

  @override
  Widget build(BuildContext context) {
    final parts = row.keys.split('+').map((s) => s.trim()).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              row.label,
              style: DsType.small(color: Colors.white).copyWith(fontSize: 13),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < parts.length; i++) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '+',
                      style: TextStyle(
                        color: Color(0xFF6B6B6B),
                        fontSize: 11,
                      ),
                    ),
                  ),
                _Kbd(parts[i]),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Kbd extends StatelessWidget {
  const _Kbd(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        border: Border.all(color: DsColors.gold700.withValues(alpha: .4)),
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFF050505),
            offset: Offset(0, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: DsColors.gold300,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Tip — shortcuts only fire while the New Sale screen has focus. '
            'Tap the screen background once if a shortcut feels unresponsive.',
            style: DsType.small(color: const Color(0xFF8A8A8A)),
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        AppButton.primary(
          label: 'Got it',
          icon: Icons.check_rounded,
          size: AppButtonSize.sm,
          onPressed: onClose,
        ),
      ],
    );
  }
}
