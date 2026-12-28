import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/camera/lone_camera_screen.dart';
import '../features/gallery/gallery_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/lone_shell.dart';
import '../features/subscription/subscription_screen.dart';

// 路由路径常量
abstract class AppRoutes {
  static const camera = '/';
  static const cameraLaunch = '/camera';
  static const gallery = '/gallery';
  static const profile = '/profile';
  static const settings = '/settings';
  static const subscription = '/subscription';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.camera,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return LoneShell(navigationShell: navigationShell);
        },
        branches: [
          // Tab 1: 相机（1:1 极简 lone 主界面）
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.camera,
                builder: (context, state) => LoneCameraScreen(
                  initialCameraId: state.uri.queryParameters['cameraId'],
                ),
              ),
            ],
          ),
          // Tab 2: 作品（暗房相册）
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.gallery,
                builder: (context, state) => const GalleryScreen(),
              ),
            ],
          ),
          // Tab 3: 我的
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.cameraLaunch,
        builder: (context, state) => LoneCameraScreen(
          initialCameraId: state.uri.queryParameters['cameraId'],
        ),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.subscription,
        builder: (context, state) => const SubscriptionScreen(),
      ),
    ],
  );
});
