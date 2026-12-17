import 'package:flutter/material.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/saved_search.dart';
import 'package:buddy/services/saved_search_service.dart';

class AdvancedFilterBottomSheet extends StatefulWidget {
  final FilterCriteria initialCriteria;
  final String category; // 'room', 'flatmate', 'hostel', 'service'
  final List<String> availableLocations;
  final ValueChanged<FilterCriteria> onApply;

  const AdvancedFilterBottomSheet({
    super.key,
    required this.initialCriteria,
    required this.category,
    this.availableLocations = const ['All Cities'],
    required this.onApply,
  });

  static Future<void> show({
    required BuildContext context,
    required FilterCriteria initialCriteria,
    required String category,
    List<String> availableLocations = const ['All Cities'],
    required ValueChanged<FilterCriteria> onApply,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => AdvancedFilterBottomSheet(
            initialCriteria: initialCriteria,
            category: category,
            availableLocations: availableLocations,
            onApply: onApply,
          ),
    );
  }

  @override
  State<AdvancedFilterBottomSheet> createState() =>
      _AdvancedFilterBottomSheetState();
}

class _AdvancedFilterBottomSheetState extends State<AdvancedFilterBottomSheet> {
  late RangeValues _budgetRange;
  late String _selectedLocation;
  late String _genderPreference;
  late String _roomType;
  late String _flatSize;
  DateTime? _moveInDate;
  late Set<String> _selectedAmenities;
  late Set<String> _selectedLifestyleTags;

  final List<String> _allAmenities = [
    'WiFi',
    'Air Conditioner',
    'Attached Washroom',
    'Power Backup',
    'RO Water',
    'Parking',
    'CCTV Security',
    'Geyser',
    'Washing Machine',
    'Refrigerator',
    'Kitchen Access',
    'Housekeeping',
  ];

  final List<String> _allLifestyleTags = [
    'Early Bird',
    'Night Owl',
    'Non-Smoker',
    'Vegetarian',
    'Pet Friendly',
    'Clean & Tidy',
    'Fitness Lover',
    'Studious',
    'Working Professional',
    'Party Friendly',
  ];

  @override
  void initState() {
    super.initState();
    _budgetRange = RangeValues(
      widget.initialCriteria.minBudget.clamp(0.0, 50000.0),
      widget.initialCriteria.maxBudget.clamp(0.0, 50000.0),
    );
    _selectedLocation = widget.initialCriteria.location;
    _genderPreference = widget.initialCriteria.genderPreference;
    _roomType = widget.initialCriteria.roomType;
    _flatSize = widget.initialCriteria.flatSize;
    _moveInDate = widget.initialCriteria.moveInDate;
    _selectedAmenities = Set.from(widget.initialCriteria.amenities);
    _selectedLifestyleTags = Set.from(widget.initialCriteria.lifestyleTags);
  }

  void _resetFilters() {
    setState(() {
      _budgetRange = const RangeValues(0, 50000);
      _selectedLocation = 'All Cities';
      _genderPreference = 'All';
      _roomType = 'All';
      _flatSize = 'All';
      _moveInDate = null;
      _selectedAmenities.clear();
      _selectedLifestyleTags.clear();
    });
  }

  FilterCriteria _currentCriteria() {
    return FilterCriteria(
      minBudget: _budgetRange.start,
      maxBudget: _budgetRange.end,
      location: _selectedLocation,
      genderPreference: _genderPreference,
      moveInDate: _moveInDate,
      roomType: _roomType,
      flatSize: _flatSize,
      amenities: _selectedAmenities.toList(),
      lifestyleTags: _selectedLifestyleTags.toList(),
    );
  }

