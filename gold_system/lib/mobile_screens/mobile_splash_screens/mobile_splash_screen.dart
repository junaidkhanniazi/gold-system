import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/app_routes.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../providers/subscription_provider.dart';
import '../../../providers/user_provider.dart';

/// Modern Atelier mobile splash. Dark ink900 backdrop, gold logo tile,
/// fading wordmark + status line. Owner check / subscription bootstrap
/// flow is unchanged.
class MobileSplashScreen extends StatefulWidget {
  const MobileSplashScreen({super.key});

  @override
  State<MobileSplashScreen> createState() => _MobileSplashScreenState();
}

class _MobileSplashScreenState extends State<MobileSplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  String _statusText = 'Starting…';

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _checkLoginState();
  }

  Future<void> _checkLoginState() async {
    await Future.delayed(const Duration(seconds: 2));
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      // Rehydrate the session (currentUser + permissions) BEFORE routing so the
      // owner bypass / permission gates work after a relaunch. Mobile keeps no
      // local user table, so skipping this is what made users look logged out.
      _setStatus('Restoring session…');
      try {
        await context.read<UserProvider>().loadCurrentUser();
      } catch (e) {
        debugPrint('⚠️ Session restore failed: $e');
      }

      _setStatus('Checking subscription…');
      try {
        await context.read<SubscriptionProvider>().bootstrap();
      } catch (e) {
        debugPrint('⚠️ Subscription bootstrap failed: $e');
      }
      if (!mounted) return;
      final subProvider = context.read<SubscriptionProvider>();

      // A valid token means a live session — NEVER drop the user back on the
      // login screen (that read as "auto logout"). Only two destinations:
      //   • pricing  → genuinely no plan + no trial (and the server confirmed it)
      //   • dashboard → everything else; the in-app guard renders read-only /
      //     pending / "mobile app not in plan" states without losing the session.
      if (subProvider.mustPurchase && subProvider.bootstrapReachedServer) {
        Navigator.pushReplacementNamed(context, AppRoutes.pricingPlansScreen);
      } else {
        Navigator.pushReplacementNamed(context, AppRoutes.dashboardScreen);
      }
    } else {
      _setStatus('Checking setup…');
      try {
        final userProvider = context.read<UserProvider>();
        final hasOwner = await userProvider.ownerExists();
        if (!mounted) return;
        if (hasOwner) {
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        } else {
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.remoteRegister,
          );
        }
      } catch (e) {
        debugPrint('⚠️ Owner check failed: $e');
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, AppRoutes.login);
      }
    }
  }

  void _setStatus(String text) {
    if (mounted) setState(() => _statusText = text);
  }

  void _setupAnimations() {
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _fade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.16),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DsColors.ink900,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DsSpacing.xxl),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: FadeTransition(
                    opacity: _fade,
                    child: SlideTransition(
                      position: _slide,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [DsColors.gold300, DsColors.gold700],
                              ),
                              borderRadius: DsRadius.lgR,
                              boxShadow: [
                                BoxShadow(
                                  color: DsColors.gold500
                                      .withValues(alpha: .35),
                                  blurRadius: 28,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'A',
                              style: DsType.wordmark(
                                size: 54,
                                color: DsColors.ink900,
                              ),
                            ),
                          ),
                          const SizedBox(height: DsSpacing.xl),
                          Text(
                            'ASSAN JEWEL',
                            style: DsType.h1(color: Colors.white).copyWith(
                              letterSpacing: 3,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: DsSpacing.xs),
                          Text(
                            'Jewellery management, in your pocket.',
                            style: DsType.body(color: Colors.white70),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: DsSpacing.xxl + 8),
                          const SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                DsColors.gold400,
                              ),
                            ),
                          ),
                          const SizedBox(height: DsSpacing.md),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 280),
                            child: Text(
                              _statusText,
                              key: ValueKey(_statusText),
                              style: DsType.small(
                                color: Colors.white70,
                              ).copyWith(letterSpacing: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: DsSpacing.lg),
                child: FadeTransition(
                  opacity: _fade,
                  child: Column(
                    children: [
                      Text(
                        'POWERED BY GOFTECH',
                        style: DsType.label(color: Colors.white60)
                            .copyWith(letterSpacing: 1.8),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '© 2026 · all rights reserved',
                        style: DsType.small(color: Colors.white38),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
