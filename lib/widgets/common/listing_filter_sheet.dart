import 'package:flutter/material.dart';
import 'package:buddy/config/theme.dart';

/// Common filter bottom sheet for listings (rooms, flatmates, hostels).
void showListingFilterBottomSheet({
  required BuildContext context,
  required String title,
  required List<String> options,
  required String currentValue,
  required ValueChanged<String> onChanged,
  required Color cardColor,
  required Color labelColor,
  Color? borderColor,
}) {
  final effectiveBorderColor = borderColor ?? Colors.white12;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder:
        (context) => Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: effectiveBorderColor),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      'Select $title',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: labelColor),
                    ),
                  ],
                ),
              ),
              ...options.map(
                (option) => ListTile(
                  title: Text(
                    option,
                    style: TextStyle(
                      color: labelColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing:
                      currentValue == option
                          ? Icon(
                            Icons.check_rounded,
                            color: BuddyTheme.primaryColor,
                          )
                          : null,
                  onTap: () {
                    onChanged(option);
                    Navigator.pop(context);
                  },
                ),
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom + 20),
            ],
          ),
        ),
  );
}
