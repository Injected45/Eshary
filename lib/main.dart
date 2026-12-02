import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/env.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'features/app_update/presentation/update_gate.dart';
import 'features/trial/presentation/subscription_banner.dart';
import 'features/license/presentation/license_provider.dart';
import 'shared/app_lock.dart';
import 'shared/background_alerts.dart';
import 'shared/cache.dart';
import 'shared/liquid_background.dart';
import 'shared/screen_security.dart';
import 'shared/logger.dart';
import 'shared/visual_mode.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(systemBarsStyle());

  if (!Env.isConfigured) {
    runApp(const _MissingConfigApp());
    return;
  }

  await Supabase.initialize(
    url: Env.supabaseUrl,
    anonKey: Env.supabaseAnonKey,
  );
  final prefs = await SharedPreferences.getInstance();
  // the saved light / dark mode BEFORE the first frame (it would flash)
  applySavedVisualMode(prefs);
  SystemChrome.setSystemUIOverlayStyle(systemBarsStyle());
  AppLogger.init(prefs);
  // Whenever a session ends (sign-out, a deleted or blocked account, an expired
  // refresh), what the phone remembered about that person goes with it.
  Supabase.instance.client.auth.onAuthStateChange.listen((state) {
    if (state.event == AuthChangeEvent.signedOut) {
      unawaited(clearPrivateData(prefs));
    }
  });
  await BackgroundAlerts.instance.init();

  FlutterError.onError = (details) {
    AppLogger.error(
      'FlutterError',
      details.exceptionAsString(),
      details.stack,
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error('PlatformDispatcher', error, stack);
    return true;
  };

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const EsharyApp(),
    ),
  );
}

class EsharyApp extends ConsumerStatefulWidget {
  const EsharyApp({super.key});

  @override
  ConsumerState<EsharyApp> createState() => _EsharyAppState();
}

class _EsharyAppState extends ConsumerState<EsharyApp> {
  // Re-entrancy guard so a single 'blocked' transition does not call
  // signOut twice if the provider re-emits while the call is in flight.
  bool _signingOut = false;

  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    // the palette also follows the screen shown (the sign-in screens stay
    // dark): every navigation is checked
    _router = ref.read(routerProvider);
    _router.routerDelegate.addListener(_followPalette);
    // the saved "no screenshots" choice is applied as soon as the window exists
    WidgetsBinding.instance.addPostFrameCallback((_) {
      applySecureScreen(ref.read(secureScreenProvider));
    });
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_followPalette);
    super.dispose();
  }

  /// Puts the palette of the chosen mode and of the screen shown in place
  /// (see lightPaletteFor), then repaints every screen. Never inside a build:
  /// a change noticed during one waits for the end of that frame.
  void _followPalette() {
    void apply() {
      if (!mounted) return;
      final light = lightPaletteFor(
        ref.read(visualModeProvider),
        route: _router.routerDelegate.currentConfiguration.uri.path,
      );
      if (light == AppColors.isLight) return;
      applyAppPalette(light: light);
      SystemChrome.setSystemUIOverlayStyle(systemBarsStyle());
      setState(() {}); // the theme
      repaintAllElements(context as Element); // every screen
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    ref.listen(visualModeProvider, (_, __) => _followPalette());

    // Force-logout when an admin blocks this user. Acts only when:
    //  - there is a current session (otherwise nothing to sign out),
    //  - the new value is fresh data (not loading / error),
    //  - the server explicitly reports status='blocked' (no cache fallback —
    //    LicenseRepository refuses to cache negative states).
    ref.listen(licenseStatusProvider, (_, next) {
      next.whenData((s) async {
        if (s.status != 'blocked') return;
        if (_signingOut) return;
        if (Supabase.instance.client.auth.currentSession == null) return;
        _signingOut = true;
        try {
          await Supabase.instance.client.auth.signOut();
        } catch (e, st) {
          AppLogger.error('license.forceSignOut', e, st);
        } finally {
          _signingOut = false;
        }
      });
    });

    return MaterialApp.router(
      title: 'شركة الرحالة',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: router,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        // a newer published build covers the whole app with the update screen
        // (a mandatory one cannot be dismissed): features/app_update
        child: UpdateGate(
          child: LiquidBackground(
            child: AppLockGate(
              child: SubscriptionBanner(
                onOpen: () => router.push('/subscription'),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: buildAppTheme(),
      themeMode: ThemeMode.dark,
      home: LiquidBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'SUPABASE_URL / SUPABASE_ANON_KEY missing.\n\n'
                'Run with:\n'
                '  flutter run --dart-define=SUPABASE_URL=...'
                ' --dart-define=SUPABASE_ANON_KEY=...',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
