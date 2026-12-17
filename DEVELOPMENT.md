# Developer Guide & Engineering Guidelines - Livora

Welcome to the Livora development guide. This document provides engineering guidelines, architectural standards, workflow conventions, and step-by-step developer guides for extending the platform.

---

## 1. Coding Standards & Best Practices

### Flutter / Dart Standards
- **Strong Typing**: Avoid using `dynamic` wherever possible. Specify exact types for function parameters and return values.
- **Null Safety**: Rely on Dart's sound null safety. Use nullable types (`Type?`) explicitly and prefer safe navigation (`?.`) or default fallbacks (`??`) over null assertion operators (`!`).
- **Const Constructors**: Use `const` constructors for immutable widgets to optimize Flutter build tree re-renders.
- **Linting Rules**: Enforce standard linting via `flutter_lints` (configured in `analysis_options.yaml`). Do not commit code that introduces analysis warnings or errors.
- **No Direct Thread Blocking**: Never perform blocking I/O calls on the Flutter main UI looper. Always execute heavy operations using `async`/`await` or background `Isolate` workers.

### Cloud Functions / Node.js Standards
- **Node.js Runtime**: Target Node.js 22 runtime for Firebase Cloud Functions v2.
- **Async / Await**: Always return promises or use `async`/`await` in Cloud Functions triggers to prevent unhandled rejection timeouts.
- **Strict Error Handling**: Wrap Cloud Function bodies in `try-catch` blocks, outputting structured logs via `firebase-functions/logger`.
- **Security Check First**: Always validate `request.auth` in callable functions before processing parameters.

---

## 2. Naming & Directory Conventions

### Directory Naming
- Use lowercase `snake_case` for all folder and file names across Flutter and Node.js (`lib/screens/details/property_details.dart`, `functions/payment_service.js`).

### File Naming
- **Widgets & Screens**: `<name>_screen.dart` or `<name>_page.dart` (e.g., `chat_screen.dart`, `home_page.dart`).
- **Services**: `<name>_service.dart` (e.g., `membership_service.dart`).
- **Models**: `<name>_model.dart` or concise noun (e.g., `user.dart`, `listing_model.dart`).
- **Cloud Functions**: `<module_name>.js` (e.g., `report_handler.js`).

### Class & Method Naming
- **Classes / Enums**: `PascalCase` (e.g., `OptimizedChatService`, `ListingType`).
- **Variables / Functions**: `camelCase` (e.g., `sendChatNotification`, `currentUser`).
- **Constants**: `lowerCamelCase` or `UPPER_SNAKE_CASE` for global values (e.g., `kMaxListingPhotos`).

---

## 3. Git Workflow & Branch Strategy

### Branch Strategy
- `main`: Production branch. Must always build cleanly and pass all automated tests.
- `development`: Active integration branch for feature branches.
- `feature/<feature-name>`: Feature development branches (e.g., `feature/map-clustering`).
- `fix/<bug-description>`: Bug fix branches (e.g., `fix/razorpay-webhook-timeout`).

### Commit Message Format
We follow Conventional Commits specification:
```
<type>(<scope>): <short summary>

[optional body]
```
**Types**: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`.
**Examples**:
- `feat(chat): add image message preview in RTDB stream`
- `fix(payment): update Razorpay webhook HMAC verification logic`
- `docs(api): document rate limiting endpoints`

### Pull Request Checklist
Before submitting a PR for review:
1. [ ] Code compiles without warnings (`flutter analyze`).
2. [ ] Backend functions pass linting (`cd functions && npm run lint`).
3. [ ] All unit and widget tests pass (`flutter test`).
4. [ ] Documentation updated in `docs/` if modifying APIs, Firestore rules, or environment variables.
5. [ ] No hardcoded API keys or secrets committed.

---

## 4. How-To Guides

### Guide 1: How to Add a New Screen
1. Create screen file in `lib/screens/<domain>/<screen_name>.dart`.
2. Inherit from `StatefulWidget` or `StatelessWidget`.
3. Wrap main layout in `Scaffold` and use `const` widgets where possible.
4. Register the route in `lib/config/routes.dart` or app router in `lib/main.dart`:
   ```dart
   '/my-new-screen': (context) => const MyNewScreen(),
   ```
5. Add navigation link from parent screen using `Navigator.pushNamed(context, '/my-new-screen')`.

### Guide 2: How to Add a New Backend API (Cloud Function)
1. Open or create module file in `functions/` (e.g., `functions/my_feature.js`).
2. Define export using `onCall` from `firebase-functions/v2/https`:
   ```javascript
   const { onCall } = require("firebase-functions/v2/https");
   const logger = require("firebase-functions/logger");

   exports.myFunction = onCall({ maxInstances: 5 }, async (request) => {
     if (!request.auth) throw new Error("Authentication required");
     const { data } = request;
     logger.info("Executing myFunction for user", request.auth.uid);
     return { success: true };
   });
   ```
3. Export the function in `functions/index.js`:
   ```javascript
   const myFeature = require('./my_feature');
   exports.myFunction = myFeature.myFunction;
   ```
4. Call function from Flutter client using `cloud_functions` package:
   ```dart
   final result = await FirebaseFunctions.instance
       .httpsCallable('myFunction')
       .call({'key': 'value'});
   ```

### Guide 3: How to Add a New Firestore Collection
1. Define security rules in `firestore.rules`:
   ```firestore
   match /my_new_collection/{docId} {
     allow read: if isAuthenticated();
     allow write: if isOwner(request.auth.uid);
   }
   ```
2. If multi-field filtering is required, add composite indexes to `firestore.indexes.json`.
3. Create model class in `lib/models/my_model.dart` with `toMap()` and `fromMap()` methods.
4. Add collection operations in corresponding service singleton under `lib/services/`.

---

## 5. Debugging Tips & Common Pitfalls

- **FCM Notifications Not Arriving**: Ensure `google-services.json` (Android) and `GoogleService-Info.plist` (iOS) are properly installed. Check Firebase Console FCM logs and verify receiver's `fcmToken` is updated in `/users/{uid}`.
- **Firestore Permission Denied Errors**: Verify authentication status (`request.auth != null`) and compare query fields against exact rules in `firestore.rules`.
- **Razorpay Signature Mismatch**: Ensure `RAZORPAY_KEY_SECRET` in Cloud Function environment matches the active Razorpay Dashboard secret key.
