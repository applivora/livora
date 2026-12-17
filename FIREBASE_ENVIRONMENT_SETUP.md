# Firebase Environment Separation Guide

## Overview
Currently, Livora uses a single Firebase project (`application-livora`) for both development and production. This creates critical risk - a developer testing code could accidentally delete production user data.

**Status:** 🔴 **CRITICAL BLOCKER - Must be fixed before launch**

---

## Setup Instructions

### Step 1: Create Development Project (Firebase Console)

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add project"
3. Project name: `livora-dev`
4. Enable Google Analytics (optional for dev)
5. Create project

###Step 2: Setup Development Project

#### 2.1 Enable Authentication
- Navigate to Authentication → Sign-in method
- Enable same providers as production:
  - Email/Password
  - Phone
  - Google Sign-in

#### 2.2 Create Firestore Database
- Navigate to Firestore Database
- Create database in **test mode** initially
- Location: Same as production (asia-south1 recommended for India)
- Upload security rules from `firestore.rules`

#### 2.3 Create Realtime Database
- Navigate to Realtime Database
- Create database
- Upload rules from `database.rules.json`

#### 2.4 Enable Cloud Storage
- Navigate to Storage
- Get Started
- Upload security rules if any

#### 2.5 Setup Cloud Functions
- Navigate to Functions
- Enable Cloud Functions API
- Same configuration as production

### Step 3: Download Configuration Files

#### For Android (`livora-dev`):
1. Navigate to Project Settings → General
2. Add Android app (if not exists)
3. Package name: Same as production
4. Download `google-services.json`
5. Save as `android/app/src/dev/google-services.json`

#### For iOS (`livora-dev`):
1. Add iOS app (if not exists)
2. Bundle ID: Same as production
3. Download `GoogleService-Info.plist`
4. Save as `ios/dev/GoogleService-Info.plist`

### Step 4: Update Firebase CLI Configuration

Update `.firebaserc`:

```json
{
  "projects": {
    "default": "application-livora",
    "production": "application-livora",
    "dev": "livora-dev"
  }
}
```

### Step 5: Create Product Flavors (Flutter)

#### 5.1 Update `android/app/build.gradle`:

```gradle
android {
    ...
    flavorDimensions "environment"
    productFlavors {
        dev {
            dimension "environment"
            applicationIdSuffix ".dev"
            versionNameSuffix "-dev"
        }
        prod {
            dimension "environment"
        }
    }
}
```

#### 5.2 Create folder structure:
```
android/app/src/
  ├── dev/
  │   └── google-services.json  (dev project config)
  └── prod/
      └── google-services.json  (prod project config)
```

### Step 6: Environment-Specific Deployment

#### Deploy to Development:
```bash
# Select dev project
firebase use dev

# Deploy functions
cd functions
npm run deploy

# Deploy Firestore rules
firebase deploy --only firestore:rules

# Deploy Realtime Database rules
firebase deploy --only database
```

#### Deploy to Production:
```bash
# Select production project
firebase use production

# Deploy functions
cd functions
npm run deploy

# Deploy all rules
firebase deploy --only firestore:rules,database
```

### Step 7: Run App with Flavors

#### Development:
```bash
flutter run --flavor dev -t lib/main_dev.dart
```

#### Production:
```bash
flutter run --flavor prod -t lib/main.dart
```

---

## Best Practices

### Development Workflow
1. **Always use dev project for testing**
   ```bash
   firebase use dev
   ```

2. **Review changes before production deployment**
   ```bash
   firebase use production
   git diff functions/  # Review function changes
   firebase deploy --only functions
   ```

3. **Use Cloud Functions config for secrets**
   ```bash
   # Set dev secrets
   firebase use dev
   firebase functions:secrets:set RAZORPAY_KEY_ID

   # Set production secrets separately
   firebase use production
   firebase functions:secrets:set RAZORPAY_KEY_ID
   ```

### Safety Checklist Before Production Deploy

- [ ] Verify `firebase use production` output shows correct project
- [ ] Test changes in dev environment first
- [ ] Review function code for hardcoded collection names
- [ ] Check for `console.log` with sensitive data
- [ ] Verify security rules don't have `allow read, write: if true;`
- [ ] Backup Firestore data before major changes

---

## Status

**Estimated Setup Time:** 2-3 hours  
**Priority:** 🔴 CRITICAL (before any production launch)  
**Complexity:** Medium (manual Firebase Console work required)  
**Risk if skipped:** **CRITICAL** - Production data loss is inevitable eventually
