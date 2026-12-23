import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/screens/home/explore_page.dart';
import 'package:buddy/screens/home/flatmates_page.dart';
import 'package:buddy/screens/home/home_nav.dart';
import 'package:buddy/screens/home/home_page.dart';
import 'package:buddy/screens/living/living_page.dart';
import 'package:buddy/widgets/action_sheet.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';

const _tabs = {
  HomeTab.home: IosTabItem(
    icon: CupertinoIcons.house,
    activeIcon: CupertinoIcons.house_fill,
    label: 'Home',
  ),
  HomeTab.explore: IosTabItem(
    icon: CupertinoIcons.search,
    activeIcon: CupertinoIcons.search,
    label: 'Explore',
  ),
  HomeTab.flatmates: IosTabItem(
    icon: CupertinoIcons.person_2,
    activeIcon: CupertinoIcons.person_2_fill,
    label: 'Flatmates',
  ),
  HomeTab.living: IosTabItem(
    icon: Icons.weekend_outlined,
    activeIcon: Icons.weekend,
    label: 'Living',
  ),
};

/// The four tabs. Pages are built on first visit and then keep their state.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _nav = HomeNav();
  final _opened = <HomeTab>{};

  @override
  void dispose() {
    _nav.dispose();
    super.dispose();
  }

  Widget _page(HomeTab tab) => switch (tab) {
    HomeTab.home => HomePage(nav: _nav),
    HomeTab.explore => ExplorePage(nav: _nav),
    HomeTab.flatmates => FlatmatesPage(nav: _nav),
    HomeTab.living => LivingPage(nav: _nav),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _nav,
    builder: (context, _) {
      final t = context.tokens;
      final tab = _nav.tab;
      _opened.add(tab);
      final wide = MediaQuery.sizeOf(context).width > 600;
      final pages = IndexedStack(
        index: tab.index,
        children: [
          for (final each in HomeTab.values)
            // Stops hidden tabs from animating
            TickerMode(
              enabled: each == tab,
              child:
                  _opened.contains(each)
                      ? _page(each)
                      : const SizedBox.shrink(),
            ),
        ],
      );
      return PopScope(
        canPop: tab == HomeTab.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _nav.go(HomeTab.home);
        },
        child: Scaffold(
          backgroundColor: t.bg,
          // Pages scroll behind the floating tab bar
          extendBody: !wide,
          body:
              wide
                  ? Row(
                    children: [
                      NavigationRail(
                        backgroundColor: t.surface,
                        labelType: NavigationRailLabelType.all,
                        selectedIndex: tab.index,
                        onDestinationSelected:
                            (i) => _nav.go(HomeTab.values[i]),
                        leading: IconButton.filled(
                          icon: const Icon(Icons.add),
                          tooltip: 'Post something',
                          onPressed: () => showPostSheet(context),
                        ),
                        destinations: [
                          for (final item in _tabs.values)
                            NavigationRailDestination(
                              icon: Icon(item.icon),
                              selectedIcon: Icon(item.activeIcon),
                              label: Text(item.label),
                            ),
                        ],
                      ),
                      Expanded(child: pages),
                    ],
                  )
                  : pages,
          bottomNavigationBar:
              wide
                  ? null
                  : IosTabBar(
                    currentIndex: tab.index,
                    onTap: (i) => _nav.go(HomeTab.values[i]),
                    onCenterAction: () => showPostSheet(context),
                    items: _tabs.values.toList(),
                  ),
        ),
      );
    },
  );
}
