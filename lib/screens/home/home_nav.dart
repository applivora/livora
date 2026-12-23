import 'package:flutter/material.dart';
import 'package:buddy/models/filter_criteria.dart';

enum HomeTab { home, explore, flatmates, living }

/// Which tab is open and what Explore and Flatmates are filtered by.
class HomeNav extends ChangeNotifier {
  HomeTab _tab = HomeTab.home;
  String _segment = 'room';

  final search = TextEditingController();
  final searchFocus = FocusNode();
  final flatmateSearch = TextEditingController();
  final _criteria = <String, ValueNotifier<FilterCriteria>>{};

  HomeTab get tab => _tab;

  /// Explore segment: room, hostel or service.
  String get segment => _segment;

  ValueNotifier<FilterCriteria> criteria(String category) => _criteria
      .putIfAbsent(category, () => ValueNotifier(FilterCriteria.empty));

  void go(HomeTab tab) {
    if (_tab == HomeTab.explore && tab != HomeTab.explore) {
      searchFocus.unfocus();
    }
    _tab = tab;
    notifyListeners();
  }

  void showSegment(String segment) {
    _segment = segment;
    notifyListeners();
  }

  /// Opens a category, with [filter] when given.
  void browse(String category, {FilterCriteria? filter}) {
    if (filter != null) criteria(category).value = filter;
    if (category == 'flatmate') return go(HomeTab.flatmates);
    if (filter != null) search.clear();
    _segment = category;
    go(HomeTab.explore);
  }

  void startSearch() {
    go(HomeTab.explore);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => searchFocus.requestFocus(),
    );
  }

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    flatmateSearch.dispose();
    for (final c in _criteria.values) {
      c.dispose();
    }
    super.dispose();
  }
}
