import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/lone_config.dart';
import 'core/theme.dart';
import 'router/app_router.dart';

// NOTE: languageProvider is intentionally NOT watched here.
// Watching it at the MaterialApp level would rebuild the entire router/widget
// tree on every language switch, invalidating all BuildContexts in the stack
// and breaking showModalBottomSheet / Navigator calls in child pages.
// Each page watches languageProvider locally so only that page rebuilds.
class RetroCamApp extends ConsumerWidget {
  const RetroCamApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: LoneConfig.appName,
      theme: AppTheme.darkTheme,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
