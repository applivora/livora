import 'package:flutter/material.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/saved_search.dart';
import 'package:buddy/services/saved_search_service.dart';

class ActiveFilterBar extends StatelessWidget {
  final FilterCriteria criteria;
  final String category;
  final VoidCallback onOpenFilter;
  final ValueChanged<FilterCriteria> onCriteriaChanged;

  const ActiveFilterBar({
    super.key,
    required this.criteria,
    required this.category,
    required this.onOpenFilter,
    required this.onCriteriaChanged,
  });

  @override
  Widget build(BuildContext context) {
    final activeCount = criteria.activeCount;
    final primaryColor = BuddyTheme.primaryColor;

    return StreamBuilder<List<SavedSearch>>(
      stream: SavedSearchService().getSavedSearchesStream(category: category),
      builder: (context, snapshot) {
        final savedSearches = snapshot.data ?? [];

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              // Main Filter Button with badge
              InkWell(
                onTap: onOpenFilter,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        activeCount > 0
                            ? primaryColor
                            : Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: activeCount > 0 ? primaryColor : Colors.white24,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 16,
                        color:
                            activeCount > 0 ? Colors.white : Colors.grey[300],
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Filters',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color:
                              activeCount > 0 ? Colors.white : Colors.grey[300],
                        ),
                      ),
                      if (activeCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$activeCount',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Saved Searches chips (if any)
              if (savedSearches.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(height: 18, width: 1, color: Colors.white24),
                const SizedBox(width: 8),
                ...savedSearches.map((s) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InputChip(
                      avatar: const Icon(
                        Icons.bookmark_rounded,
                        size: 14,
                        color: Colors.amber,
                      ),
                      label: Text(s.title),
                      labelStyle: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                      ),
                      backgroundColor: const Color(0xFF23262F),
                      onPressed: () => onCriteriaChanged(s.criteria),
                      onDeleted:
                          () => SavedSearchService().deleteSavedSearch(s.id),
                      deleteIconColor: Colors.grey,
                    ),
                  );
                }),
              ],

              // Active filter chips
              if (criteria.location.isNotEmpty &&
                  criteria.location != 'All Cities') ...[
                const SizedBox(width: 6),
                _buildActiveChip(
                  label: criteria.location,
                  onDelete:
                      () => onCriteriaChanged(
                        criteria.copyWith(location: 'All Cities'),
                      ),
                ),
              ],
              if (criteria.minBudget > 0 || criteria.maxBudget < 50000) ...[
                const SizedBox(width: 6),
                _buildActiveChip(
                  label:
                      '₹${criteria.minBudget.toInt()} - ${criteria.maxBudget >= 50000 ? '50k+' : '₹${criteria.maxBudget.toInt()}'}',
                  onDelete:
                      () => onCriteriaChanged(
                        criteria.copyWith(minBudget: 0, maxBudget: 50000),
                      ),
                ),
              ],
              if (criteria.genderPreference != 'All') ...[
                const SizedBox(width: 6),
                _buildActiveChip(
                  label: criteria.genderPreference,
                  onDelete:
                      () => onCriteriaChanged(
                        criteria.copyWith(genderPreference: 'All'),
                      ),
                ),
              ],
              if (criteria.moveInDate != null) ...[
                const SizedBox(width: 6),
                _buildActiveChip(
                  label:
                      'From ${criteria.moveInDate!.day}/${criteria.moveInDate!.month}',
                  onDelete:
                      () => onCriteriaChanged(
                        criteria.copyWith(moveInDate: null),
                      ),
                ),
              ],
              ...criteria.amenities.map(
                (a) => Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _buildActiveChip(
                    label: a,
                    onDelete: () {
                      final updated = List<String>.from(criteria.amenities)
                        ..remove(a);
                      onCriteriaChanged(criteria.copyWith(amenities: updated));
                    },
                  ),
                ),
              ),
              ...criteria.lifestyleTags.map(
                (tag) => Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _buildActiveChip(
                    label: tag,
                    onDelete: () {
                      final updated = List<String>.from(criteria.lifestyleTags)
                        ..remove(tag);
                      onCriteriaChanged(
                        criteria.copyWith(lifestyleTags: updated),
                      );
                    },
                  ),
                ),
              ),

              // Clear all button if any active filter
              if (criteria.isActive) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => onCriteriaChanged(FilterCriteria.empty),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(40, 28),
                  ),
                  child: const Text(
                    'Clear All',
                    style: TextStyle(fontSize: 11, color: Colors.redAccent),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildActiveChip({
    required String label,
    required VoidCallback onDelete,
  }) {
    return Chip(
      label: Text(label),
      labelStyle: const TextStyle(fontSize: 11, color: Colors.white70),
      backgroundColor: const Color(0xFF282C37),
      deleteIcon: const Icon(Icons.close_rounded, size: 14, color: Colors.grey),
      onDeleted: onDelete,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      side: BorderSide.none,
    );
  }
}
