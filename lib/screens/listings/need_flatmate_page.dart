import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/screens/details/flatmate_details.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:buddy/services/optimized_data_service.dart';
import 'package:buddy/utils/date_helper.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/widgets/common/advanced_filter_bottom_sheet.dart';
import 'package:buddy/widgets/common/active_filter_bar.dart';
import 'package:buddy/widgets/common/verification_badge.dart';

class NeedFlatmatePage extends StatefulWidget {
  const NeedFlatmatePage({super.key});

  @override
  State<NeedFlatmatePage> createState() => _NeedFlatmatePageState();
}

class _NeedFlatmatePageState extends State<NeedFlatmatePage> {
  final TextEditingController _searchController = TextEditingController();
  final OptimizedDataService _dataService = OptimizedDataService();
  String _searchQuery = '';
  FilterCriteria _criteria = const FilterCriteria();

  List<Map<String, dynamic>> _flatmates = [];
  bool _isLoading = true;
  int _visibleCount = 10;
  void _showMore() {
    setState(() {
      _visibleCount += 10;
    });
  }

  int? _hoveredFlatmateCardIndex;
  final bool _showPlaceholdersOnly = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );
    _fetchFlatmates();
  }

  Future<void> _fetchFlatmates({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
    });
    try {
      // Use cached data instead of direct Firestore query
      final result = await _dataService.getFlatmatesPaginated(
        pageSize: 50, // Fetch more flatmates initially
        filters: {'visibility': true},
        forceRefresh: forceRefresh,
      );

      final loaded = result.data;
      if (result.hasError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Failed to load flatmates')),
        );
      }

      setState(() {
        _flatmates = loaded;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _flatmates = [];
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load flatmates: $e')));
      }
    }
  }

  /// Reads a number stored either as a number or as numeric text
  /// (e.g. "8,000"). Returns null when it isn't a number.
  static double? _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String)
      return double.tryParse(v.replaceAll(RegExp(r'[^0-9.]'), ''));
    return null;
  }

  List<Map<String, dynamic>> get _filteredFlatmates {
    return _flatmates.where((flatmate) {
      // 1. Budget
      // Requests store the budget as text ("8000"), other listings as a
      // number, so accept both.
      final budget =
          _asDouble(flatmate['budget']) ??
          _asDouble(flatmate['rent']) ??
          _asDouble(flatmate['expectedRent']);
      if (budget != null) {
        if (budget < _criteria.minBudget || budget > _criteria.maxBudget) {
          return false;
        }
      }

      // 2. Location
      final prefLocation =
          (flatmate['preferredLocation'] ??
                  flatmate['location'] ??
                  flatmate['city'] ??
                  '')
              .toString()
              .toLowerCase();
      if (_criteria.locality != null && _criteria.locality!.isNotEmpty) {
        if (!prefLocation.contains(_criteria.locality!.toLowerCase())) {
          return false;
        }
      }

      // 3. Gender
      final gender = (flatmate['gender'] ?? '').toString().toLowerCase();
      if (_criteria.gender != null &&
          _criteria.gender != 'Any' &&
          _criteria.gender != 'All') {
        if (!gender.contains(_criteria.gender!.toLowerCase())) {
          return false;
        }
      }

      // 4. Amenities
      if (_criteria.amenities.isNotEmpty) {
        final amenitiesList =
            (flatmate['amenities'] as List?)
                ?.map((e) => e.toString().toLowerCase())
                .toList() ??
            [];
        final hasAny = _criteria.amenities.any(
          (a) => amenitiesList.contains(a.toLowerCase()),
        );
        if (!hasAny) return false;
      }

      // 5. Lifestyle tags
      if (_criteria.lifestyleTags.isNotEmpty) {
        final habits =
            (flatmate['lifestyle'] as List?)
                ?.map((e) => e.toString().toLowerCase())
                .toList() ??
            (flatmate['habits'] as List?)
                ?.map((e) => e.toString().toLowerCase())
                .toList() ??
            [];
        final hasAny = _criteria.lifestyleTags.any(
          (t) => habits.contains(t.toLowerCase()),
        );
        if (!hasAny) return false;
      }

      // 6. Search query
      final matchesSearch =
          _searchQuery.isEmpty ||
          (flatmate['name']?.toString().toLowerCase().contains(
                _searchQuery.toLowerCase(),
              ) ??
              false) ||
          prefLocation.contains(_searchQuery.toLowerCase());

      return matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF23262F) : Colors.white;
    final labelColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F0F0F) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF0F0F0F) : Colors.white,
        elevation: 0,
        title: Text(
          'Find Flatmates',
          style: TextStyle(
            color: isDark ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => _fetchFlatmates(forceRefresh: true),
        color: BuddyTheme.primaryColor,
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context, labelColor),
                  const SizedBox(height: BuddyTheme.spacingLg),
                  _buildSearchSection(context, cardColor, labelColor),
                  const SizedBox(height: BuddyTheme.spacingMd),
                  _buildSectionHeader(
                    context,
                    'All Flatmates',
                    () {},
                    labelColor,
                  ),
                  const SizedBox(height: BuddyTheme.spacingSm),
                  _buildFlatmateGrid(context, cardColor, labelColor),
                  SizedBox(height: MediaQuery.of(context).padding.bottom),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color labelColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Find Your',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall!.copyWith(color: labelColor),
        ),
        Text(
          'Ideal Flatmate',
          style: Theme.of(context).textTheme.titleLarge!.copyWith(
            fontWeight: FontWeight.bold,
            color: BuddyTheme.primaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchSection(
    BuildContext context,
    Color cardColor,
    Color labelColor,
  ) {
    return Column(
      children: [
        // Search bar
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF23262F),
            borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
            border: Border.all(color: Colors.white12),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            style: const TextStyle(color: Colors.white),
            cursorColor: Colors.white70,
            decoration: const InputDecoration(
              hintText: 'Search by name, interests, location...',
              hintStyle: TextStyle(color: Colors.white),
              prefixIcon: Icon(Icons.search, color: Colors.white38),
              border: InputBorder.none,
              contentPadding: EdgeInsets.all(BuddyTheme.spacingMd),
              filled: false,
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Active Filter Bar & Advanced Filter Trigger
        ActiveFilterBar(
          criteria: _criteria,
          category: 'flatmate',
          onOpenFilter: () {
            AdvancedFilterBottomSheet.show(
              context: context,
              category: 'flatmate',
              initialCriteria: _criteria,
              onApply: (newCriteria) {
                setState(() => _criteria = newCriteria);
              },
            );
          },
          onCriteriaChanged: (newCriteria) {
            setState(() => _criteria = newCriteria);
          },
        ),
      ],
    );
  }

  Widget _buildFilterChip(
    String label,
    String value,
    List<String> options,
    Function(String) onChanged,
    Color cardColor,
    Color labelColor,
    Color borderColor,
  ) {
    final isSelected = value != options.first;
    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          backgroundColor: cardColor,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (ctx) {
            return ListView(
              shrinkWrap: true,
              children:
                  options.map((option) {
                    final isActive = option == value;
                    return ListTile(
                      title: Text(option, style: TextStyle(color: labelColor)),
                      trailing:
                          isActive
                              ? Icon(
                                Icons.check,
                                color: BuddyTheme.primaryColor,
                              )
                              : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        if (option != value) onChanged(option);
                      },
                    );
                  }).toList(),
            );
          },
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: BuddyTheme.spacingSm,
          vertical: BuddyTheme.spacingXs,
        ),
        decoration: BoxDecoration(
          color: isSelected ? BuddyTheme.primaryColor : cardColor,
          borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusSm),
          border: Border.all(
            color: isSelected ? BuddyTheme.primaryColor : borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value == options.first ? label : value,
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                color: isSelected ? BuddyTheme.textLightColor : labelColor,
              ),
            ),
            const SizedBox(width: BuddyTheme.spacingXxs),
            Icon(
              Icons.keyboard_arrow_down,
              size: BuddyTheme.iconSizeSm,
              color: isSelected ? BuddyTheme.textLightColor : labelColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title,
    VoidCallback onTap,
    Color labelColor,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildFlatmateGrid(
    BuildContext context,
    Color cardColor,
    Color labelColor,
  ) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    if (_filteredFlatmates.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text(
            "No flatmates found.",
            style: TextStyle(
              fontSize: 18,
              color: Colors.white.withOpacity(0.7),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    if (kIsWeb) {
      const double cardSpacing = 20.0;
      const int crossAxisCount = 3;
      final double gridWidth =
          MediaQuery.of(context).size.width - (BuddyTheme.spacingMd * 2);
      final double cardSize =
          (gridWidth - (cardSpacing * (crossAxisCount - 1))) / crossAxisCount;
      final int showCount =
          _filteredFlatmates.length > _visibleCount
              ? _visibleCount
              : _filteredFlatmates.length;
      if (_filteredFlatmates.length < 3) {
        // Left-align 1 or 2 cards
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: List.generate(showCount, (index) {
                  final flatmate = _filteredFlatmates[index];
                  return Padding(
                    padding: EdgeInsets.only(
                      right: index < showCount - 1 ? cardSpacing : 0,
                    ),
                    child: _buildFlatmateCardWeb(
                      context,
                      flatmate,
                      index,
                      cardSize,
                    ),
                  );
                }),
              ),
            ),
            if (_filteredFlatmates.length > showCount)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: TextButton(
                  onPressed: _showMore,
                  child: const Text('See More'),
                ),
              ),
          ],
        );
      } else {
        // 3 or more: use grid
        return Column(
          children: [
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                childAspectRatio: 320 / 200,
                crossAxisSpacing: cardSpacing,
                mainAxisSpacing: cardSpacing,
              ),
              itemCount: showCount,
              itemBuilder: (context, index) {
                final flatmate = _filteredFlatmates[index];
                return _buildFlatmateCardWeb(
                  context,
                  flatmate,
                  index,
                  cardSize,
                );
              },
            ),
            if (_filteredFlatmates.length > showCount)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: TextButton(
                  onPressed: _showMore,
                  child: const Text('See More'),
                ),
              ),
          ],
        );
      }
    } else {
      // Mobile layout: single column
      final int showCount =
          _filteredFlatmates.length > _visibleCount
              ? _visibleCount
              : _filteredFlatmates.length;
      final List<Widget> flatmateCards =
          _filteredFlatmates
              .take(showCount)
              .map(
                (flatmate) => Column(
                  children: [
                    _buildFlatmateCard(
                      context,
                      flatmate,
                      cardColor,
                      labelColor,
                    ),
                    const SizedBox(height: BuddyTheme.spacingMd),
                  ],
                ),
              )
              .toList();
      if (_filteredFlatmates.length > showCount) {
        flatmateCards.add(
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: GestureDetector(
                  onTap: _showMore,
                  child: Text(
                    'See More',
                    style: TextStyle(
                      color: BuddyTheme.primaryColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return Column(children: flatmateCards);
    }
  }

  Widget _buildFlatmateCardWeb(
    BuildContext context,
    Map<String, dynamic> flatmate,
    int index,
    double cardSize,
  ) {
    final double cardWidth = 420.0;
    final double padding = 16.0;
    final double avatarRadius = 35.0;
    final double titleFontSize = 20.0;
    final double subtitleFontSize = 15.0;
    final double locationFontSize = 14.0;
    final double iconSize = 20.0;
    final double infoBoxHeight = 54.0;
    final double infoBoxRadius = 16.0;
    final String? imageUrl = flatmate['profilePhotoUrl'] as String?;

    // Debug logging for image URL
    debugPrint('Flatmate photo URL: $imageUrl');
    debugPrint('Flatmate data: ${flatmate.toString()}');

    // Validate and fix the image URL
    final String? validatedImageUrl =
        imageUrl != null && imageUrl.isNotEmpty ? imageUrl : null;
    if (validatedImageUrl != imageUrl) {
      debugPrint('Image URL validated/fixed: $validatedImageUrl');
    }

    final String name = (flatmate['name'] ?? '').toString();
    final String age = (flatmate['age'] ?? '').toString();
    final String occupation = (flatmate['occupation'] ?? '').toString();
    final String location =
        (flatmate['location'] ?? flatmate['preferredLocation'] ?? '')
            .toString();
    String budget = (flatmate['budget'] ?? '').toString();

    String moveIn = '';
    final moveInRaw = flatmate['moveInDate'];
    if (moveInRaw != null) {
      if (moveInRaw is Timestamp) {
        moveIn = _formatDate(moveInRaw.toDate());
      } else if (moveInRaw is DateTime) {
        moveIn = _formatDate(moveInRaw);
      } else if (moveInRaw is String) {
        final parsed = DateTime.tryParse(moveInRaw);
        if (parsed != null) {
          moveIn = _formatDate(parsed);
        } else {
          moveIn = moveInRaw;
        }
      } else {
        moveIn = moveInRaw.toString();
      }
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hoveredFlatmateCardIndex = index),
      onExit: (_) => setState(() => _hoveredFlatmateCardIndex = null),
      child: GestureDetector(
        onTap: () {
          _viewFlatmateDetails(flatmate);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          transform:
              _hoveredFlatmateCardIndex == index
                  ? (Matrix4.identity()..scale(1.04))
                  : Matrix4.identity(),
          decoration: BoxDecoration(
            color: const Color(0xFF23262F),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: _hoveredFlatmateCardIndex == index ? 32 : 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          width: cardWidth,
          margin: const EdgeInsets.only(bottom: 32.0),
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with photo and basic info
                Row(
                  children: [
                    validatedImageUrl != null &&
                            validatedImageUrl.isNotEmpty &&
                            !_showPlaceholdersOnly
                        ? FutureBuilder<bool>(
                          future: Future.value(true), // Simplified image check
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return Container(
                                width: avatarRadius * 2,
                                height: avatarRadius * 2,
                                decoration: BoxDecoration(
                                  color: Colors.white12,
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white38,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }

                            final isAccessible = snapshot.data ?? false;
                            if (!isAccessible) {
                              debugPrint(
                                'Image not accessible, showing placeholder',
                              );
                              return CircleAvatar(
                                radius: avatarRadius,
                                backgroundColor: Colors.white12,
                                child: Icon(
                                  Icons.person_outline,
                                  color: Colors.white38,
                                  size: avatarRadius,
                                ),
                              );
                            }

                            return ClipOval(
                              child: CachedNetworkImage(
                                imageUrl: validatedImageUrl,
                                width: avatarRadius * 2,
                                height: avatarRadius * 2,
                                fit: BoxFit.cover,
                                placeholder:
                                    (context, url) => Container(
                                      width: avatarRadius * 2,
                                      height: avatarRadius * 2,
                                      color: Colors.white12,
                                      child: Icon(
                                        Icons.person_outline,
                                        color: Colors.white38,
                                        size: avatarRadius,
                                      ),
                                    ),
                                errorWidget: (context, url, error) {
                                  debugPrint(
                                    'CachedNetworkImage error for URL: $url',
                                  );
                                  debugPrint('Error: $error');
                                  // Mark this image as inaccessible for future reference
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    _markImageAsInaccessible(validatedImageUrl);
                                  });
                                  return Container(
                                    width: avatarRadius * 2,
                                    height: avatarRadius * 2,
                                    color: Colors.white12,
                                    child: Icon(
                                      Icons.person_outline,
                                      color: Colors.white38,
                                      size: avatarRadius,
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        )
                        : CircleAvatar(
                          radius: avatarRadius,
                          backgroundColor: Colors.white12,
                          child: Icon(
                            Icons.person_outline,
                            color: Colors.white38,
                            size: avatarRadius,
                          ),
                        ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: titleFontSize,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              VerificationBadge(
                                userId:
                                    flatmate['userId'] ??
                                    flatmate['uid'] ??
                                    flatmate['ownerId'],
                                size: 16,
                              ),
                            ],
                          ),
                          Text(
                            '$age • $occupation',
                            style: TextStyle(
                              fontSize: subtitleFontSize,
                              color: Colors.white.withOpacity(0.7),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on,
                                color: Colors.white.withOpacity(0.7),
                                size: iconSize,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                location,
                                style: TextStyle(
                                  fontSize: locationFontSize,
                                  color: Colors.white.withOpacity(0.7),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: infoBoxHeight,
                        decoration: BoxDecoration(
                          color: const Color(0xFF232B3A),
                          borderRadius: BorderRadius.circular(infoBoxRadius),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Budget',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              budget,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF4F8CFF),
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: infoBoxHeight,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2C25),
                          borderRadius: BorderRadius.circular(infoBoxRadius),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Move-in Date',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              moveIn,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF3DDC97),
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      _viewFlatmateDetails(flatmate);
                    },
                    icon: const Icon(Icons.remove_red_eye, color: Colors.white),
                    label: const Text(
                      'View Details',
                      style: TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF64B5F6),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFlatmateCard(
    BuildContext context,
    Map<String, dynamic> flatmate,
    Color cardColor,
    Color labelColor,
  ) {
    // Optimized sizes for web and mobile
    final isWeb = kIsWeb;
    final double padding = isWeb ? 16.0 : 20.0;
    final double avatarRadius = isWeb ? 30.0 : 35.0;
    final double titleFontSize = isWeb ? 18.0 : 22.0;
    final double subtitleFontSize = isWeb ? 14.0 : 16.0;
    final double locationFontSize = isWeb ? 12.0 : 14.0;
    final double spacing = isWeb ? 6.0 : 10.0;
    final double iconSize = isWeb ? 16.0 : 20.0;

    final Color accentColor = const Color(0xFF64B5F6);

    // Debug logging for image URL
    final String? imageUrl = flatmate['profilePhoto'] as String?;
    debugPrint('Mobile Flatmate photo URL: $imageUrl');

    // Validate and fix the image URL
    final String? validatedImageUrl =
        imageUrl != null && imageUrl.isNotEmpty ? imageUrl : null;
    if (validatedImageUrl != imageUrl) {
      debugPrint('Mobile Image URL validated/fixed: $validatedImageUrl');
    }

    return Container(
      decoration: BuddyTheme.cardDecoration.copyWith(color: cardColor),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with photo and basic info
            Row(
              children: [
                validatedImageUrl != null && validatedImageUrl.isNotEmpty
                    ? FutureBuilder<bool>(
                      future: Future.value(true), // Simplified image check
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return Container(
                            width: avatarRadius * 2,
                            height: avatarRadius * 2,
                            decoration: BoxDecoration(
                              color: cardColor,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }

                        final isAccessible = snapshot.data ?? false;
                        if (!isAccessible) {
                          debugPrint(
                            'Mobile image not accessible, showing placeholder',
                          );
                          return CircleAvatar(
                            radius: avatarRadius,
                            backgroundColor: cardColor,
                            child: Icon(
                              Icons.person,
                              color: Colors.white,
                              size: isWeb ? 24 : 28,
                            ),
                          );
                        }

                        return ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: validatedImageUrl,
                            width: avatarRadius * 2,
                            height: avatarRadius * 2,
                            fit: BoxFit.cover,
                            placeholder:
                                (context, url) => Container(
                                  width: avatarRadius * 2,
                                  height: avatarRadius * 2,
                                  color: cardColor,
                                  child: Icon(
                                    Icons.person,
                                    color: Colors.white,
                                    size: isWeb ? 24 : 28,
                                  ),
                                ),
                            errorWidget: (context, url, error) {
                              debugPrint(
                                'Mobile CachedNetworkImage error for URL: $url',
                              );
                              debugPrint('Error: $error');
                              return Container(
                                width: avatarRadius * 2,
                                height: avatarRadius * 2,
                                color: cardColor,
                                child: Icon(
                                  Icons.person,
                                  color: Colors.white,
                                  size: isWeb ? 24 : 28,
                                ),
                              );
                            },
                          ),
                        );
                      },
                    )
                    : CircleAvatar(
                      radius: avatarRadius,
                      backgroundColor: cardColor,
                      child: Icon(
                        Icons.person,
                        color: Colors.white,
                        size: isWeb ? 24 : 28,
                      ),
                    ),
                SizedBox(width: spacing),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              flatmate['name'] ?? 'No Name',
                              style: TextStyle(
                                fontSize: titleFontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          VerificationBadge(
                            userId:
                                flatmate['userId'] ??
                                flatmate['uid'] ??
                                flatmate['ownerId'],
                            size: 16,
                          ),
                        ],
                      ),
                      Text(
                        '${flatmate['age'] ?? ''} • ${flatmate['occupation'] ?? ''}',
                        style: TextStyle(
                          fontSize: subtitleFontSize,
                          color: Colors.white.withOpacity(0.7),
                        ),
                      ),
                      SizedBox(height: spacing / 2),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            color: Colors.white.withOpacity(0.7),
                            size: iconSize,
                          ),
                          SizedBox(width: spacing / 2),
                          Text(
                            flatmate['location'] ?? '',
                            style: TextStyle(
                              fontSize: locationFontSize,
                              color: Colors.white.withOpacity(0.7),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: BuddyTheme.spacingMd),
            // Budget and Move-in info
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(BuddyTheme.spacingSm),
                    decoration: BoxDecoration(
                      color: BuddyTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(
                        BuddyTheme.borderRadiusSm,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Budget',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.7),
                          ),
                        ),
                        Text(
                          '₹${flatmate['budget'] ?? ''}',
                          style: TextStyle(
                            fontSize: 16,
                            color: BuddyTheme.primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: BuddyTheme.spacingXs),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(BuddyTheme.spacingSm),
                    decoration: BoxDecoration(
                      color: BuddyTheme.successColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(
                        BuddyTheme.borderRadiusSm,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Move-in Date',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.7),
                          ),
                        ),
                        Text(
                          flatmate['moveInDate'] != null
                              ? (flatmate['moveInDate'] is Timestamp
                                  ? _formatDate(
                                    (flatmate['moveInDate'] as Timestamp)
                                        .toDate(),
                                  )
                                  : (DateTime.tryParse(
                                            flatmate['moveInDate'].toString(),
                                          ) !=
                                          null
                                      ? _formatDate(
                                        DateTime.parse(
                                          flatmate['moveInDate'].toString(),
                                        ),
                                      )
                                      : ''))
                              : '',
                          style: TextStyle(
                            fontSize: 16,
                            color: BuddyTheme.successColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: BuddyTheme.spacingMd),
            // Bio only if available
            if (flatmate['bio']?.isNotEmpty ?? false) ...[
              Text(
                flatmate['bio']!,
                style: TextStyle(fontSize: 16, color: Colors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: BuddyTheme.spacingSm),
            ],
            // Interests (if you store them as a list)
            if (flatmate['interests'] != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Interests',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: BuddyTheme.spacingXs),
                  Wrap(
                    spacing: BuddyTheme.spacingXs,
                    runSpacing: BuddyTheme.spacingXs,
                    children:
                        (flatmate['interests'] as List)
                            .map<Widget>(
                              (interest) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: BuddyTheme.spacingXs,
                                  vertical: BuddyTheme.spacingXxs,
                                ),
                                decoration: BoxDecoration(
                                  color: BuddyTheme.accentColor.withOpacity(
                                    0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    BuddyTheme.borderRadiusXs,
                                  ),
                                  border: Border.all(
                                    color: BuddyTheme.accentColor.withOpacity(
                                      0.3,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  interest,
                                  style: TextStyle(
                                    color: BuddyTheme.accentColor,
                                    fontSize: BuddyTheme.fontSizeXs,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                  const SizedBox(height: BuddyTheme.spacingMd),
                ],
              ),
            const SizedBox(height: BuddyTheme.spacingSm),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _viewFlatmateDetails(flatmate),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    vertical: BuddyTheme.spacingSm,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      BuddyTheme.borderRadiusSm,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.visibility,
                      size: BuddyTheme.iconSizeSm,
                      color: Colors.white,
                    ),
                    const SizedBox(width: BuddyTheme.spacingXs),
                    Text(
                      'View Details',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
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

  void _viewFlatmateDetails(Map<String, dynamic> flatmate) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FlatmateDetailsPage(flatmateData: flatmate),
      ),
    );
  }

  String _formatDate(dynamic date) {
    return DateHelper.formatDate(date);
  }

  void _markImageAsInaccessible(String? imageUrl) {
    if (imageUrl != null) {
      debugPrint('Image marked as inaccessible: $imageUrl');
    }
  }
}