  void _promptSaveSearch() {
    final titleController = TextEditingController(
      text:
          '${_selectedLocation != 'All Cities' ? _selectedLocation : widget.category.toUpperCase()} Search',
    );

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF23262F),
            title: const Text(
              'Save This Search',
              style: TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Get instant alerts whenever a new listing matches your exact preferences.',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Search Name',
                    labelStyle: const TextStyle(color: Colors.grey),
                    filled: true,
                    fillColor: Colors.black26,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final saved = SavedSearch(
                    id: '',
                    userId: '',
                    title:
                        titleController.text.trim().isEmpty
                            ? 'My Search'
                            : titleController.text.trim(),
                    category: widget.category,
                    criteria: _currentCriteria(),
                    createdAt: DateTime.now(),
                  );
                  final success = await SavedSearchService().saveSearch(saved);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          success
                              ? 'Search & alerts saved!'
                              : 'Failed to save search.',
                        ),
                        backgroundColor: success ? Colors.green : Colors.red,
                      ),
                    );
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = BuddyTheme.primaryColor;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E212A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Header handle & title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                const Text(
                  'Filters',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _promptSaveSearch,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: const Text(
                    'Save Search',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: _resetFilters,
                  child: const Text(
                    'Reset',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Colors.white12),

          // Scrollable filter content
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                // Budget Range
                _buildSectionTitle('Budget Range'),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '₹${_budgetRange.start.toInt()}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    Text(
                      _budgetRange.end >= 50000
                          ? '₹50,000+'
                          : '₹${_budgetRange.end.toInt()}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
                RangeSlider(
                  values: _budgetRange,
                  min: 0,
                  max: 50000,
                  divisions: 50,
                  activeColor: primaryColor,
                  inactiveColor: primaryColor.withOpacity(0.2),
                  labels: RangeLabels(
                    '₹${_budgetRange.start.toInt()}',
                    '₹${_budgetRange.end.toInt()}',
                  ),
                  onChanged: (vals) => setState(() => _budgetRange = vals),
                ),
                const SizedBox(height: 16),

                // Location / Area
                _buildSectionTitle('Locality / City'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF282C37) : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value:
                          widget.availableLocations.contains(_selectedLocation)
                              ? _selectedLocation
                              : widget.availableLocations.first,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF23262F),
                      items:
                          widget.availableLocations
                              .map(
                                (loc) => DropdownMenuItem(
                                  value: loc,
                                  child: Text(loc),
                                ),
                              )
                              .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedLocation = v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Gender Preference
                _buildSectionTitle('Gender Preference'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children:
                      ['All', 'Male', 'Female', 'Mixed'].map((g) {
                        final selected =
                            _genderPreference.toLowerCase() == g.toLowerCase();
                        return ChoiceChip(
                          label: Text(g),
                          selected: selected,
                          selectedColor: primaryColor.withOpacity(0.25),
                          onSelected:
                              (val) => setState(() => _genderPreference = g),
                        );
                      }).toList(),
                ),
                const SizedBox(height: 20),

                // Move-in Date
                _buildSectionTitle('Available / Move-in Date'),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _moveInDate ?? DateTime.now(),
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 30),
                      ),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _moveInDate = picked);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color:
                          isDark ? const Color(0xFF282C37) : Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_month_outlined,
                          color: primaryColor,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _moveInDate != null
                              ? '${_moveInDate!.day}/${_moveInDate!.month}/${_moveInDate!.year}'
                              : 'Select Move-in Date',
                          style: TextStyle(
                            color:
                                _moveInDate != null
                                    ? Colors.white
                                    : Colors.grey,
                          ),
                        ),
                        if (_moveInDate != null) ...[
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => setState(() => _moveInDate = null),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Amenities List
                _buildSectionTitle('Amenities'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      _allAmenities.map((amenity) {
                        final selected = _selectedAmenities.contains(amenity);
                        return FilterChip(
                          label: Text(amenity),
                          selected: selected,
                          selectedColor: primaryColor.withOpacity(0.25),
                          checkmarkColor: primaryColor,
                          onSelected: (val) {
                            setState(() {
                              if (val) {
                                _selectedAmenities.add(amenity);
                              } else {
                                _selectedAmenities.remove(amenity);
                              }
                            });
                          },
                        );
                      }).toList(),
                ),
                const SizedBox(height: 20),

                // Lifestyle Tags
                _buildSectionTitle('Lifestyle & Preferences'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      _allLifestyleTags.map((tag) {
                        final selected = _selectedLifestyleTags.contains(tag);
                        return FilterChip(
                          label: Text(tag),
                          selected: selected,
                          selectedColor: BuddyTheme.secondaryColor.withOpacity(
                            0.25,
                          ),
                          checkmarkColor: BuddyTheme.secondaryColor,
                          onSelected: (val) {
                            setState(() {
                              if (val) {
                                _selectedLifestyleTags.add(tag);
                              } else {
                                _selectedLifestyleTags.remove(tag);
                              }
                            });
                          },
                        );
                      }).toList(),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),

          // Bottom Action Button
          Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 10,
              bottom: MediaQuery.of(context).padding.bottom + 14,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  widget.onApply(_currentCriteria());
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.2,
      ),
    );
  }
}
