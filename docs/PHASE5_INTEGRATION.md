# Phase 5 Integration Guide

Quick guide to integrate validation, rate limiting, and reporting into your existing Flutter app.

---

## 1. Add Report Button to Listing Detail Pages

### Files to Modify
- `lib/screens/details/property_details.dart`
- `lib/screens/details/hostelpg_details.dart`
- `lib/screens/details/service_details.dart`
- `lib/screens/details/flatmate_details.dart`

### Add Import
```dart
import 'package:livora/widgets/report_dialog.dart';
```

### Add Report Button (in AppBar or action menu)

**Option A: In AppBar actions**
```dart
appBar: AppBar(
  title: Text('Listing Details'),
  actions: [
    IconButton(
      icon: Icon(Icons.flag_outlined),
      tooltip: 'Report this listing',
      onPressed: () {
        showReportDialog(context, 'listing', widget.listingId);
      },
    ),
  ],
),
```

**Option B: In overflow menu**
```dart
PopupMenuButton(
  itemBuilder: (context) => [
    PopupMenuItem(
      child: ListTile(
        leading: Icon(Icons.flag),
        title: Text('Report'),
        onTap: () {
          Navigator.pop(context);
          showReportDialog(context, 'listing', widget.listingId);
        },
      ),
    ),
  ],
)
```

---

## 2. Add Validation to Listing Forms

### Files to Modify
- `lib/screens/listings/need_room_page.dart`
- `lib/screens/listings/hostel_pg_page.dart`
- `lib/screens/listings/service_page.dart`
- `lib/screens/listings/need_flatmate_page.dart`

### Add Import
```dart
import 'package:livora/utils/validation_helper.dart';
```

### Replace Existing Validators

**Title Field:**
```dart
TextFormField(
  controller: titleController,
  decoration: InputDecoration(
    labelText: 'Title *',
    hintText: 'Enter listing title (5-100 characters)',
  ),
  validator: ValidationHelper.validateTitle,  // Add this
  maxLength: 100,
),
```

**Price/Rent Field:**
```dart
TextFormField(
  controller: priceController,
  decoration: InputDecoration(
    labelText: 'Price *',
    hintText: 'Enter price (₹100 - ₹1,000,000)',
  ),
  keyboardType: TextInputType.number,
  validator: ValidationHelper.validatePrice,  // Add this
),
```

**Description Field:**
```dart
TextFormField(
  controller: descriptionController,
  decoration: InputDecoration(
    labelText: 'Description *',
    hintText: 'Describe your listing (20-2000 characters)',
  ),
  validator: ValidationHelper.validateDescription,  // Add this
  maxLines: 5,
  maxLength: 2000,
),
```

**Phone Field (if exists):**
```dart
TextFormField(
  controller: phoneController,
  decoration: InputDecoration(
    labelText: 'Phone',
    hintText: '10-digit mobile number',
  ),
  keyboardType: TextInputType.phone,
  validator: ValidationHelper.validatePhone,  // Add this
),
```

---

## 3. Add Rate Limiting to Listing Submission

### Files to Modify
- Same listing form files as above

### Add Imports
```dart
import 'package:livora/services/rate_limit_service.dart';
```

### Add Rate Limit Check Before Submission

Find your submit/save button's `onPressed` handler and add this:

```dart
Future<void> _submitListing() async {
  // Validate form first
  if (!_formKey.currentState!.validate()) {
    return;
  }

  // Check rate limit
  final rateLimitService = RateLimitService();
  try {
    final result = await rateLimitService.checkRateLimit('listings');
    
    if (!result.allowed) {
      // Show error dialog
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Limit Reached'),
          content: Text(rateLimitService.getRateLimitMessage(
            'listings',
            result.resetAt,
          )),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('OK'),
            ),
          ],
        ),
      );
      return;  // Don't proceed
    }

    // Show remaining quota (optional)
    print('Remaining listings today: ${result.remaining}');

  } catch (e) {
    print('Rate limit check error: $e');
    // Continue anyway - fail open
  }

  // Proceed with normal listing creation
  await _createListing();
}
```

---

## 4. Optional: Display Quota to Users

Add this widget to show remaining quota:

```dart
FutureBuilder<RateLimitStatus>(
  future: RateLimitService().getRateLimitStatus('listings'),
  builder: (context, snapshot) {
    if (snapshot.hasData && snapshot.data!.remaining >= 0) {
      final status = snapshot.data!;
      return Padding(
        padding: EdgeInsets.all(8),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 16),
            SizedBox(width: 8),
            Text(
              'You can create ${status.remaining} more listing(s) today',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }
    return SizedBox.shrink();
  },
)
```

---

## 5. Quick Test Checklist

After making these changes:

- [ ] Title <5 chars → Shows validation error ✓
- [ ] Price <₹100 → Shows validation error ✓
- [ ] Description <20 chars → Shows validation error ✓  
- [ ] Create 6 listings quickly → 6th blocked ✓
- [ ] Report button visible on listing details ✓
- [ ] Report dialog works ✓

---

## 6. Example: Complete Integration for need_room_page.dart

Here's a complete example showing all changes in one file:

```dart
// At top of file
import 'package:livora/utils/validation_helper.dart';
import 'package:livora/services/rate_limit_service.dart';

// In form fields
TextFormField(
  validator: ValidationHelper.validateTitle,
  decoration: InputDecoration(labelText: 'Title'),
  maxLength: 100,
),

TextFormField(
  validator: ValidationHelper.validatePrice,
  decoration: InputDecoration(labelText: 'Rent'),
  keyboardType: TextInputType.number,
),

TextFormField(
  validator: ValidationHelper.validateDescription,
  decoration: Input Decoration(labelText: 'Description'),
  maxLines: 5,
  maxLength: 2000,
),

// In submit button
ElevatedButton(
  onPressed: () async {
    if (!_formKey.currentState!.validate()) return;
    
    // Rate limit check
    final result = await RateLimitService().checkRateLimit('listings');
    if (!result.allowed) {
      showDialog(/* error dialog */);
      return;
    }
    
    // Create listing
    await _createListing();
  },
  child: Text('Submit'),
)
```

---

## Need Help?

If you encounter any issues:
1. Check imports are correct
2. Verify `flutter pub get` was run
3. Check Firebase Console logs for errors
4. Test with Firebase Emulators first (optional)

**Estimated Time**: 30-60 minutes for all integrations
