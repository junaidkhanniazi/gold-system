import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/app_constants.dart';
import '../../../core/app_routes.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../providers/user_provider.dart';

/// Modern Atelier mobile login. Stacked header with brand mark + tagline
/// on an ink900 surface, then a white card with the form. Matches the
/// dark-frame + gold-accent pattern used across the app.
class MobileLoginScreen extends StatefulWidget {
  const MobileLoginScreen({super.key});

  @override
  State<MobileLoginScreen> createState() => _MobileLoginScreenState();
}

class _MobileLoginScreenState extends State<MobileLoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _rememberMe = false;
  bool _passwordVisible = false;
  bool _ownerExists = true;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
    _checkOwner();
  }

  Future<void> _checkOwner() async {
    final userProvider = context.read<UserProvider>();
    final exists = await userProvider.ownerExists();
    if (mounted) setState(() => _ownerExists = exists);
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString('saved_email');
    final savedPassword = prefs.getString('saved_password');
    if (savedEmail != null && savedPassword != null && mounted) {
      setState(() {
        _emailCtrl.text = savedEmail;
        _passwordCtrl.text = savedPassword;
        _rememberMe = true;
      });
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_emailCtrl.text.isEmpty || _passwordCtrl.text.isEmpty) {
      _showError('Please fill all fields.');
      return;
    }
    final userProvider = context.read<UserProvider>();
    final success = await userProvider.loginUser(
      _emailCtrl.text.trim(),
      _passwordCtrl.text,
      context,
      rememberMe: _rememberMe,
    );

    if (!mounted) return;

    if (success && userProvider.currentUser != null) {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString('saved_email', _emailCtrl.text.trim());
        await prefs.setString('saved_password', _passwordCtrl.text);
      } else {
        await prefs.remove('saved_email');
        await prefs.remove('saved_password');
      }
      if (!mounted) return;
      // Trial lapsed with no plan -> straight to the buy-plans screen.
      Navigator.pushReplacementNamed(
        context,
        userProvider.mustPurchase
            ? AppRoutes.pricingPlansScreen
            : AppRoutes.dashboardScreen,
      );
    } else {
      _showError(
        userProvider.errorMessage ??
            'Login failed. Please check your credentials.',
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Welcome back', style: DsType.h2()),
                      const SizedBox(height: 4),
                      Text(
                        'Sign in to your ${AppConstants.appName} workspace.',
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                      const SizedBox(height: DsSpacing.lg),
                      AppFormField(
                        label: 'Email',
                        controller: _emailCtrl,
                        prefixIcon: Icons.alternate_email_rounded,
                        keyboardType: TextInputType.emailAddress,
                        hint: 'you@example.com',
                        required: true,
                      ),
                      const SizedBox(height: DsSpacing.md),
                      AppFormField(
                        label: 'Password',
                        controller: _passwordCtrl,
                        prefixIcon: Icons.lock_outline_rounded,
                        hint: 'Enter your password',
                        required: true,
                        obscureText: !_passwordVisible,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _passwordVisible
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 18,
                          ),
                          onPressed: () => setState(
                            () => _passwordVisible = !_passwordVisible,
                          ),
                        ),
                      ),
                      const SizedBox(height: DsSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: Checkbox(
                                  value: _rememberMe,
                                  onChanged: (v) =>
                                      setState(() => _rememberMe = v ?? false),
                                  activeColor: DsColors.gold500,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                              const SizedBox(width: DsSpacing.sm),
                              Text(
                                'Remember me',
                                style: DsType.body(),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: DsSpacing.lg),
                      Consumer<UserProvider>(
                        builder: (context, provider, _) {
                          return AppButton.primary(
                            label: 'Sign in',
                            icon: Icons.login_rounded,
                            size: AppButtonSize.lg,
                            fullWidth: true,
                            isLoading: provider.isLoading,
                            onPressed:
                                provider.isLoading ? null : _login,
                          );
                        },
                      ),
                      if (!_ownerExists) ...[
                        const SizedBox(height: DsSpacing.lg),
                        Center(
                          child: Text.rich(
                            TextSpan(
                              text: "Don't have an account? ",
                              style: DsType.body(
                                color: DsColors.textSecondary,
                              ),
                              children: [
                                TextSpan(
                                  text: 'Register',
                                  style: DsType.bodyStrong(
                                    color: DsColors.gold700,
                                  ),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () => Navigator.pushNamed(
                                          context,
                                          AppRoutes.remoteRegister,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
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
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(24),
        ),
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
            'Jewellery point of sale',
            style: DsType.small(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
