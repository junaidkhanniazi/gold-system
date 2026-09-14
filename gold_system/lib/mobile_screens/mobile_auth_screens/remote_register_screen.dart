import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_constants.dart';
import '../../../core/app_icons.dart';
import '../../../core/app_routes.dart';
import '../../../core/form_validators.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../providers/user_provider.dart';

/// Modern Atelier mobile owner registration screen — matches login layout.
class MobileRemoteRegisterScreen extends StatefulWidget {
  const MobileRemoteRegisterScreen({super.key});

  @override
  State<MobileRemoteRegisterScreen> createState() =>
      _MobileRemoteRegisterScreenState();
}

class _MobileRemoteRegisterScreenState
    extends State<MobileRemoteRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _shopNameCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _shopAddressCtrl = TextEditingController();

  bool _agreeTerms = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _usernameCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _shopNameCtrl.dispose();
    _whatsappCtrl.dispose();
    _shopAddressCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_passwordCtrl.text != _confirmPasswordCtrl.text) {
      _showError('Passwords do not match.');
      return;
    }
    if (!_agreeTerms) {
      _showError('Please accept the terms and privacy policy.');
      return;
    }

    final userProvider = context.read<UserProvider>();
    final success = await userProvider.goldShopOwnerRegister(
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      username: _usernameCtrl.text.trim(),
      password: _passwordCtrl.text,
      shopName: _shopNameCtrl.text.trim(),
      whatsapp: _whatsappCtrl.text.trim(),
      shopAddress: _shopAddressCtrl.text.trim(),
    );

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created successfully!'),
          backgroundColor: DsColors.success,
        ),
      );
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.login);
    } else {
      _showError(
        userProvider.errorMessage ?? 'Registration failed. Please try again.',
      );
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: DsColors.danger,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DsColors.surface1,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              _Header(),
              Padding(
                padding: const EdgeInsets.all(DsSpacing.lg),
                child: AppCard(
                  padding: const EdgeInsets.all(DsSpacing.lg),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Set up your account', style: DsType.h2()),
                        const SizedBox(height: 4),
                        Text(
                          'Create your owner account to get started.',
                          style: DsType.small(color: DsColors.textSecondary),
                        ),
                        const SizedBox(height: DsSpacing.lg),
                        AppFormField(
                          label: 'Full name',
                          controller: _nameCtrl,
                          prefixIcon: Icons.person_outline_rounded,
                          required: true,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Name is required'
                              : null,
                        ),
                        const SizedBox(height: DsSpacing.md),
                        AppFormField(
                          label: 'Username',
                          controller: _usernameCtrl,
                          prefixIcon: Icons.verified_user_outlined,
                          required: true,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Username is required'
                              : null,
                        ),
                        const SizedBox(height: DsSpacing.md),
                        AppFormField(
                          label: 'Email',
                          controller: _emailCtrl,
                          prefixIcon: Icons.alternate_email_rounded,
                          keyboardType: TextInputType.emailAddress,
                          required: true,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Email is required'
                              : null,
                        ),
                        const SizedBox(height: DsSpacing.md),
                        AppFormField(
                          label: 'Password',
                          controller: _passwordCtrl,
                          prefixIcon: Icons.lock_outline_rounded,
                          required: true,
                          obscureText: !_showPassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                            onPressed: () => setState(
                              () => _showPassword = !_showPassword,
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Required';
                            if (v.length < 8) {
                              return 'At least 8 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: DsSpacing.md),
                        AppFormField(
                          label: 'Confirm password',
                          controller: _confirmPasswordCtrl,
                          prefixIcon: Icons.lock_outline_rounded,
                          required: true,
                          obscureText: !_showConfirmPassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showConfirmPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                            onPressed: () => setState(
                              () => _showConfirmPassword =
                                  !_showConfirmPassword,
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Required';
                            return null;
                          },
                        ),
                        const SizedBox(height: DsSpacing.xl),
                        Text('Your shop', style: DsType.h3()),
                        const SizedBox(height: 4),
                        Text(
                          'Goes on your receipts — you can change it later in '
                          'Settings.',
                          style: DsType.small(color: DsColors.textSecondary),
                        ),
                        const SizedBox(height: DsSpacing.md),
                        AppFormField(
                          label: 'Shop name',
                          controller: _shopNameCtrl,
                          prefixIcon: Icons.storefront_outlined,
                          required: true,
                          textCapitalization: TextCapitalization.words,
                          hint: 'e.g. Khan Jewellers',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Shop name is required'
                              : null,
                        ),
                        const SizedBox(height: DsSpacing.md),
                        AppFormField(
                          label: 'WhatsApp number',
                          controller: _whatsappCtrl,
                          prefixIcon: AppIcons.whatsapp,
                          required: true,
                          keyboardType: TextInputType.phone,
                          hint: 'e.g. 0300 1234567',
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+\-() ]'),
                            ),
                          ],
                          validator: FormValidators.whatsapp,
                        ),
                        const SizedBox(height: DsSpacing.md),
                        AppFormField(
                          label: 'Shop address',
                          controller: _shopAddressCtrl,
                          prefixIcon: Icons.location_on_outlined,
                          required: true,
                          maxLines: 2,
                          minLines: 2,
                          textCapitalization: TextCapitalization.words,
                          hint: 'Street, area, city',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Shop address is required'
                              : null,
                        ),
                        const SizedBox(height: DsSpacing.md),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 22,
                              height: 22,
                              child: Checkbox(
                                value: _agreeTerms,
                                onChanged: (v) =>
                                    setState(() => _agreeTerms = v ?? false),
                                activeColor: DsColors.gold500,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(width: DsSpacing.sm),
                            Expanded(
                              child: RichText(
                                text: TextSpan(
                                  text: 'I agree to the ',
                                  style: DsType.small(),
                                  children: [
                                    TextSpan(
                                      text: 'Terms of Service',
                                      style: DsType.smallStrong(
                                        color: DsColors.gold700,
                                      ),
                                      recognizer: TapGestureRecognizer()
                                        ..onTap = () {},
                                    ),
                                    const TextSpan(text: ' and '),
                                    TextSpan(
                                      text: 'Privacy Policy',
                                      style: DsType.smallStrong(
                                        color: DsColors.gold700,
                                      ),
                                      recognizer: TapGestureRecognizer()
                                        ..onTap = () {},
                                    ),
                                    const TextSpan(text: '.'),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: DsSpacing.lg),
                        Consumer<UserProvider>(
                          builder: (context, provider, _) {
                            return AppButton.primary(
                              label: 'Create account',
                              icon: Icons.check_rounded,
                              size: AppButtonSize.lg,
                              fullWidth: true,
                              isLoading: provider.isLoading,
                              onPressed:
                                  provider.isLoading ? null : _register,
                            );
                          },
                        ),
                        const SizedBox(height: DsSpacing.lg),
                        Center(
                          child: Text.rich(
                            TextSpan(
                              text: 'Already have an account? ',
                              style: DsType.body(
                                color: DsColors.textSecondary,
                              ),
                              children: [
                                TextSpan(
                                  text: 'Login here',
                                  style: DsType.bodyStrong(
                                    color: DsColors.gold700,
                                  ),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () => Navigator
                                        .pushReplacementNamed(
                                          context,
                                          AppRoutes.login,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: DsSpacing.lg),
                child: Text(
                  '© 2026 ${AppConstants.appName} · all rights reserved',
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.xxl,
        DsSpacing.xxl + 4,
        DsSpacing.xxl,
        DsSpacing.xxl + 8,
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [DsColors.gold300, DsColors.gold700],
              ),
              borderRadius: DsRadius.lgR,
              boxShadow: [
                BoxShadow(
                  color: DsColors.gold500.withValues(alpha: .35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              'A',
              style: DsType.wordmark(size: 36, color: DsColors.ink900),
            ),
          ),
          const SizedBox(height: DsSpacing.lg),
          Text(
            'ASSAN JEWEL',
            style: DsType.h2(color: Colors.white).copyWith(letterSpacing: 2.5),
          ),
          const SizedBox(height: 4),
          Text(
            'Create your shop owner account',
            style: DsType.small(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
