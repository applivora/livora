# Livora redesign plan

Status: proposal, nothing here is implemented yet.
Audience: the model or developer implementing it, one phase per session.
Basis: a read of the code on 23 Dec 2026. No usability testing or live-device review was done, so validate visual details on a phone.

**How to use this file.** Work one phase at a time, in order. Read "Rules for the implementer", then the phase, then the spec sections it links to. Finish the acceptance list before starting the next phase.

---

## 1. Product direction

**Livora today** is a classifieds app: search, contact, leave. Once someone finds a room there is no reason to open it again.

**Livora after this plan** covers three stages of moving to a new city:

| Stage | User's question | What Livora offers |
|---|---|---|
| Find | "Where do I live, and with whom?" | Rooms, PGs, flatmates, Vibe Match |
| Move | "What do I need to sort out?" | Move-in checklist, furniture rental, cleaning, agreement reminders |
| Live | "How do I keep life easy?" | House help, mess/tiffin, laundry, rent and bill splitting |

One-line promise: **"Find your place. Find your people. Live easy."**

### Launch cities
Tier 1: **Mumbai, Delhi NCR, Bengaluru, Hyderabad, Chennai, Kolkata, Pune, Ahmedabad.**

- Put them in `lib/config/launch_cities.dart` with an ID, display name, centre point and aliases, for example Bengaluru/Bangalore, Delhi NCR/Delhi/Gurugram/Gurgaon/Noida/Ghaziabad/Faridabad, Mumbai/Navi Mumbai/Thane.
- One tested function, `cityIdFor(address, lat, lng)`: alias match first, then nearest centre within 60 km, otherwise `other`.
- Save `cityId` on onboarding preferences and on every new listing. Do not filter by `cityId` alone until old listings have one.
- Launch cities get priority in pickers and content. People elsewhere can still search and post.

### Who it is for

| | Student | Corporate bachelor | Lister |
|---|---|---|---|
| Situation | First time away from home, parents involved, tight budget | Relocating with little time, some budget | Has a bed to fill, wants few but genuine enquiries |
| Worries | Food, safety, curfew, ragging or bad roommates | Commute, broker fees, chores, deposit | Time-wasters, complicated forms |
| Wins with | Mess and PG info, flatmate match, bill splitting | Move-in date search, house help, furniture on rent | A form that takes about two minutes |
| Living tab leads with | Tiffin, laundry, library, split bills | House help, furniture rental, cleaning | Not shown first |

---

## 2. UX critique: 5 / 10

The scope and visual ambition are good. It loses marks because it asks for a lot before giving anything back, looks like several apps joined together, and in places the interface promises things that do not work.

| Area | Score | Why |
|---|---|---|
| Visual polish of Home | 7 | Greeting header, floating tab bar and category grid feel modern |
| Navigation | 5 | PGs and Services have no tab. "+" exists only on Home. Living needs have no place |
| Onboarding | 3 | Four slides of claims, asks nothing, personalises nothing, returns after every logout |
| Listing forms | 4 | Clear step layout, but 8 steps for a room, duplicated questions, and data that is thrown away |
| Flatmate discovery | 4 | A list of cards with no reason to choose one person over another |
| Consistency | 4 | About 99 hard-coded colours, 20+ font sizes, 19 corner radii |
| Accessibility | 4 | Main button and secondary text fail WCAG AA contrast, few semantic labels |
| Trust | 3 | The verified badge does not verify anything (B1) |
| Retention | 2 | No reason to return after finding a room |

### What is worth keeping
- The Home greeting, the frosted tab bar and the category cards.
- The one-topic-per-step form pattern. The number of steps is the problem.
- Saved searches, the active filter bar, map search.
- Lottie illustrations in `assets/animations/`.

### Bugs found that hurt the experience

