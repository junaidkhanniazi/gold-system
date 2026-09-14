import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/app_routes.dart';
import '../../core/form_validators.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/user_provider.dart';
import 'brand_hero_panel.dart';

/// Modern Atelier owner-account setup. Mirrors [LoginScreen]'s split layout
/// — form on the left, brand hero on the right.
class RemoteRegisterScreen extends StatefulWidget {
  const RemoteRegisterScreen({super.key});

  @override
  State<RemoteRegisterScreen> createState() => _RemoteRegisterScreenState();
}

class _RemoteRegisterScreenState extends State<RemoteRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _shopNameController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _shopAddressController = TextEditingController();

  bool _agreeTerms = false;
  bool _showPassword = false;
  bool _showConfirm = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _shopNameController.dispose();
    _whatsappController.dispose();
    _shopAddressController.dispose();
    super.dispose();
  }

  void _togglePassword() => setState(() => _showPassword = !_showPassword);
  void _toggleConfirm() => setState(() => _showConfirm = !_showConfirm);
  void _setAgreeTerms(bool v) => setState(() => _agreeTerms = v);

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_agreeTerms) {
      _showError('Please accept the terms and privacy.');
      return;
    }
    final provider = context.read<UserProvider>();
    final success = await provider.goldShopOwnerRegister(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
      username: _usernameController.text.trim(),
      password: _passwordController.text,
      shopName: _shopNameController.text.trim(),
      whatsapp: _whatsappController.text.trim(),
      shopAddress: _shopAddressController.text.trim(),
    );
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created · welcome to Assan Jewel'),
          backgroundColor: DsColors.ink800,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) {
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        }
      });
    } else {
      _showError(provider.errorMessage ?? 'Registration failed.');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: DsColors.dangerSoft,
              size: 18,
            ),
            const SizedBox(width: DsSpacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: DsColors.ink800,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 880;
    return Scaffold(
      backgroundColor: DsColors.surface1,
      body: Row(
        children: [
          Expanded(child: _RegisterForm(state: this)),
          if (isWide)
            const Expanded(
              child: BrandHeroPanel(
                tagline: 'Set up your shop\nin minutes.',
                tagDetails: [
                  'Your data lives on your device — sync when you want',
                  'Add staff later with fine-grained permissions',
                  'Cancel any time, your records stay yours',
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RegisterForm extends StatelessWidget {
  const _RegisterForm({required this.state});
  final _RemoteRegisterScreenState state;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.x5l,
          vertical: DsSpacing.x4l,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Form(
            key: state._formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [DsColors.gold300, DsColors.gold700],
                        ),
                        borderRadius: DsRadius.smR,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'A',
                        style: DsType.wordmark(
                          size: 22,
                          color: DsColors.ink900,
                        ),
                      ),
                    ),
                    const SizedBox(width: DsSpacing.md),
                    Text(
                      'Assan Jewel',
                      style: DsType.wordmark(
                        size: 20,
                        color: DsColors.ink900,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.x4l),
                Text(
                  'Create your account',
                  style: DsType.display().copyWith(fontSize: 32),
                ),
                const SizedBox(height: DsSpacing.xs),
                Text(
                  "You'll be the shop owner — invite your team after sign-up.",
                  style: DsType.body(color: DsColors.textSecondary),
                ),
                const SizedBox(height: DsSpacing.x3l),
                _Label('Full name'),
                TextFormField(
                  controller: state._nameController,
                  style: DsType.body(),
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Ahmed Khan',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                ),
                const SizedBox(height: DsSpacing.md),
                _Label('Username'),
                TextFormField(
                  controller: state._usernameController,
                  style: DsType.body(),
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'lowercase letters, numbers, underscores',
                    prefixIcon: Icon(Icons.tag_rounded, size: 18),
                  ),
                  validator: (v) {
                    final value = (v ?? '').trim();
                    if (value.isEmpty) return 'Username is required';
                    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
                      return 'Only letters, numbers and underscores';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: DsSpacing.md),
                _Label('Email'),
                TextFormField(
                  controller: state._emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: DsType.body(),
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'you@shop.com',
                    prefixIcon:
                        Icon(Icons.alternate_email_rounded, size: 18),
                  ),
                  validator: (v) {
                    final value = (v ?? '').trim();
                    if (value.isEmpty) return 'Email is required';
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                        .hasMatch(value)) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: DsSpacing.md),
                _Label('Password'),
                TextFormField(
                  controller: state._passwordController,
                  obscureText: !state._showPassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: DsType.body(),
                  decoration: InputDecoration(
                    hintText: 'At least 8 characters',
                    prefixIcon:
                        const Icon(Icons.lock_outline_rounded, size: 18),
                    suffixIcon: IconButton(
                      tooltip: state._showPassword ? 'Hide' : 'Show',
                      icon: Icon(
                        state._showPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 18,
                      ),
                      onPressed: state._togglePassword,
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password is required';
                    if (v.length < 8) return 'At least 8 characters';
                    return null;
                  },
                ),
                const SizedBox(height: DsSpacing.md),
                _Label('Confirm password'),
                TextFormField(
                  controller: state._confirmController,
                  obscureText: !state._showConfirm,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: DsType.body(),
                  onFieldSubmitted: (_) => state._register(),
                  decoration: InputDecoration(
                    hintText: 'Re-enter your password',
                    prefixIcon:
                        const Icon(Icons.lock_outline_rounded, size: 18),
                    suffixIcon: IconButton(
                      tooltip: state._showConfirm ? 'Hide' : 'Show',
                      icon: Icon(
                        state._showConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 18,
                      ),
                      onPressed: state._toggleConfirm,
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v != state._passwordController.text) {
                      return "Doesn't match the password above";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: DsSpacing.xxl),
                Text('Your shop', style: DsType.h3()),
                const SizedBox(height: DsSpacing.xs),
                Text(
                  'Goes on your receipts — you can change it later in Settings.',
                  style: DsType.small(color: DsColors.textSecondary),
                ),
                const SizedBox(height: DsSpacing.lg),
                _Label('Shop name'),
                TextFormField(
                  controller: state._shopNameController,
                  style: DsType.body(),
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Khan Jewellers',
                    prefixIcon: Icon(Icons.storefront_outlined, size: 18),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Shop name is required'
                      : null,
                ),
                const SizedBox(height: DsSpacing.md),
                _Label('WhatsApp number'),
                TextFormField(
                  controller: state._whatsappController,
                  keyboardType: TextInputType.phone,
                  style: DsType.body(),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-() ]')),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'e.g. 0300 1234567',
                    prefixIcon: Icon(AppIcons.whatsapp, size: 18),
                  ),
                  validator: FormValidators.whatsapp,
                ),
                const SizedBox(height: DsSpacing.md),
                _Label('Shop address'),
                TextFormField(
                  controller: state._shopAddressController,
                  style: DsType.body(),
                  textCapitalization: TextCapitalization.words,
                  maxLines: 2,
                  minLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Street, area, city',
                    prefixIcon: Icon(Icons.location_on_outlined, size: 18),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Shop address is required'
                      : null,
                ),
                const SizedBox(height: DsSpacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: state._agreeTerms,
                        onChanged: (v) => state._setAgreeTerms(v ?? false),
                      ),
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Expanded(
                      child: Text(
                        'I agree to the Terms of Service and Privacy Policy.',
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.xxl),
                Consumer<UserProvider>(
                  builder: (context, provider, _) {
                    return AppButton.primary(
                      label: 'Create account',
                      icon: Icons.arrow_forward_rounded,
                      size: AppButtonSize.lg,
                      isLoading: provider.isLoading,
                      fullWidth: true,
                      onPressed: provider.isLoading ? null : state._register,
                    );
                  },
                ),
                const SizedBox(height: DsSpacing.lg),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pushReplacementNamed(
                      context,
                      AppRoutes.login,
                    ),
                    child: Text.rich(
                      TextSpan(
                        text: 'Already have an account? ',
                        style: DsType.small(color: DsColors.textSecondary),
                        children: [
                          TextSpan(
                            text: 'Sign in',
                            style: DsType.smallStrong(color: DsColors.gold700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
      child: Text(
        text.toUpperCase(),
        style: DsType.label(color: DsColors.textSecondary),
      ),
    );
  }
}
