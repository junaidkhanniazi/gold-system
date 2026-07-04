import 'package:assan_jewel/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:assan_jewel/core/app_colors.dart';
import 'package:assan_jewel/core/app_routes.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/providers/user_provider.dart';
import 'package:assan_jewel/sync/sync_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// =====================================================
// SplashScreen — Offline-First Flow
//
// Login       → API fetch → SQLite save
// Online open → SQLite load → Background API refresh
// Offline     → SQLite load → Expiry check → Kaam karo
// =====================================================

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  String _statusText = "Starting...";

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
      // ── STEP 1: Sync ──
      _setStatus("Syncing data...");
      try {
        // Rebuilt offline sync engine: orchestrated push-then-pull, idempotent,
        // tombstone-aware, FK-remapped (see lib/sync/*). Gated on backup plan.
        await SyncService.syncAll();
      } catch (e) {
        debugPrint("⚠️ Sync skipped on splash: $e");
      }

      // ✅ STEP 2: LOAD SETTINGS (AFTER SYNC)
      _setStatus("Loading settings...");
      try {
        final settingsProvider = context.read<SettingsProvider>();
        await settingsProvider.init();
        await settingsProvider.loadSettings();
      } catch (e) {
        debugPrint("⚠️ Settings load failed: $e");
      }

      // ── STEP 3: Subscription ──
      _setStatus("Checking subscription...");
      try {
        await context.read<SubscriptionProvider>().bootstrap();
      } catch (e) {
        debugPrint("⚠️ Subscription bootstrap failed: $e");
      }

      if (!mounted) return;

      // ── STEP 4: Navigate ──
      final subProvider = context.read<SubscriptionProvider>();

      // A valid token means a live session — never bounce back to login (that
      // read as an "auto logout"). Expired/pending desktops stay in the app in
      // read-only mode (offline-first), handled by the SubscriptionGuard.
      if (subProvider.mustPurchase && subProvider.bootstrapReachedServer) {
        // Trial lapsed with no plan -> buy-plans screen.
        Navigator.pushReplacementNamed(context, AppRoutes.pricingPlansScreen);
      } else {
        // Active subscription, live trial, or read-only (expired/pending):
        // keep the session; the guard renders the right state.
        Navigator.pushReplacementNamed(context, AppRoutes.dashboardScreen);
      }
    } else {
      // NO LOGIN
      _setStatus("Checking setup...");
      try {
        final userProvider = context.read<UserProvider>();
        await userProvider.init();
        final hasOwner = await userProvider.ownerExists();

        if (!mounted) return;

        if (hasOwner) {
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        } else {
          Navigator.pushReplacementNamed(context, AppRoutes.remoteRegister);
        }
      } catch (e) {
        debugPrint("⚠️ Owner check failed: $e");
        Navigator.pushReplacementNamed(context, AppRoutes.login);
      }
    }
  }

  void _setStatus(String text) {
    if (mounted) {
      setState(() => _statusText = text);
    }
  }

  void _setupAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      body: SafeArea(
        child: Column(
          children: [
            /// ===== CENTER CONTENT =====
            Expanded(
              child: Center(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        /// ===== LOGO =====
                        Container(
                          padding: EdgeInsets.all(30.r),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.scaffold,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withOpacity(0.25),
                                blurRadius: 30.r,
                                spreadRadius: 5.r,
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/logo_d.png',
                            width: 170.w,
                            height: 170.w,
                            fit: BoxFit.contain,
                          ),
                        ),

                        SizedBox(height: 35.h),

                        /// ===== TITLE =====
                        Text(
                          "Assan Jewel",
                          style: TextStyle(
                            fontSize: 30.sp,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                            letterSpacing: 1.2,
                          ),
                        ),

                        SizedBox(height: 6.h),

                        Text(
                          "Jewellery Management System",
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: AppColors.textSecondary,
                          ),
                        ),

                        SizedBox(height: 50.h),

                        /// ===== LOADING INDICATOR =====
                        SizedBox(
                          width: 45.w,
                          height: 45.w,
                          child: CircularProgressIndicator(
                            strokeWidth: 3.w,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),

                        SizedBox(height: 15.h),

                        /// ===== DYNAMIC STATUS TEXT =====
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Text(
                            _statusText,
                            key: ValueKey(_statusText),
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            /// ===== FOOTER =====
            Padding(
              padding: EdgeInsets.only(bottom: 25.h),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  children: [
                    Text(
                      "Powered by GOFTECH",
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      "© 2026 - All Rights Reserved",
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: AppColors.border,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
