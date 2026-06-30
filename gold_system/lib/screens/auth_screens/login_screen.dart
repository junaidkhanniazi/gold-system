import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_routes.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/user_provider.dart';
import 'brand_hero_panel.dart';
import 'remote_register_screen.dart';

/// Modern Atelier sign-in. Two-column layout: form on the left, brand
/// hero on the right. "Forgot password" is intentionally removed —
/// password resets go through the desktop Account tab.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _rememberMe = false;
  bool _showPassword = false;
  bool _ownerExists = true;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
    _checkOwner();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _togglePasswordVisibility() {
    setState(() => _showPassword = !_showPassword);
  }

  void _setRememberMe(bool value) {
    setState(() => _rememberMe = value);
  }

  Future<void> _checkOwner() async {
    final provider = context.read<UserProvider>();
    final exists = await provider.ownerExists();
    if (!mounted) return;
    setState(() => _ownerExists = exists);
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString('saved_email');
    final password = prefs.getString('saved_password');
    if (!mounted) return;
    if (email != null && password != null) {
      _emailController.text = email;
      _passwordController.text = password;
      setState(() => _rememberMe = true);
    }
  }

  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final provider = context.read<UserProvider>();

    final success = await provider.loginUser(
      email,
      password,
      rememberMe: _rememberMe,
      context,
    );

    if (!mounted) return;

    if (success && provider.currentUser != null) {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString('saved_email', email);
        await prefs.setString('saved_password', password);
      } else {
        await prefs.remove('saved_email');
        await prefs.remove('saved_password');
      }
      if (!mounted) return;
      // Trial lapsed with no plan -> straight to the buy-plans screen.
      Navigator.pushReplacementNamed(
        context,
        provider.mustPurchase
            ? AppRoutes.pricingPlansScreen
            : AppRoutes.dashboardScreen,
      );
    } else {
      _showError(provider.errorMessage ?? 'Sign-in failed.');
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
    return Scaffold(
      backgroundColor: DsColors.surface1,
      body: Row(
        children: [
          Expanded(child: _LoginForm(state: this)),
          // Hide the brand panel on narrow windows — form-first is friendlier.
          if (MediaQuery.of(context).size.width >= 880)
            const Expanded(child: BrandHeroPanel()),
        ],
      ),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({required this.state});
  final _LoginScreenState state;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.x5l,
          vertical: DsSpacing.x4l,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: state._formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Compact brand mark — visible even when the hero panel is
                // hidden on small windows.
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
                  'Welcome back',
                  style: DsType.display().copyWith(fontSize: 32),
                ),
                const SizedBox(height: DsSpacing.xs),
                Text(
                  'Sign in to your workspace to continue.',
                  style: DsType.body(color: DsColors.textSecondary),
                ),
                const SizedBox(height: DsSpacing.x3l),
                _Label('Email'),
                TextFormField(
                  controller: state._emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofocus: true,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ],
                  style: DsType.body(),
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
                  onFieldSubmitted: (_) => state._login(),
                  decoration: InputDecoration(
                    hintText: 'Your password',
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
                      onPressed: state._togglePasswordVisibility,
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password is required';
                    return null;
                  },
                ),
                const SizedBox(height: DsSpacing.md),
                Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: state._rememberMe,
                        onChanged: (v) => state._setRememberMe(v ?? false),
                      ),
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Text(
                      'Remember me on this device',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.xxl),
                Consumer<UserProvider>(
                  builder: (context, provider, _) {
                    return AppButton.primary(
                      label: 'Sign in',
                      icon: Icons.arrow_forward_rounded,
                      size: AppButtonSize.lg,
                      isLoading: provider.isLoading,
                      fullWidth: true,
                      onPressed: provider.isLoading ? null : state._login,
                    );
                  },
                ),
                const SizedBox(height: DsSpacing.lg),
                if (!state._ownerExists)
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RemoteRegisterScreen(),
                        ),
                      ),
                      child: Text.rich(
                        TextSpan(
                          text: 'New to Assan Jewel? ',
                          style: DsType.small(color: DsColors.textSecondary),
                          children: [
                            TextSpan(
                              text: 'Create the owner account',
                              style: DsType.smallStrong(
                                color: DsColors.gold700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: DsSpacing.xxl),
                Center(
                  child: Text(
                    'Need help? Contact your shop owner or GOFTECH support.',
                    style: DsType.small(color: DsColors.textDisabled)
                        .copyWith(fontSize: 11),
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