| ID | Problem | Where |
|---|---|---|
| B1 | **Fake verification.** Uploading any image sets `idVerified: true` at once. The badge also lights up for anyone with a phone number saved. The ID document URL is stored on the user document, which every signed-in user can read | `verification_service.dart` `submitIdVerification`, `isVerified`, `firestore.rules` `/users` |
| B2 | Owners can set `visibility: true` on their own listing from the client, which skips payment. The free-listing and "make active" code relies on this | `firestore.rules` `/listings`, `my_listings.dart:1136`, `free_listing_service.dart` |
| B3 | Filtering by "Male" also returns "Female", because `"female".contains("male")` is true. "Mixed" rooms are hidden from both | `need_room_page.dart` ~150, `need_flatmate_page.dart` ~125 |
| B4 | Maximum budget is required in the flatmate form, then never saved | `room_request_form.dart` ~459 |
| B5 | Flatmate requests save `latitude: null` even though a location was picked, so they cannot appear in radius search | same |
| B6 | The form saves `profilePhoto`. The detail page and the web card read `profilePhotoUrl`, so photos never appear there | `flatmate_details.dart:107`, `need_flatmate_page.dart:560`, `my_listings.dart:185` |
| B7 | Lifestyle filter reads `lifestyle`/`habits`, which no form writes, so using it returns nothing | `need_flatmate_page.dart` ~139 |
| B8 | Pull-to-refresh only waits two seconds | `need_flatmate_page.dart:190`, `hostel_pg_page.dart:194` |
| B9 | Home forces a dark theme while pushed pages follow the system, so light-mode phones flip between dark and light | `home_page.dart:2020` |
| B10 | Splash waits up to 10 s for promo banners that are not used on the next screen | `splash_screen_wrapper.dart` |
| B11 | Missing values are replaced with invented ones: rent ₹100, "Address Not Provided", every service priced ₹100 | all four forms |
| B12 | PG "minimum stay: 1 month" and room "pets: not allowed" are hard-coded, never asked | `list_hostel_form.dart:101`, `list_room_form.dart` `_petsPolicy` |
| B13 | Amenity names differ between forms and filters ("AC" vs "Air Conditioner", "CCTV" vs "CCTV Security"), so filters miss listings | forms, `advanced_filter_bottom_sheet.dart` |
| B15 | Express Hunt and Prime Seeker are sold as "Unlimited Chat", but after 10 messages in one visit the chat asks everyone without Precision Pro to upgrade | `chat_screen.dart` `_checkCanSendMessage` |
| B14 | `firebase_analytics` is a dependency but no event is ever logged, so drop-off cannot be measured | whole app |

---

## 3. Rules for the implementer

