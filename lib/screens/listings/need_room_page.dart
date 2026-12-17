import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:buddy/config/theme.dart';
import 'package:buddy/main.dart';
import 'package:buddy/services/optimized_data_service.dart';
import 'package:buddy/services/optimized_image_service.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/widgets/common/advanced_filter_bottom_sheet.dart';
import 'package:buddy/widgets/common/active_filter_bar.dart';
import 'package:buddy/widgets/common/verification_badge.dart';
// import 'widgets/optimized_paginated_list.dart';

class NeedRoomPage extends StatefulWidget {
  const NeedRoomPage({super.key});

  @override
  State<NeedRoomPage> createState() => _NeedRoomPageState();
}

class _NeedRoomPageState extends State<NeedRoomPage> with RouteAware {
  int _visibleCount = 10;
  void _showMore() {
    setState(() {
      _visibleCount += 10;
    });
  }

  FilterCriteria _criteria = const FilterCriteria();
  String _searchQuery = '';

  final TextEditingController _searchController = TextEditingController();
  final OptimizedDataService _dataService = OptimizedDataService();
  final OptimizedImageService _imageService = OptimizedImageService();

  List<String> _locations = ['All Cities'];
  List<Map<String, dynamic>> _rooms = []; // <-- Now fetched from Firebase
  bool _isLoading = true;
  int? _hoveredRoomCardIndex;

