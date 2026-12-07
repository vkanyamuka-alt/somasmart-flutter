import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/bottom_nav_bar.dart';
import '../../../../core/widgets/floating_ask_me_button.dart';
import '../../../subjects/presentation/controllers/subjects_controller.dart';

/// Main App Shell hosting the top bar, persistent 5-tab bottom navigation, and floating "Ask me" button.
///
/// Reloads the subject catalogue when Home opens and when the app comes back
/// to the foreground, so subjects and topics an admin adds, renames or hides
/// reach the student without a restart (as the web app does).
class AppShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({
    super.key,
    required this.navigationShell,
  });

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _homeTab = 0;
  late final AppLifecycleListener _lifecycle;

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  void _reloadSubjects() => ref.invalidate(subjectsListProvider);

  /// After this frame: a provider must not change while the tree builds.
  void _reloadSubjectsSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reloadSubjects();
      });

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _reloadSubjects);
    if (navigationShell.currentIndex == _homeTab) _reloadSubjectsSoon();
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (navigationShell.currentIndex == _homeTab && oldWidget.navigationShell.currentIndex != _homeTab) {
      _reloadSubjectsSoon();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = navigationShell.currentIndex;

    return Scaffold(
      appBar: const AppTopBar(),
      body: Stack(
        children: [
          // Current Tab Viewport
          Positioned.fill(
            child: navigationShell,
          ),

          // Floating "Ask me" Button (sparkles pill) positioned right above bottom nav
          const Positioned(
            right: 16,
            bottom: 14,
            child: FloatingAskMeButton(),
          ),
        ],
      ),
      bottomNavigationBar: SomaSmartBottomNav(
        currentIndex: currentIndex,
        onTap: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == currentIndex,
          );
        },
      ),
    );
  }
}