1. **One phase per branch and session.** Do not start the next phase uninvited.
2. **Do not change payment code** (`payment_service.dart`, `razorpay_*`, `functions/payment_service.js`) unless the phase says so. Forms must keep calling `PaymentService().initiatePayment(...)` with the same `planId`, `listingId` and `type`.
3. **Do not rename or delete Firestore fields on existing listings.** New forms may stop writing a field only if every reader copes with it missing.
4. **Never invent data.** If a value is missing, hide the row. No "N/A", no fallback prices.
5. **No new hard-coded colours, font sizes or radii** in files you touch. Use section 4 tokens.
6. **No new packages** unless listed in the phase. `lottie`, `google_fonts`, `animations` and `shared_preferences` are already installed.
7. State management stays `setState` plus service singletons. Do not introduce a framework.
8. Files over 600 lines that you rewrite should be split into widgets in their own folder.
9. **Ask before deploying** rules, indexes or functions. Test rules in the emulator first (Java 21 is needed; Android Studio's bundled `jbr` works).
10. `list_hostel_form.dart` contains bytes that make `grep` treat it as binary. Use `grep -a`.
11. `test/widget_test.dart` is Flutter's counter template and already fails. Replace it in Phase 1.
12. Each phase ends with: `dart analyze` shows no errors, new unit tests pass, and a list of what still needs checking on a phone.

---

## 4. Design system

New file `lib/config/livora_tokens.dart` as a `ThemeExtension<LivoraTokens>`, registered in both themes. Read it with `context.tokens`.

### Colour
Ship dark first. All pairs below were calculated and meet WCAG AA (4.5:1) for normal text.

| Token | Dark | Light | Use |
|---|---|---|---|
| `bg` | `#121317` | `#F6F7F9` | Page |
| `surface` | `#1C1E24` | `#FFFFFF` | Cards, sheets |
| `textPrimary` | `#F4F5F7` | `#14161B` | |
| `textSecondary` | `#A9AFBC` | `#5B6472` | |
| `primaryFill` | `#2563D9` | `#2563D9` | Filled buttons with white text (5.4:1) |
| `primaryText` | `#7FB0FF` | `#2563D9` | Links, selected labels |
| `vibe` | `#FF9A7B` | `#B5431F` | Vibe Match only, so it stays recognisable |
| `success` | `#5DD39E` | `#1B7F4F` | |
| `danger` | `#FF8A80` | `#C0342B` | |

The current brand blue `#3D82F2` gives only 3.7:1 with white text. Keep it for logos, icons and large graphics, not behind body-size text. A solid `#FF9A7B` button takes dark text (`#14161B`), not white.

### Type, spacing, shape, motion
- **Type:** 28/700 display, 22/700 title, 17/600 heading, 15/400 body, 13/500 caption. Nothing below 12. Must survive 1.3× system text size without clipping.
- **Spacing:** existing 4/8/12/16/24/32 scale.
- **Radius:** 12 inputs and chips, 16 cards, 24 sheets, full for pills.
- **Touch targets:** at least 48×48.
- **Motion:** 150 ms for taps, 250 ms for page changes, one celebratory moment per flow. If `MediaQuery.disableAnimations` is true, use fades only and do not loop Lottie.
- **Haptics:** `selectionClick` on choosing an option, `mediumImpact` on completing a flow.

### Shared components (`lib/widgets/livora/`)

| Component | Purpose |
|---|---|
| `LvButton` | Primary, secondary and text. Has a loading state and blocks double taps |
| `LvOptionCard` | Emoji + label + optional helper. Single or multi select. Selected state uses border **and** tick, never colour alone |
| `LvChipGroup` | Amenities, rules, areas |
| `LvStepScaffold` | Back, progress bar, title, body, sticky bottom button. Used by onboarding, Vibe Check and all forms |
| `LvMoneyField` | ₹ prefix, Indian digit grouping, number keyboard |
| `LvEmptyState` | Emoji, one sentence, one action |
| `LvSkeleton` | Loading placeholder built on `shimmer` |

---

## 5. Navigation

| Position | Tab | Contents |
|---|---|---|
| 1 | Home | Personalised feed |
| 2 | Explore | Segments: Rooms, PGs & Hostels, Services. Shared search, filters and map |
| Centre | ＋ | Post something. Visible on every tab |
| 3 | Flatmates | Vibe Match and people |
| 4 | Living | Services for after the move |

Profile opens from the avatar on Home, and Messages stays in the button beside it.

Implementation notes:
- Replace magic tab numbers with `enum HomeTab { home, explore, flatmates, living }`. `onTabChange` is called with 1, 2 and 3 in at least nine places in `home_page.dart`. Index 3 currently means Profile and must become a pushed route.
- `ProfilePage` has a `WillPopScope` that jumps to `/home`. Remove it once Profile is a pushed page.
- Use an `IndexedStack` so tabs keep their scroll position.

### Home, top to bottom
1. Greeting, messages, avatar (unchanged).
2. Search bar: "Search area, college or office".
3. **One "next step" card**, the first that applies: finish setup → take the Vibe Check → complete the move-in checklist → nothing.
4. Rooms or PGs that match the saved area and budget.
5. "People you'd get along with": top 5 Vibe Matches.
6. Four category cards.
7. Saved searches.
8. Native ad for free users. Promo banner moves here from the top.

---

## 6. Onboarding

**Principle:** ask first, log in second. Every question must visibly change what the user sees next. Under a minute for seekers.

The four carousel slides are removed. The Lottie files are reused on the welcome and transition screens.

| # | Screen | Content | Notes |
|---|---|---|---|
| 1 | Welcome | "Find your place. Find your people. Live easy." Button: **Let's go**. Link: "I already have an account" | Lottie `Room.json` |
| 2 | "What brings you here?" | 🛏️ I need a room · 🧑‍🤝‍🧑 I need a flatmate · 🏠 I have a room to fill · 🏢 I run a PG or service | Pick one. Choices 3 and 4 skip to screen 5 |
| 3 | "What's your day like?" | 🎓 Studying · 💼 Working · 🚀 Bit of both | Sets the persona |
| 4 | "Where and how much?" | City chips for the eight launch cities plus "Somewhere else", then area, college or office (existing `LocationAutocompleteField`), monthly budget range, move-in chips: Right now / This month / Next month / Just looking | All three can be skipped |
| 5 | "Save your setup" | Summary such as "Room near Kothrud, ₹6–10k, this month", then Google and Phone sign-in | The summary is the reason to sign up |
| 6 | "What should we call you?" | Name. Prefilled from Google. Phone number is **not** asked | Phone is asked only when posting a listing |
| 7 | "Want better flatmates?" | Starts the Vibe Check. "Maybe later" is equally visible | Seekers only |

After screen 7, seekers land on Home and listers land directly in the right form.

### Behaviour
- Save answers after each screen to SharedPreferences key `onboarding_draft_v1`, so closing the app does not lose them.
- After sign-in, write them to `users/{uid}.prefs` and delete the draft.
- Set `onboarding_seen_v1` when screen 5 is reached. Logged-out users who have it go straight to sign-in, not through onboarding again.
- **Existing users** never see onboarding. They get the "finish setup" card on Home.
- A user document is created in three places: Google web, Google mobile (both in `authentication_options.dart`) and `phone_verification.dart`. Move this into one `UserRepository.createUserDoc()` that also merges the draft.
- `SplashScreenWrapper` sends signed-in users without a user document to phone verification, including Google users. Send them to screen 6 instead.
- Remove the banner fetch from the splash (B10). Leave as soon as the user document check finishes. If it fails, show a retry, not an endless splash.
- Ask for notification permission after the first message or saved search, not at launch. `NotificationPermissionHandler` wraps the whole app today.
- The web keeps `LivoraLandingPage`, then joins at screen 2.

### Data
```
users/{uid}.prefs = {
  goal: 'room' | 'flatmate' | 'list_room' | 'business',
  persona: 'student' | 'working' | 'both',
  area: { label, cityId, lat, lng },
  budgetMin: int, budgetMax: int,
  moveIn: 'now' | 'this_month' | 'next_month' | 'browsing',
  updatedAt: Timestamp
}
```
`/users` is readable by every signed-in user. Budget and area are what flatmate posts already show, but the sign-up copy should say "used to personalise your feed and matches".

---

## 7. Vibe Check and Vibe Match

Ten multiple-choice questions, one per screen. Tapping an answer moves on automatically after 250 ms, and Back always works. Progress is shown as ten dots that fill in. Halfway line: "Halfway there. Your future flatmate says thanks 🙏".

Answers are ordered 0 to 3 along a scale, so distance between two answers means something. **Do not reorder options.**

| Key | Weight | Question | 0 | 1 | 2 | 3 |
|---|---|---|---|---|---|---|
| `sleep` | 3 | It's 11:30 pm. You are… | 😴 Asleep already | 🥱 Winding down | 🎬 One more episode | 🦉 Just getting started |
| `clean` | 3 | Dishes in the sink? | ✨ Washed right away | 🧽 Before bed | 📅 Tomorrow, promise | 🏔️ It's a sculpture now |
| `guests` | 2 | Friends coming over? | 🚪 Rarely, I like my peace | 📱 Tell me first | 🍕 Weekends are fine | 🎉 Door's always open |
| `noise` | 2 | The perfect flat sounds like… | 🤫 A library | 🎧 Headphones on | 🎶 Music in the background | 🔊 Speakers up |
| `kitchen` | 2 | Kitchen rules? | 🥦 Pure veg kitchen, please | 🌱 I'm veg, you do you | 🍳 I eat everything, sometimes | 🍗 Non-veg is daily life |
| `smoke` | 3 | Smoking at home? | 🚭 Not around me | 🌬️ Balcony is OK | 🚬 I smoke, only outside | 💨 I smoke at home |
| `drink` | 2 | Friday night drinks at home? | 🙅 Not at home | 🥤 You can, I won't | 🍻 Now and then | 🥂 That's the plan |
| `bills` | 2 | Splitting expenses? | 🧾 To the last rupee | 📊 Settle weekly | 🗓️ Settle monthly | 🤷 It evens out |
| `social` | 1 | Flatmates should be… | 👋 Polite neighbours | ☕ Chai-break friends | 🍿 Movie-night crew | 👯 Practically family |
| `conflict` | 1 | Something's bugging you. You… | 💬 Say it right away | 🕰️ Wait for a good moment | 📝 Drop a text | 🙈 Hope it goes away |

**Last screen: "Any deal-breakers?"** Pick up to two from the topics above, or none.

**Result card:** three tags with emoji and a playful title from the strongest answers, such as "🦉 Night Owl · ✨ Neat Freak · 🍕 Weekend Host". Shareable with `share_plus`. Use a one-time confetti or `success.json` here.

Never ask about religion, caste, home state, income or relationship status, and never use gender in the score. Gender stays an ordinary filter chosen by the user.

### Scoring
Pure Dart in `lib/services/vibe_match_service.dart`, no Firebase imports, so it can be unit tested.

```
common = questions both people answered
if common.length < 6: return null        // show "Not enough answers yet"
dealbreakers = mine ∪ theirs
for each q in common:
  sim = 1 - |a - b| / 3
  w   = weight[q] × (q in dealbreakers ? 2 : 1)
score = round(100 × Σ(w × sim) / Σw)
if any dealbreaker q has sim < 0.5: score = min(score, 49)
```
The score is the same whichever person is viewing.

| Test (answers in table order) | Expected |
|---|---|
| All 1s vs all 1s | 100 |
| All 0s vs all 3s | 0 |
| `1,1,1,1,1,1,1,1,1,1` vs `2,1,1,2,1,0,1,1,3,1` | 84 |
| All 1s vs all 1s except `smoke` = 3 | 90 |
| Same, with `smoke` a deal-breaker for either person | 49 |
| All 1s vs all 1s except `clean` = 2, `clean` a deal-breaker | 92 |
| Second person answered only 5 questions | null |
| Second person answered 6 questions, all 1s | 100 |

| Score | Label |
|---|---|
| 85–100 | ✨ Same wavelength |
| 70–84 | 😄 Great fit |
| 50–69 | 🙂 Could work |
| 0–49 | 🤔 Different vibes |

Always show **why**: two strongest agreements and the biggest difference, such as "You both sleep late · You both keep it tidy · Talk about: guests". The difference doubles as a suggested first chat message.

### Data and privacy
```
vibe_profiles/{uid} = { v: 1, answers: { sleep: 0..3, … }, dealbreakers: [..max 2], tags: [..], updatedAt }
```
Rules: any signed-in user can read; only the owner can write or delete; answer keys must come from the list with integers 0–3; at most two deal-breakers.

Because scoring happens on the phone, answers are technically readable by other members. The intro must say so plainly: "Other Livora members can see your vibe. You can edit or delete it any time." Add edit and delete to Profile. If private answers become a requirement, move scoring into a Cloud Function.

Also copy `tags` to `lifestyle` when posting a flatmate request, which makes the existing filter work (B7). Fetch profiles in `whereIn` batches of 10 and cache them for the session.

Users without a Vibe Check see "Take the 1-minute Vibe Check to see your match", never a fake percentage. The score must not be behind the paywall, since it is the reason to come back.

### Free first chats
Users without a plan or active listing can **start 3 new conversations per calendar month**.

- Opening Messages, reading and **replying are always free**. Today the whole Messages screen is locked, so a free user could never answer someone who paid to contact them.
- An existing conversation never counts again. A new one counts when its first message is sent, not when the chat is opened.
- Show the balance quietly before sending: "2 free chats left this month". When none remain, show `PremiumPlanPromptSheet` and keep the typed message.
- Calls still need a plan.
- Put the check in one `ChatAccessService`. Use it in `listing_bottom_action_bar.dart`, `chat_list_screen.dart`, `chat_screen.dart`, `profile_page.dart`, and the room, PG and service detail pages, which each do their own check today.
- Store `{ month: 'YYYY_MM', startedWith: [uid] }` in `users/{uid}/private/chat_quota`. This is a soft limit that a technical user could bypass. Move it to a Cloud Function if abuse appears.
- Remove the 10-message Precision Pro check (B15), which contradicts what the other plans promise.

### Users aged 16 and 17
The owner has chosen a minimum age of 16. Default safeguards:
- Flatmate posts by 16–17s do not show a phone number or exact age.
- Both people see a short safety note at the start of the chat: meet in public, bring a parent or friend, never pay before visiting.
- Ask for age before the Vibe Check. Do not log analytics events or show personalised ads for 16–17s.

**Legal check needed before launch.** India's DPDP Act treats everyone under 18 as a child. Commentary on the 2025 Rules says verifiable parental consent is needed before processing a child's data, and that tracking and targeted ads aimed at children are prohibited, with compliance due around mid-May 2027. That could cover the Vibe Check, chat and ads for this group. Get legal advice. If parental consent is not going to be built, the simple alternative is 18+. Keep the minimum in one constant, `kMinFlatmateAge`, so it can change in one place.

---

## 8. Listing forms

**Principle:** ask only what a seeker uses to decide. Everything else is optional and can be added after posting.

Common to all four forms:
- Built on `LvStepScaffold`. Errors appear under the field, not only as a snackbar.
- **Autosave** to SharedPreferences (`draft_<type>_v1`). Reopening offers "Continue where you left off?".
- **Preview before payment**, using the real card and detail layout.
- **Show the price on the first screen**: "Listing from ₹X", from the existing plan price source.
- Phone number is asked once, saved to the profile and prefilled after that.
- Title and description are generated and editable. Rules require both to be non-empty, title at most 200 characters.
- A map pin is required for rooms, PGs and services.
- Photos can come from camera or gallery, upload in parallel and can be retried.
- If payment fails, keep the draft and reuse the same `listingId`. Today each retry creates another hidden listing.
- Write the canonical amenity names from a new `lib/models/amenities.dart`, which maps old names (B13).

### 8.1 Room: 8 steps → 3 + plan

| Screen | Fields |
|---|---|
| 1. The place | Location and pin · Private or shared · Flat size · Photos (at least 2, "4+ gets more replies") |
| 2. The deal | Rent per person · Deposit (chips: none, 1, 2, 3 months or custom) · Available from (defaults to today) · For: men / women / anyone · Furnishing |
| 3. Nice to know (optional) | Amenity chips · House rule chips · People living there now · Preview |

| Current field | Decision |
|---|---|
| Title | Generate: "Private room in 2BHK, Kothrud" |
| Brokerage | Replace with a "No brokerage" switch, on by default. Show an amount only if off |
| Attached bathroom | Becomes an amenity chip. Keep writing `hasAttachedBathroom` |
| Current flatmates, max flatmates | One optional stepper for current flatmates. Drop the maximum |
| Gender composition + Looking for | One question. Write both fields, because `need_room_page.dart` filters on `genderComposition` |
| Occupation | Optional: students / working / anyone |
| Food, smoking, drinking, guests | Four dropdowns become optional house-rule chips |
| Pets | Remove. It was hard-coded and never displayed |
| Four compulsory photos including kitchen and building | Minimum 2, any angle |

### 8.2 Flatmate request: 5 steps → 2 + plan

| Screen | Fields |
|---|---|
| 1. What you want | Area · Budget range slider · Move-in · Private or shared. **All prefilled from onboarding** |
| 2. About you | Photo (optional, nudged) · Age · Gender · One-line bio with starters such as "I make great chai and…" · Vibe tags |

| Current field | Decision |
|---|---|
| Smoking, drinking, food | Remove. The Vibe Check covers them |
| Furnishing, room size, number of flatmates | Remove. They rarely decide a match |
| Preferred flatmate gender | Keep as men / women / anyone |
| Age | Keep, stored as a number, minimum **16** from `kMinFlatmateAge`. See the 16–17 safeguards in section 7 |
| Maximum budget, coordinates, photo | Save them properly (B4, B5, B6). Write both `profilePhoto` and `profilePhotoUrl` |

Keep writing `rent`, `price` and `budget` as the minimum budget so existing screens keep working. Add `budgetMin` and `budgetMax` as numbers.

### 8.3 PG / Hostel: 6 steps → 4 + plan

| Screen | Fields |
|---|---|
| 1. Basics | Name · Location and pin · For: men / women / anyone |
| 2. Rooms and price | **Price per sharing type**: single, double, triple, 4+. Each has a switch and a price |
| 3. What's included | Meals: none / veg / veg and non-veg · Amenity chips · Curfew time, if any · Notice period (optional) |
| 4. Photos and note | At least 3 photos · Optional note, then preview |

| Current field | Decision |
|---|---|
| "2 Bed Room", "3 Bed Room" | Rename to sharing types. The current wording reads as flat size |
| Starting price | Calculate from the lowest sharing price. Still write `startingAt` and `rent` |
| Offers, special features, description | Merge into one note |
| Minimum stay, booking mode | Stop writing invented values (B12). Ask for minimum stay only if there is one |
| Hostel or PG | Keep as a small toggle beside the name |

Seekers care most about price by sharing, food and curfew, so these lead the detail page.

### 8.4 Service: 6 steps → 3 + plan

| Screen | Fields |
|---|---|
| 1. What is it? | 🍱 Mess/Tiffin · 🧺 Laundry · 🧹 Cleaning/Help · 📚 Library · ☕ Café · 🔧 Repairs · ✳️ Other |
| 2. Details | Name · Location and pin · Hours and weekly off · Price and unit (per month, plate, kg or visit) · Up to three type-specific chips |
| 3. Photos and contact | 1–5 photos · Phone · Preview |

Type-specific chips: **Mess** veg/non-veg, meals served, delivers. **Library** AC, WiFi, cabins. **Café** WiFi, sockets, seating.

Remove seating capacity, library type, cuisine type and "usefulness for students". Write the real price instead of ₹100 (B11). Keep the existing `serviceType` values `Library`, `Café`, `Mess` and `Other` exactly as they are, and add new values beside them.

---

## 9. Living tab

### What is realistic with Snabbit and Rentomojo
From public information found in December 2026:
- **Snabbit:** no public API, affiliate or deep-link programme found. Recent reports put it in about 10–11 cities.
- **Rentomojo:** reported in 22 cities. Third-party affiliate directories disagree: one shows its campaign paused, another lists 5–10%. No official partner page was found.

So build this so each partner can move up a level without an app update:

| Level | Experience | Needs |
|---|---|---|
| 1. Link out | Opens the partner's app or website | Nothing technical. Get permission before using a logo |
| 2. Tracked referral | Same, with a referral code and commission | An agreement or affiliate network |
| 3. In-app booking | Book and track inside Livora | A partner API and contract |

**Status: no partner is agreed and no talks have started.** Therefore:
- Launch the tab with **no partner names, logos or links**. Build the partner data and tile, and keep them hidden until a document has `isActive: true`.
- The tab must be useful without partners: checklist, local services and Split it.
- For house help and furniture rental, show a neutral card: "House help in Bengaluru: want this in Livora?" with **I'd use this**. Say plainly that it is not available yet. One tap per person per category, stored in `users/{uid}/private/interest` and logged as `partner_interest`.
- Those counts by city are the evidence to bring to the first partner meeting, along with monthly active users, move-ins per month and the student/working split. Ask partners about: referral fee, city coverage, tracked links, logo permission and who handles complaints.

**When a partner agrees, start at level 1.** Do not design screens that imply Livora takes the booking, and do not show partner prices or arrival times, since they cannot be kept accurate. Button text: "Open Snabbit ↗". If a link earns commission, label it "Partner link".

Coverage should be good in the launch cities but varies by neighbourhood, and there are no partners yet, so **local Livora services come first where partners are absent.** At launch, the mess, laundry and repair listings are the product.

### Layout
1. **Move-in checklist** with progress, shown until done or dismissed.
2. **"Need it now?"** House help · Cleaning · Laundry · Repairs.
3. **"Set up your room"** Furniture and appliances on rent.
4. **"Eat"** Mess and tiffin near the saved area.
5. **Split it** Bill splitter.

Order follows the persona: students see Eat first, working users see "Need it now?" first.

### Move-in checklist

| Student | Working |
|---|---|
| 📄 Collect the deposit receipt | 📄 Sign the rent agreement |
| 🍱 Sort out food → mess listings | 👮 Ask the owner about police verification |
| 🛏️ Mattress and study table → furniture rental | 🛋️ Bed and appliances → furniture rental |
| 🧺 Find laundry → services | 🧹 Deep clean before moving in → cleaning |
| 📸 Photograph the room for the deposit | 📸 Photograph the flat for the deposit |
| 📶 Get the WiFi password | 📶 Book broadband |

Stored in `users/{uid}/private/checklist`.

### Split it (version 1)
On-device calculator: total, number of people, equal or custom shares, then share as text. No accounts, reminders or payments yet. It costs little and gives people a monthly reason to return.

### Partner data
```
living_partners/{id} = {
  name, category: 'help'|'cleaning'|'furniture'|'laundry'|'repairs',
  tagline, cityIds: ['pune', ...], personas: ['student','working'],
  androidPackage?, iosUrl?, webUrl,          // https only
  referralParam?, isPaidPartner: bool, isActive: bool, priority: int
}
```
Rules: signed-in users read, admins write. Try the app, then the website. Hide a tile when the user's city is not listed. Log `partner_opened` so you can bring real numbers to partnership talks.

---

## 10. Phases

| Phase | Outcome | Depends on |
|---|---|---|
| 0 | Trust and data bugs fixed | – |
| 1 | Tokens, components, one theme | – |
| 2 | New onboarding | 1 |
| 3 | Vibe Check and Match | 1, 2 |
| 4 | Four short forms | 1, 0 |
| 5 | Navigation, Home, Explore | 1, 2, 3 |
| 6 | Living tab | 5 |
| 7 | Light theme, accessibility, polish | all |

### Phase 0: Trust and correctness
- **B1:** `submitIdVerification` writes `pending`. **Everyone who has a badge keeps it** (owner's decision), so `isVerified` stays as it is and `idVerified: true` is not reset. Tapping a badge now says what it is based on: "ID reviewed", "ID uploaded" for older self-verified users, or "Phone added". New ID uploads get the ID badge only after review, which sets `idReviewedAt`. Store document references in `users/{uid}/private/verification`. Rules: owners cannot set `idVerified` or `idStatus: 'verified'`. Add approve and reject to `moderation_screen.dart`.
- Keeping badges does not require keeping ID documents readable. Move existing `idDocumentUrl` values into the private document with a one-off admin script. Badges are unaffected. **Show the owner a dry run and get approval first**, since it changes live data.
- There is no `storage.rules` in the repo. Get the live rules before changing anything about uploads.
- **B3:** compare gender exactly through one tested helper. Men's and women's filters also include mixed/anyone.
- **B4, B5, B6, B7, B8** as described.
- **B2:** do not fix silently. Write a short proposal first, since free listings and reactivation depend on it and a proper fix needs a Cloud Function.
- **B15:** remove the 10-message check. The free-chat limit replaces it in Phase 3.
- **B14:** add `AnalyticsService` with the events in section 11.

Accept when: rules tests show a user cannot verify themselves; "Male" never returns female-only; a new flatmate request shows its photo, both budgets and a location.

### Phase 1: Foundation
- Add tokens and the shared components. Add a debug-only gallery screen to view them.
- Set `themeMode: ThemeMode.dark` for the whole app and remove the forced `Theme` in `HomeScreen`, which fixes B9 until light mode is ready in Phase 7. Check every screen for dark text on dark.
- Replace the broken template test with component tests.

Accept when: a phone set to light mode shows no theme flips; components work at 1.3× text size.

### Phase 2: Onboarding
- Build section 6 in `lib/screens/onboarding/flow/`. Delete `onboarding_screen.dart` once nothing uses it.
- Centralise user document creation and simplify the splash.

Accept when: each of the four goals lands in the right place; closing the app midway resumes; existing users go straight to Home; Google and phone sign-up both save `prefs`; logging out does not replay onboarding.

### Phase 3: Vibe Check and Match
- Build section 7. Questions live in `lib/models/vibe_questions.dart`.
- Add match badge and reasons to flatmate cards and the detail page. Sort by match when the user has a vibe.
- Add free first chats and the 16–17 safeguards.
- Add rules and emulator tests.

Accept when: every scoring test in section 7 passes; a free user can start three chats, is stopped at the fourth, and can always reply; users without a vibe see the invitation; delete removes the document.

### Phase 4: Forms, one session each
Order: 4a shared form parts and Flatmate, 4b Room, 4c PG, 4d Service.
- Update the matching detail page to hide missing values.
- Compare one new document with an old one, field by field, before finishing.

Accept when: the listing appears in search, map, detail page and My Listings; payment still activates it; an old listing still opens; a failed payment keeps the draft.

### Phase 5: Navigation and Home
- Build section 5. Explore reuses the existing list pages without their own app bars.
- Split `home_page.dart` (about 2,300 lines) into section widgets.

Accept when: every old route to PGs, Services, Profile and the map still works; Back behaves sensibly on every tab.

### Phase 6: Living
- Build section 9 with interest cards, and the partner tile hidden until a partner is active. Add rules for `living_partners` and `users/{uid}/private/{doc}` (owner only).
- Do not seed real partner documents. Test with a dummy partner in the emulator only.

Accept when: with no active partners, no company name appears anywhere and no section is empty; a test partner shows only in its cities; missing partner apps fall back to the website; persona changes the order.

### Phase 7: Finish
- Remaining hard-coded colours, light theme on, TalkBack labels, empty and error states, text scaling, slow network check on a low-end phone.

### Prompt to start each phase
> Read `docs/REDESIGN_PLAN.md`. Implement **Phase N only**, following section 3. Read every file you will change before editing it. List anything in the plan that no longer matches the code before you start. Finish by going through the acceptance list and telling me what I need to test on my phone. Do not deploy anything.

---

## 11. Measuring success

No figures exist today, so record two weeks of baseline after Phase 0.

| Event | Parameters | Answers |
|---|---|---|
| `onboarding_step` | step, goal | Where do people leave? |
| `signup_complete` | method, goal | Does asking first help? |
| `vibe_complete`, `vibe_skipped` | answered | Is ten questions too many? |
| `listing_step`, `listing_posted` | type, step | Which form screen loses people? |
| `chat_started` | source, match band | Does a higher match lead to more chats? |
| `partner_interest` | category, city | Which partner should you approach first? |
| `free_chat_used` | remaining | Is three the right number? |
| `partner_opened` | partner, city | Is there demand worth a partnership? |

Never log names, phone numbers, exact locations or individual vibe answers.

---

## 12. Decisions

### Made by the owner
| Question | Decision |
|---|---|
| Can free users message a match? | Yes. Set to 3 new conversations a month, replies free (the number is a starting point) |
| Remove badges from self-verified users? | No, keep them. New uploads are reviewed |
| Minimum age for flatmate posts | 16, with safeguards and a legal check |
| Launch cities | All eight Tier 1 cities |
| Snabbit, Rentomojo and similar | Planned but not agreed. No names in the app until they are |

### Still open
| # | Question | Default |
|---|---|---|
| 1 | Parental consent for 16–17s, or move to 18+? | Must be settled before public launch |
| 2 | Premium plans are digital features sold through Razorpay. Google Play generally requires its own billing for those | Not changed here. Check the current Play payments policy before release |
| 3 | How should payment skipping (B2) be closed? | Proposal in Phase 0 |
| 4 | The web landing page shows named testimonials (`landing_page_web.dart:88`). Are they real? | Remove them unless they are |