  @override
  void initState() {
    super.initState();
    _fetchRooms();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void didPopNext() {
    // Refresh data when returning to this page (after payment)
    _fetchRooms();
  }

  /// Build a filters map from current criteria for the data service query
  Map<String, dynamic> _buildFilters() {
    final filters = <String, dynamic>{};
    if (_criteria.location.isNotEmpty && _criteria.location != 'All Cities') {
      filters['location'] = _criteria.location;
    }
    if (_criteria.genderPreference != 'All') {
      filters['genderComposition'] = _criteria.genderPreference;
    }
    if (_criteria.roomType != 'All') {
      filters['roomType'] = _criteria.roomType;
    }
    return filters;
  }

  Future<void> _fetchRooms() async {
    setState(() {
      _isLoading = true;
    });
    try {
      // Use optimized paginated data fetching
      final result = await _dataService.getRoomsPaginated(
        pageSize: 50, // Fetch more rooms initially
        filters: _buildFilters(),
      );

      if (result.hasError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Failed to load rooms')),
        );
      }

      // Extract unique locations from loaded data
      final Set<String> dynamicLocations = {'All Cities'};
      for (final room in result.data) {
        if (room['location'] != null &&
            room['location'].toString().isNotEmpty) {
          dynamicLocations.add(room['location'].toString());
        }
      }

      setState(() {
        _rooms = result.data;
        _locations = dynamicLocations.toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _rooms = [];
        _isLoading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load rooms: $e')));
    }
  }

  List<Map<String, dynamic>> get _filteredRooms {
    return _rooms.where((room) {
      final query = _searchQuery.toLowerCase().trim();

      final matchesSearch =
          query.isEmpty ||
          (room['title']?.toString().toLowerCase().contains(query) ?? false) ||
          (room['location']?.toString().toLowerCase().contains(query) ??
              false) ||
          ((room['facilities'] is Map)
              ? (room['facilities'] as Map).keys.any(
                (a) => a.toString().toLowerCase().contains(query),
              )
              : false);

      if (!matchesSearch) return false;

      // 1. Budget
      final priceVal = double.tryParse(room['rent']?.toString() ?? '0') ?? 0;
      if (priceVal > 0) {
        if (priceVal < _criteria.minBudget || priceVal > _criteria.maxBudget) {
          return false;
        }
      }

      // 2. Location
      final locationStr =
          (room['location'] ?? room['city'] ?? '').toString().toLowerCase();
      if (_criteria.locality != null && _criteria.locality!.isNotEmpty) {
        if (!locationStr.contains(_criteria.locality!.toLowerCase())) {
          return false;
        }
      }

      // 3. Gender
      final genderStr =
          (room['genderComposition'] ?? room['gender'] ?? '')
              .toString()
              .toLowerCase();
      if (_criteria.gender != null &&
          _criteria.gender != 'Any' &&
          _criteria.gender != 'All') {
        if (!genderStr.contains(_criteria.gender!.toLowerCase())) {
          return false;
        }
      }

      // 4. Room Type
      if (_criteria.roomType != 'All' && _criteria.roomType != 'All Types') {
        final roomTypeStr = (room['roomType'] ?? '').toString().toLowerCase();
        if (!roomTypeStr.contains(_criteria.roomType.toLowerCase())) {
          return false;
        }
      }

      // 5. Flat Size
      if (_criteria.flatSize != 'All' && _criteria.flatSize != 'All Sizes') {
        final flatSizeStr = (room['flatSize'] ?? '').toString().toLowerCase();
        if (!flatSizeStr.contains(_criteria.flatSize.toLowerCase())) {
          return false;
        }
      }

      // 6. Amenities
      if (_criteria.amenities.isNotEmpty) {
        final facilities = room['facilities'];
        List<String> amenitiesList = [];
        if (facilities is Map) {
          amenitiesList =
              facilities.keys.map((k) => k.toString().toLowerCase()).toList();
        } else if (facilities is List) {
          amenitiesList =
              facilities.map((k) => k.toString().toLowerCase()).toList();
        }
        final hasAny = _criteria.amenities.any(
          (a) => amenitiesList.contains(a.toLowerCase()),
        );
        if (!hasAny) return false;
      }

      return true;
    }).toList();
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didPushNext() {
    // Do not reset filters here
  }

  @override
  Widget build(BuildContext context) {
    // Always use dark mode colors
    final Color accentColor = const Color(0xFF64B5F6);
    final Color cardColor = const Color(0xFF23262F);
    final Color textPrimary = Colors.white;
    final Color textLight = Colors.white38;
    final Color borderColor = Colors.white12;
    final Color inputFillColor = const Color(0xFF23262F);
    final Color labelColor = textPrimary;
    final Color hintColor = Colors.white38;

    // Set status bar and navigation bar to pure black
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        systemNavigationBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );

    return WillPopScope(
      onWillPop: () async {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil('/home', (route) => false);
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black, // Changed to pure black
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              debugPrint('Refreshing room listings...');
              await _fetchRooms();
              return;
            },
            color: BuddyTheme.primaryColor,
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Padding(
                        padding: const EdgeInsets.all(BuddyTheme.spacingMd),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(context, textPrimary),
                            const SizedBox(height: BuddyTheme.spacingLg),
                            _buildSearchSection(
                              cardColor,
                              inputFillColor,
                              labelColor,
                              hintColor,
                              textLight,
                              textPrimary,
                              accentColor,
                              borderColor,
                            ),
                            const SizedBox(height: BuddyTheme.spacingLg),
                            _buildSectionHeader(
                              'Available Properties',
                              textPrimary,
                              accentColor,
                            ),
                            const SizedBox(height: BuddyTheme.spacingMd),
                            if (_filteredRooms.isEmpty)
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 40,
                                  ),
                                  child: Text(
                                    'No rooms found',
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: textPrimary.withOpacity(0.7),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              )
                            else
                              _buildRoomsGrid(),
                            SizedBox(
                              height:
                                  BuddyTheme.spacingMd +
                                  MediaQuery.of(context).padding.bottom,
                            ),
                          ],
                        ),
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
          'Dream Room',
          style: Theme.of(context).textTheme.titleLarge!.copyWith(
            fontWeight: FontWeight.bold,
            color: BuddyTheme.primaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchSection(
    Color cardColor,
    Color inputFillColor,
    Color hintColor,
    Color labelColor,
    Color textLight,
    Color textPrimary,
    Color accentColor,
    Color borderColor,
  ) {
    return Column(
      children: [
        // Search bar
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF23262F), // Modern dark search bar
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
              hintText: 'Search neighborhoods, amenities, or landmarks...',
              hintStyle: TextStyle(color: Colors.white), // Make hint white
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
          category: 'room',
          onOpenFilter: () {
            AdvancedFilterBottomSheet.show(
              context: context,
              category: 'room',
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

  Widget _buildSectionHeader(
    String title,
    Color textPrimary,
    Color accentColor,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildRoomsGrid() {
    if (kIsWeb) {
      const double cardSpacing = 20.0;
      const int crossAxisCount = 3;
      final double gridWidth =
          MediaQuery.of(context).size.width - (BuddyTheme.spacingMd * 2);
      final double cardSize =
          (gridWidth - (cardSpacing * (crossAxisCount - 1))) / crossAxisCount;
      final int showCount =
          _filteredRooms.length > _visibleCount
              ? _visibleCount
              : _filteredRooms.length;
      if (_filteredRooms.length < 3) {
        // Left-align 1 or 2 cards
        List<Widget> rowCards = List.generate(showCount, (index) {
          final room = _filteredRooms[index];
          return Padding(
            padding: EdgeInsets.only(
              right: index < showCount - 1 ? cardSpacing : 0,
            ),
            child: _buildRoomCardWeb(room, index, cardSize),
          );
        });
        if (_filteredRooms.length > showCount) {
          rowCards.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: TextButton(
                onPressed: _showMore,
                child: const Text('See More'),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: rowCards,
          ),
        );
      } else {
        // 3 or more: use grid
        List<Widget> gridWidgets = [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 1.6,
              crossAxisSpacing: 20.0,
              mainAxisSpacing: 20.0,
            ),
            itemCount: showCount,
            itemBuilder: (context, index) {
              final room = _filteredRooms[index];
              return _buildRoomCardWeb(room, index, cardSize);
            },
          ),
        ];
        if (_filteredRooms.length > showCount) {
          gridWidgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: TextButton(
                onPressed: _showMore,
                child: const Text('See More'),
              ),
            ),
          );
        }
        return Column(children: gridWidgets);
      }
    } else {
      // Mobile layout: single column
      final int showCount =
          _filteredRooms.length > _visibleCount
              ? _visibleCount
              : _filteredRooms.length;
      final List<Widget> roomCards =
          _filteredRooms
              .take(showCount)
              .map(
                (room) => Padding(
                  padding: const EdgeInsets.only(bottom: BuddyTheme.spacingMd),
                  child: _buildRoomCard(
                    room,
                    const Color(0xFF23262F),
                    Colors.white12,
                    Colors.white38,
                    Colors.white,
                    Colors.white70,
                    const Color(0xFF64B5F6),
                    const Color(0xFF90CAF9),
                    const Color(0xFF181A20),
                    const Color(0xFF81C784),
                    const Color(0xFFFFB74D),
                  ),
                ),
              )
              .toList();
      if (_filteredRooms.length > showCount) {
        roomCards.add(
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
      return Column(children: roomCards);
    }
  }

  Widget _buildRoomCardWeb(
    Map<String, dynamic> room,
    int index,
    double cardSize,
  ) {
    final double cardWidth = 320.0;
    final double imageHeight = 140.0;
    // Get the image URL from the firstPhoto field or try to find one from uploadedPhotos
    String? imageUrl = room['firstPhoto'] as String?;
    if (imageUrl == null && room['uploadedPhotos'] != null) {
      final photos = room['uploadedPhotos'];
      if (photos is Map<String, dynamic>) {
        for (final categoryPhotos in photos.values) {
          if (categoryPhotos is List && categoryPhotos.isNotEmpty) {
            imageUrl = categoryPhotos[0] as String;
            break;
          }
        }
      } else if (photos is List) {
        if (photos.isNotEmpty) {
          imageUrl = photos[0].toString();
        }
      }
    }
    if (imageUrl == null &&
        room['imageUrl'] != null &&
        room['imageUrl'].toString().isNotEmpty) {
      imageUrl = room['imageUrl'].toString();
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hoveredRoomCardIndex = index),
      onExit: (_) => setState(() => _hoveredRoomCardIndex = null),
      child: GestureDetector(
        onTap: () {
          Navigator.pushNamed(
            context,
            '/propertyDetails',
            arguments: {'propertyId': room['id']},
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          transform:
              _hoveredRoomCardIndex == index
                  ? (Matrix4.identity()..scale(1.04))
                  : Matrix4.identity(),
          decoration: BoxDecoration(
            color: const Color(0xFF23262F),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: _hoveredRoomCardIndex == index ? 32 : 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          width: cardWidth,
          margin: const EdgeInsets.only(bottom: 32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                ),
                child: _imageService.buildOptimizedImage(
                  imageUrl: imageUrl ?? '',
                  width: cardWidth,
                  height: imageHeight,
                  context: context,
                  fit: BoxFit.cover,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                  ),
                  placeholderColor: Colors.white12,
                  errorColor: Colors.white12,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      room['title'] ?? '',
                      style: const TextStyle(
                        fontSize: 17.0,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      room['location'] ?? '',
                      style: const TextStyle(
                        fontSize: 13.0,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoomCard(
    Map<String, dynamic> room,
    Color cardColor,
    Color borderColor,
    Color textLight,
    Color textPrimary,
    Color textSecondary,
    Color accentColor,
    Color primaryColor,
    Color backgroundColor,
    Color successColor,
    Color warningColor,
  ) {
    // Optimized sizes for web and mobile
    final isWeb = kIsWeb;
    final double imageHeight = isWeb ? 140.0 : 240.0;
    final double padding = isWeb ? 16.0 : 20.0;
    final double titleFontSize = isWeb ? 18.0 : 22.0;
    final double priceFontSize = isWeb ? 16.0 : 20.0;
    final double addressFontSize = isWeb ? 13.0 : 16.0;
    final double buttonFontSize = isWeb ? 14.0 : 16.0;
    final double buttonPadding = isWeb ? 10.0 : 14.0;
    final double spacing = isWeb ? 6.0 : 10.0;
    final double buttonSpacing = isWeb ? 12.0 : 18.0;
    final double iconSize = isWeb ? 16.0 : 20.0;
    final double badgePadding = isWeb ? 6.0 : 8.0;

    // Get the image URL from the firstPhoto field or try to find one from uploadedPhotos
    String? imageUrl = room['firstPhoto'] as String?;
    if (imageUrl == null && room['uploadedPhotos'] != null) {
      final photos = room['uploadedPhotos'];
      if (photos is Map<String, dynamic>) {
        // New format with categories
        for (final categoryPhotos in photos.values) {
          if (categoryPhotos is List && categoryPhotos.isNotEmpty) {
            imageUrl = categoryPhotos[0] as String;
            break;
          }
        }
      } else if (photos is List) {
        // Old format - direct list of photos
        if (photos.isNotEmpty) {
          imageUrl = photos[0].toString();
        }
      }
    }
    // Fallback to imageUrl field if no photos found
    if (imageUrl == null &&
        room['imageUrl'] != null &&
        room['imageUrl'].toString().isNotEmpty) {
      imageUrl = room['imageUrl'];
    }

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image section with availability badge
          Stack(
            children: [
              // Property image
              if (imageUrl != null)
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  child: _imageService.buildOptimizedImage(
                    imageUrl: imageUrl,
                    width:
                        MediaQuery.of(context).size.width -
                        (BuddyTheme.spacingMd * 2),
                    height: imageHeight,
                    context: context,
                    fit: BoxFit.cover,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    placeholderColor: borderColor,
                    errorColor: borderColor,
                  ),
                )
              else
                Container(
                  height: imageHeight,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Icon(
                    Icons.image,
                    color: textLight,
                    size: isWeb ? 40 : 56,
                  ),
                ),

              // Available Now badge
              Positioned(
                left: 12,
                bottom: 12,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: badgePadding,
                    vertical: badgePadding / 2,
                  ),
                ),
              ),
            ],
          ),

          // Content section
          Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title and Price row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Property name
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              room['title'] ?? 'Property Name',
                              style: TextStyle(
                                fontSize: titleFontSize,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                                height: 1.2,
                              ),
                              maxLines: isWeb ? 1 : 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          VerificationBadge(
                            userId:
                                room['userId'] ??
                                room['uid'] ??
                                room['ownerId'],
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: isWeb ? 8 : 12),
                    // Price
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '₹${room['rent'] ?? '120'}',
                                style: TextStyle(
                                  fontSize: priceFontSize,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                              TextSpan(
                                text: '/mo',
                                style: TextStyle(
                                  fontSize: isWeb ? 12.0 : 16.0,
                                  fontWeight: FontWeight.w500,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                SizedBox(height: spacing),

                // Location
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: textSecondary,
                      size: iconSize,
                    ),
                    SizedBox(width: spacing / 2),
                    Expanded(
                      child: Text(
                        room['location'] ?? 'Location',
                        style: TextStyle(
                          fontSize: addressFontSize,
                          color: textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: isWeb ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: buttonSpacing),

                Row(
                  children: [
                    // Room type tag
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: badgePadding,
                        vertical: badgePadding / 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(
                          4,
                        ), // Changed from 16 to 4 for rectangular shape
                      ),
                      child: Text(
                        room['roomType'] ?? 'Shared',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isWeb ? 12 : 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    SizedBox(width: spacing),

                    // Flat size tag
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: badgePadding,
                        vertical: badgePadding / 2,
                      ),
                      decoration: BoxDecoration(
                        color: textSecondary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(
                          4,
                        ), // Changed from 16 to 4 for rectangular shape
                        border: Border.all(
                          color: textSecondary.withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        room['flatSize'] ?? '2 Beds',
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: isWeb ? 12 : 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: buttonSpacing),

                // View Details button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        '/propertyDetails',
                        arguments: {'propertyId': room['id']},
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(vertical: buttonPadding),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'View Details',
                      style: TextStyle(
                        fontSize: buttonFontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
