# House of Talent — Project Analysis

> Technical documentation generated from a full static analysis of the codebase.
> App version: `1.0.0+11` · Dart SDK: `>=3.0.5 <4.0.0` · Framework: Flutter (Material)

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Architecture Overview](#2-architecture-overview)
3. [Folder Structure](#3-folder-structure)
4. [User Roles](#4-user-roles)
5. [Module-by-Module Analysis](#5-module-by-module-analysis)
   - [5.1 App Entry (`main.dart`)](#51-app-entry-maindart)
   - [5.2 Configuration (`lib/config/`)](#52-configuration-libconfig)
   - [5.3 Services / API Layer (`lib/services/`)](#53-services--api-layer-libservices)
   - [5.4 Models (`lib/models/`)](#54-models-libmodels)
   - [5.5 State Management (`lib/providers/`)](#55-state-management-libproviders)
   - [5.6 Onboarding, Login & Registration](#56-onboarding-login--registration)
   - [5.7 Home Module](#57-home-module)
   - [5.8 Feed Module](#58-feed-module)
   - [5.9 Events Module (Customer)](#59-events-module-customer)
   - [5.10 Organization Module](#510-organization-module)
   - [5.11 Talent Module](#511-talent-module)
   - [5.12 PR (Talent Manager) Module](#512-pr-talent-manager-module)
   - [5.13 Chat Module](#513-chat-module)
   - [5.14 Profile Module](#514-profile-module)
   - [5.15 Plans & Payments Module](#515-plans--payments-module)
   - [5.16 Notifications Pipeline](#516-notifications-pipeline)
   - [5.17 Shared Widgets (`lib/widgets/`)](#517-shared-widgets-libwidgets)
   - [5.18 Utilities (`lib/utils/`)](#518-utilities-libutils)
6. [Data Flow Between Modules](#6-data-flow-between-modules)
7. [Local Persistence Strategy](#7-local-persistence-strategy)
8. [Navigation Flow](#8-navigation-flow)
9. [Assets & Resources](#9-assets--resources)
10. [External Dependencies](#10-external-dependencies)
11. [Platform-Specific Configuration](#11-platform-specific-configuration)
12. [Potential Issues & Code Smells](#12-potential-issues--code-smells)
13. [Suggestions for Improvement & Refactoring](#13-suggestions-for-improvement--refactoring)
14. [Overall Project Summary](#14-overall-project-summary)

---

## 1. Project Overview

**House of Talent** is a multi-role talent marketplace mobile app (Android/iOS, with a minimal web scaffold) connecting:

- **Customers (Users)** who book talents/celebrities for private events and buy tickets to public concerts.
- **Talents (Celebrities)** who showcase profiles, receive booking requests, and apply to auditions.
- **PRs (Talent Managers)** who manage talent rosters and act on orders on their behalf.
- **Organizations (Production Houses)** who create auditions, publish seated concert events, and assign PR managers.

Core feature areas:

| Feature | Description |
|---|---|
| Talent discovery | Search, filter, browse celebrity profiles with categories, pricing, media |
| Event booking | Subscription-gated 3-step flow to book talents for private events |
| Concert ticketing | Org-published events with interactive seat maps, seat holds, QR tickets |
| Auditions | Org-created casting calls with roles; talents apply; PRs assigned |
| Social feed | Image/video posts by approved talents, likes, comments |
| Chat | Order-scoped chat between customer/talent/PR (REST + FCM push) |
| Subscriptions & payments | Customer plans, PayU-style web payment gateway, UPI deep links |
| Push notifications | FCM with deep-link routing to chat/event/audition screens |

**Backend:** custom REST API at `https://houseoftalent.ecbee.net` (port-per-microservice pattern). Firebase is used **only** for push messaging (FCM) — not for auth or chat storage.

---

## 2. Architecture Overview

The app follows a loosely-layered structure — not a strict clean architecture:

```
┌────────────────────────────────────────────────────────┐
│  UI Layer — lib/screens/ + lib/widgets/                │
│  (ConsumerStatefulWidget, heavy setState in places)    │
├────────────────────────────────────────────────────────┤
│  State Layer — lib/providers/ (Riverpod 2.x)           │
│  StateNotifierProvider + immutable *State classes      │
├────────────────────────────────────────────────────────┤
│  Service Layer — lib/services/                         │
│  Static classes wrapping http.post calls               │
├────────────────────────────────────────────────────────┤
│  Persistence — Hive (HiveStorageService), wrappers,    │
│  plus in-memory globals (global_variables.dart)        │
├────────────────────────────────────────────────────────┤
│  Backend — https://houseoftalent.ecbee.net:{port}/...  │
│  Payments — https://houseoftalent.in:1230/api/pay      │
│  Firebase — FCM push only                              │
└────────────────────────────────────────────────────────┘
```
Key characteristics:

- **State management:** `flutter_riverpod ^2.4.9`, dominated by `StateNotifierProvider` with `copyWith`-style state classes. No `FutureProvider`, `AsyncNotifier`, codegen, or `autoDispose` anywhere.
- **Networking:** raw `package:http` `POST` calls; no shared client, interceptors, or auth headers. Identity is passed in request bodies (`domain_name`, `user_id`, IDs from Hive).
- **Navigation:** imperative `Navigator.push(MaterialPageRoute(...))` throughout; only 4 named routes registered (`/onboarding`, `/login`, `/account-type`, `/home`). No GoRouter/auto_route.
- **Local storage:** Hive box `houseOfTalentBox` behind `HiveStorageService`, with two legacy wrappers (`SharedPreferencesHelper`, `LocalStorageService`) and a set of mutable globals.
- **Push:** FCM → `PushNotificationService` → `NotificationRouter` deep-links into screens via a global `navigatorKey` and an app-level `ProviderContainer`.

---

## 3. Folder Structure

```
house_of_talent/
├── android/                      # Android platform (Kotlin, Gradle KTS)
├── ios/                          # iOS platform (Podfile, iOS 13.0+)
├── web/                          # Minimal Flutter web scaffold
├── assets/
│   ├── images/                   # ~70 registered PNG/JPG assets
│   └── fonts/                    # Playpen Sans, Roboto
├── lib/
│   ├── main.dart                 # Entry point, Firebase init, routing gate, AppColors
│   ├── enums.dart                # CustomerType, BusinessType, TalentCategories, etc.
│   ├── global_variables.dart     # Mutable session globals (anti-pattern)
│   ├── config/
│   │   ├── api_end_points.dart   # All backend endpoint path fragments
│   │   └── primary_config_data.dart  # Domains, default user_id, AES key
│   ├── models/                   # 15 data model files
│   ├── observers/
│   │   └── app_observer.dart     # RouteObserver (debug logging only)
│   ├── providers/                # Riverpod providers (+ user_provider/)
│   ├── screens/
│   │   ├── chat/                 # Chat screens (1 active + 4 commented out)
│   │   ├── events/               # Customer event booking + concert ticketing
│   │   ├── feed/                 # Social feed (single 3,465-line file)
│   │   ├── home/                 # Home shell with role-based bottom nav
│   │   ├── login_and_registration/  # Login + 4 registration flows
│   │   ├── onboarding/           # First-run 3-page carousel
│   │   ├── organization/         # Org auditions, concert events, seat editor
│   │   ├── plans/                # Subscription plans + payment WebView
│   │   ├── pr/                   # PR (talent manager) work screens
│   │   ├── profile/              # Profile hub, edit, verification, completion
│   │   ├── shared/               # SuccessScreen (multi-mode)
│   │   ├── talent/               # Talent auditions, work, detail, find PR
│   │   ├── tools/                # Curved seat-layout builder (dev tool)
│   │   ├── create_layout_screen.dart  # Older orphaned layout prototype
│   │   └── shared_preferences.dart    # SharedPreferencesHelper (Hive wrapper)
│   ├── services/                 # ~30 service files + notifications/
│   ├── utils/                    # 7 utility files (tickets, seats, dates, QR)
│   └── widgets/                  # 33 shared widgets (+ chat/, form_fields/, etc.)
├── pubspec.yaml
└── analysis_options.yaml         # Standard flutter_lints
```

---

## 4. User Roles

Account types are selected at registration (`AccountTypeSelectionScreen`) and stored as `business_type` in Hive:

| UI Label | `business_type` | `customer_type` | Post-registration |
|---|---|---|---|
| User | `customer` | `individual customer` | Login |
| Celebrity | `talent` | `business customer` | Login; `status: "pending"` until admin approval |
| Talent Manager | `pr` | `business customer` | Login |
| Production House | `org` | `business customer` | `SuccessScreen` → login |

### Role → bottom-navigation mapping (`home_screen.dart`)

| Tab | Customer | Talent | PR | Organization |
|---|---|---|---|---|
| 0 | Home (explore) | Home (explore) | Home (explore) | `OrganizationHomeScreen` |
| 1 | Feed | Feed | Feed | Feed |
| 2 | Events (`UserOrgEventsScreen`) | Auditions (`TalentAuditionsScreen`) | My Event (`EventsScreen`) | Auditions (`OrganizationAuditionsScreen`) |
| 3 | My Events (`EventsScreen`) | My Work (`TalentWorkScreen`) / Verify (if pending) | My Work (`PRWorkScreen`) | Events (`OrgEventsScreen`) |

A Chat tab exists in code but is commented out for all roles.

---

## 5. Module-by-Module Analysis

### 5.1 App Entry (`main.dart`)

**Responsibilities:**

- Initializes `flutter_local_notifications` (before Firebase, to keep the iOS notification delegate), then `Firebase.initializeApp()` with **hardcoded per-platform `FirebaseOptions`** (project `labes-common-app-a2fa5`).
- Registers the FCM background handler (`_firebaseMessagingBackgroundHandler`).
- Creates a manual `ProviderContainer` and wraps the app in `UncontrolledProviderScope` so services outside the widget tree (push notifications) can read providers.
- Defines `AppColors` (brand palette: black primary, `brandBlue #0F1A8D`, orange `notice #FF7A1A`, screen gradient) and `AppFeatureFlags.enforceTalentProfileCompletionGate` (currently `false`).
- **Routing gate** `decidePageOnCondition()`: onboarding not seen → `OnboardingScreen`; no stored phone number → `LoginScreen`; else → `HomeScreen` (or `TalentProfileCompletionGate` when the feature flag is on).
- `TalentProfileCompletionGate` checks talent `profile_completion` via `TalentService` and forces `CompleteProfilePersonalInfoScreen` when incomplete.

### 5.2 Configuration (`lib/config/`)

#### `primary_config_data.dart`

| Setting | Value | Purpose |
|---|---|---|
| `domainName` | `https://houseoftalent.ecbee.net` | Main API host |
| `domainNameForPayment` | `https://houseoftalent.in` | Payment gateway base |
| `userId` | `23` | Default `user_id` sent in API bodies |
| `ticketQrAesKey` | 32-char hardcoded string | AES-256 key for ticket QR codes ⚠️ |

#### `api_end_points.dart`

Central registry of endpoint fragments in `{port}/{service}/{action}` form, concatenated as `{domainName}:{endpoint}` — i.e. each backend microservice runs on its own port. Groups: auth/OTP (5202, 5622, 5447), customers (5447, 9526), products/talents (9443, 9444, 9448, 5436), search (9447), events/orders (1259, 6554, 6558, 6561, 9475, 9522, 9528, 5456), auditions/org events (7890, 7891), tickets (7912, 7913), managers (6553), plans (6562), chat (9664, 9665), notifications (9669), feeds (9676, 9677), image upload (9104), payment (1230).

Known defect: `editEvent = ":6554/event/update"` has a **leading colon**, producing a malformed URL.

### 5.3 Services / API Layer (`lib/services/`)

All services are static classes calling `http.post` directly. **No Authorization headers or tokens** — identity is `domain_name` + `user_id` + stored IDs in request bodies. Queries use `"extras": {"find": {...}}`; mutations use `"payload": {...}`. Callers check `success == 1` in decoded JSON.

| Service | Purpose | Key endpoints |
|---|---|---|
| `user_services.dart` (`UserServices`) | Customer CRUD, login/logout, password reset, plans, login-ID generation. `logout` clears Hive, removes FCM token server-side, navigates to login | customer create/getall/update, login, otplogin, updatepassword, customerplan/getall |
| `otp_services.dart` (`OtpServices`) | OTP generate/verify (hardcoded `+91`, purpose `login`; typo `verfiyOtp`) | GenerateOtpSMS, verifyotp |
| `talent_service.dart` (`FilterService` + `TalentService`) | Product/talent listing, filtering, get-by-id (two unrelated classes in one file) | product getall/getbyid/filterproducts |
| `category_service.dart` (`CategoryService`) | Talent categories; the only service using a proper `Uri` builder with 3-attempt retry | category/getall |
| `updater_service.dart` (`UpdaterService`) | Fetch-merge-update of the full talent product profile | product getbyid/update |
| `event_services.dart` (`EventServices`) | Event creation, talent filtering for events, event categories, order status flow, customer orders | filter/getall, eventcategories, event create/update, order hotgetall, orderstatusflow |
| `order_service.dart` (`OrderService`) | Single method: order upsert (payments/subscriptions) | order/upsert |
| `order_services.dart` (`OrderServices`) | Everything else about orders: listings per role, status updates, decline flow, PR assignment, discounts, chat permission | order getall/hotgetall, orderstatus, statusupdate, customer getall/update |
| `audition_service.dart` (`AuditionService`) | Audition CRUD | audition getall/create/update |
| `org_event_service.dart` (`OrgEventService`) | Org concerts via the audition API with `is_event: true` | audition getall/create/update |
| `ticket_service.dart` (`TicketService`) | Concert seat holds and booking lifecycle (block → book → release); `kSeatBlockHoldDuration` = 5 min | ticket getall/createticket/update |
| `event_booking_payment_service.dart` | Builds PayU order payload + WebView params; delegates to `OrderService.orderUpsert` | order/upsert |
| `manager_service.dart` (`ManagerService`) | PR/manager listing via **customer** API (`business_type: "pr"`); the dedicated `managerGetall` endpoint is unused | customer/getall |
| `search_service.dart` (`SearchService`) | Global search-as-you-type | product/globalsearch |
| `feeds_service.dart` | Four classes: `UploadPostService`, `DeletePostService`, `GetAllPostsService`, `FeedsInteractionService` (likes/comments) | feeds create/getall/update/delete |
| `chat_services.dart` (`ChatServices`, `GroupChatServices`) | Order-scoped chat: fetch history, append message, create-or-update. Client computes `message_id` (max + 1) and re-POSTs the **entire** message array | hotchathistory getall/create/update |
| `chatnotification_service.dart` | Six role-specific push-trigger classes (`TalentChatNotificationService`, `PRNotificationService`, `CustomerNotificationService`, `EventNotificationService`, `OrgEventNotificationService`, `AuditionNotificationService`) | notification individualchat/groupchat |
| `notifications/` | FCM handling and deep-link routing — see [§5.16](#516-notifications-pipeline) | — |
| `encryption_service.dart` (`EncryptionService`) | Client-side password "hashing": HMAC-SHA256 with a **fixed salt `[0..15]`** ⚠️ | — |
| `hive_storage_service.dart` (`HiveStorageService`) | Primary local store — see [§7](#7-local-persistence-strategy). Also hosts `profileImageProvider` (mixing concerns) | — |
| `local_storage_service.dart` (`LocalStorageService`) | Thin async wrapper over Hive for user fields | — |
| `validation_service.dart` | Email regex validation (bug: empty string returns valid) | — |
| `string_services.dart` | `toCamelCase` helper for enum display | — |
| `socket_service.dart` (`SocketService`) | Socket.IO scaffold with placeholder URL `http://your-server-ip:3000` — **never imported** | — |
| `http_logger.dart` (`HttpLogger`) | Request/response debug wrapper — **never imported** | — |
| `usertype_service.dart` (`UserTypeService`) | Talent phone check; parses a response shape inconsistent with the rest of the app — **never imported** | customer/getall |
| `uploader_service.dart`, `talent_uploader_service.dart` | Misplaced — these are image-upload **widgets**, not services; the actual upload API lives in `image_upload_provider.dart` | imageupload/create |

### 5.4 Models (`lib/models/`)

| File | Entity | Notes |
|---|---|---|
| `talent_model.dart` | `Talent`, `TalentCategory`, `SubscriptionPlan`, `BusinessContact`, `EventForTalent` | Storefront talent; JSON key typo `subcription_plan` |
| `talent_mini_model.dart` | `MiniTalent` | `toJSON()` only, no `fromJson` |
| `talent_update_model.dart` | `buildFormattedProductData`, `CategoryModel`, `EventModel` | Builder that shapes form data into the product API format |
| `talent_profile_extended_data.dart` | `TalentProfileExtendedData` | Extended profile (physicals, languages, socials, availability); `fromProductJson`/`toProductJson` |
| `subscription_plan_model.dart` | `SubscriptionPlanModel`, `SubscriptionPlan`, `SubscriptionState` + Riverpod `subscriptionProvider` | Handles Mongo-style `$numberInt`; **duplicates** the `SubscriptionPlan` name from `talent_model.dart` |
| `order_model.dart` | `OrderModel` | Talent-marketplace order/event booking |
| `event_model.dart` | `EventModel` | Groups orders by `event_id`; name collides with two other `EventModel` classes |
| `event_category_model.dart` | `EventCategory` | Simple id/name with flexible parsing |
| `org_event_model.dart` | `OrgEventModel` + nested types | Full concert model: organisation, venue, schedule, ticket tiers, seat layout; `Ticket` status = `open`/`blocked`/`booked` |
| `org_user_model.dart` | `OrgUserModel` + nested sections | Org profile, documents, FCM tokens; has `copyWith` |
| `audition_model.dart` | `Audition`, `ProjectModel`, `Role`, … | Depends on `TalentModel` defined in a **provider** file |
| `audition_creation_payload.dart` | Draft helpers | Persists in-progress audition JSON to Hive |
| `concert_event_form_models.dart` | `ConcertPickedFile`, `TicketCategoryEntry` | UI-bound form state holding `TextEditingController`s |
| `seat_structure_config.dart` | `SeatStructureConfig`, `SeatCell` | Mutable in-memory seat grid |
| `event_day_schedule.dart` | `EventDaySchedule` | Per-day start/end times |

Design points: models use manual, null-tolerant `fromJson` parsing (no codegen). Several model classes live **outside** `lib/models/` (`TalentModel` and an `EventModel` inside `gettalents_provider.dart`), and three separate classes are all named `EventModel`.

### 5.5 State Management (`lib/providers/`)

**Pattern:** Riverpod 2.x classic API — `StateNotifierProvider` + immutable state classes with `copyWith`; lightweight flags use `StateProvider`. `main.dart` creates a manual `ProviderContainer` (never disposed) so `PushNotificationService` can `container.read(...)` from FCM handlers.

Actively-consumed providers:

| Provider | File | State | Consumers |
|---|---|---|---|
| `auditionProvider` | `providers/audition_provider.dart` | Auditions list/detail/draft, loading, error | All org audition screens, `talent_auditions_screen` |
| `orgEventProvider` | `providers/org_event_provider.dart` | Org-owned concerts, create/detail/draft | Org event screens |
| `publicOrgEventsProvider` | `providers/public_org_events_provider.dart` | Published concerts (`is_event: true`) | Home, browse/booking/detail screens |
| `loginProvider` | `providers/customer_provider.dart` | Registration/customer-check result | All 4 register screens, `my_profile_screen` |
| `orgUserProvider` | `providers/org_user_provider.dart` | Org profile | Profile, feed, org screens |
| `feedPostsProvider` | `providers/feed_posts_provider.dart` | Paginated feed posts | `feed_screen` |
| `feedPostActionsProvider` | `providers/feed_post_actions_provider.dart` | In-flight post deletions | `feed_screen` |
| `imageUploadProvider` | `providers/image_upload_provider.dart` | Picked files, uploaded URLs (does its own multipart HTTP) | Feed, registration, profile, org flows |
| `getTalentsProvider` | `providers/gettalents_provider.dart` | Filtered talent list (also defines `TalentModel`!) | `pr_work_screen` |
| `chatRefreshProvider` / `activeChatOrderIdProvider` | `providers/chat_refresh_provider.dart` | Chat reload signal / open chat ID | Push service, `chat_screen` |
| `preSelectedTalentIdProvider` / `preSelectedTalentCategoryProvider` | `providers/pre_selected_talent_provider.dart` | "Book Now" handoff into event creation | Talent detail → create-event flow |
| `selectedSubscriptionPlanProvider` | `providers/selected_subscription_plan_provider.dart` | Plan chosen in checkout | Plans, event review |
| `businessTypeProvider` | `providers/business_type_provider.dart` | Role string (set on login; most screens read Hive directly instead) | `login_screen` |
| `subscriptionProvider` | `models/subscription_plan_model.dart` | Active subscription state | Home, events, plans, talent detail |
| `profileImageProvider` | `services/hive_storage_service.dart` | Avatar URL | Login, home, feed, profile, org home |
| `eventsProvider`, `eventCategoriesStateProvider`, `eventDetailProvider` | `screens/events/events_providers.dart` | Customer events list, categories, single event with talent status buckets | Events screens, filters, org create flows |
| `homeTalentsProvider`, `eventTalentsProvider`, `upcomingEventsProvider`, `homeExploreFilterProvider` | `screens/home/home_providers.dart` | Home talents/categories, event-scoped talents, 15-day upcoming events, explore filters | Home, feed, filter sheet, org create |

**~10 providers are dead code** (defined, never consumed): `authProvider`, `userProvider`, `workModeProvider`, `paymentStatusProvider`, `filterproductProvider`, `currentOrderProvider`, `orderPriceProvider`, `talentPriceMapProvider`, `myTalentEventsProvider`, `hasActivePlanOverrideProvider`. `user_type_provider.dart` defines a `StateNotifier` class but never exports a provider (and its init logic is broken).

**Parallel state systems** coexist: Riverpod + Hive + `SharedPreferencesHelper` + mutable globals in `global_variables.dart` (`isWorkMode`, `isTalent`, `isPR`, `userID`, `currentlyOpenOrderId`, `currentlyIsPrivate`) + local widget state. Notably, `feed_screen.dart` mirrors provider state into local `setState` fields instead of watching the provider.

### 5.6 Onboarding, Login & Registration

**Auth model:** custom REST auth — **not Firebase Auth**. Password login posts `username: "{phone}-{domainName}"` + client-side hashed password to `5202/login`. OTP (5-digit, `+91`) is used for registration phone verification, password change, and account deletion. `loginUsingOtp()` exists but is never called.

| Screen | Purpose |
|---|---|
| `onboarding/onboarding_screen.dart` | First-run 3-page `PageView` introducing roles; sets `has_seen_onboarding`, then `/login` |
| `login_screen.dart` | Phone + password; unknown numbers are routed to registration; on success saves session to Hive, sets `profileImageProvider` / `subscriptionProvider` / `businessTypeProvider`, syncs FCM token, and `pushAndRemoveUntil` → home |
| `account_type_selection_screen.dart` | 4-role picker (`selectedIndexProvider` defined in-file); org path can resume a saved Hive draft |
| `register_user_screen.dart` (~896 lines) | Personal info → OTP verify → password → `loginProvider.createCustomer` → login |
| `register_talent_screen.dart` (~943 lines) | Same + alias/about_me; created with `status: "pending"` (admin approval) |
| `register_pr_screen.dart` (~941 lines) | Same shape as talent, minus pending status |
| `register_organization_screen.dart` (~2,190 lines) | 7-step wizard: basic info, owner details (+OTP), address, financials (PAN/GST/bank), production types/services, document uploads, declaration with canvas e-signature. Draft persisted to Hive. Ends at `SuccessScreen` |
| `register_screen_layout.dart` | Shared responsive sizing helpers for the register forms |

The three individual registration screens are ~95% structurally identical (duplicated OTP boxes, validation, image upload, submit logic).

### 5.7 Home Module

**`home_screen.dart` (~2,449 lines)** is the app shell: role-based bottom navigation (see [§4](#4-user-roles)) plus the Home tab content for non-org users — header with notification bell and profile avatar, animated search with semantic scoring/synonym expansion, `FilterBottomSheet`, upcoming events (15-day window), public concerts (customers), category chips, Trending / Most Loved carousels, All Stars grid, pull-to-refresh, scroll-to-top FAB, and double-back-to-exit. It contains 18+ `_build*` methods inline.

- **`home_providers.dart`** — `homeTalentsProvider` (approved talents + categories via `FilterService`/`CategoryService`), `eventTalentsProvider`, `upcomingEventsProvider`, `homeExploreFilterProvider`.
- **`talents_list_screen.dart`** — "See all" grid (2-col phone / 3-col tablet) → `TalentDetailScreen`. Contains a dead `_buildTalentCard` method.

### 5.8 Feed Module

**`feed_screen.dart` (~3,465 lines)** — a single monolithic file containing the feed list, full-screen `PostPage`, media carousel, tap-to-play video, double-tap like, create-post bottom sheet, and a Talents discovery tab (org users only).

- **Post model:** `media_type` image/video, `image_urls`, caption, categories, author metadata, `likes`/`liked_by`, `comments`.
- **Likes/comments:** optimistic UI, then fetch-fresh-and-update via `FeedsInteractionService` (full-payload read-modify-write).
- **Posting** is gated to approved talents (`business_type == 'talent' && status == 'approved'`); uploads go through `imageUploadProvider` + `UploadPostService`.
- **Pagination** handled by `feedPostsProvider`, but the screen mirrors provider state into local `setState` fields, and duplicates `_mapApiPostToFeedPost` locally (drift risk with the provider copy).
- `widgets/post_card.dart` and `widgets/video_card.dart` are legacy card implementations no longer imported.

### 5.9 Events Module (Customer)

Two distinct product flows share `lib/screens/events/`:

**A. Book a talent (subscription-gated):**

```
EventsScreen / TalentDetailScreen "Book Now"
  → CreateEventStep1Screen  (category, name, date ≥7 days out, time slot; plan check → ChoosePlanScreen)
  → CreateEventStep2Screen  (address, city, state, pincode, about)
  → CreateEventStep3Screen  (talent category chips, price range slider)
  → TalentSelectionScreen   (multi-select talents; inline edits via EventEditReviewBottomSheet)
  → ReviewEventDetailsScreen (submit via EventServices.submitEvent + notifications)
  → EventRequestSuccessScreen → Home tab 2
```

"Book Now" from `TalentDetailScreen` seeds `preSelectedTalentIdProvider`/`CategoryProvider` so Step 3 locks the category and pre-selects the talent.

**B. Org-concert browsing & ticketing:**

```
UserOrgEventsScreen → UserOrgEventDetailScreen → UserEventBookingScreen
  (interactive SeatGridEditor, 5-min seat hold + polling, tier locking)
  → PaymentWebView → PaymentResponseScreen
Tickets: UserEventTicketsScreen / MyBookingsScreen → TicketPreviewScreen (QR pass)
```

Other screens: `event_detail_screen.dart` (1,306 lines — post-creation event management with Interested/Pending/Rejected talent tabs, chat, pay, review), `review_talent_screen.dart` / `review_customer_screen.dart` (**both build payloads but never call the API — mock submits**), `event_flow_helpers.dart` (`filterTalents` used; `submitEventRequest` is dead code duplicated by the review screen).

### 5.10 Organization Module

| Screen | Lines | Purpose |
|---|---|---|
| `org_home_screen.dart` | 1,068 | Dashboard: metrics, upcoming audition, quick actions, activity feed |
| `create_audition_screen.dart` | **4,537** | 4-step audition wizard (type → project details → roles & casting → finalize) with draft save/restore; **embeds three sub-screens** (`TalentSelectScreen`, `RoleDetailsScreen`, `RoleReviewScreen`); closed auditions notify selected talents |
| `org_auditions_screen.dart` | 606 | Searchable audition list |
| `org_audition_detail_screen.dart` | 1,353 | Detail: metrics, roles, talent responses, add/edit roles, managers entry |
| `org_assign_managers_screen.dart` | 891 | Assign PRs with permissions (`detailsVisibleForPr`, `prCanRequest`); falls back to **hardcoded seed names** when none found |
| `create_event_screen.dart` | **2,870** | 8-step concert wizard: basics, venue/schedule (multi-day), talents, ticket tiers, seat/zone map (5 sub-phases: selection type → dimensions → stage side → tier editor → preview), cancellation policy, publish |
| `org_events_screen.dart` | 564 | Published events list (all/upcoming/completed) |
| `org_event_detail_screen.dart` | 1,676 | Rich read-only event detail with seat layout preview |
| `widgets/seat_structure_editor.dart` | 646 | `SeatGridEditor` — interactive seat grid with tier colors and booking status; **well-factored and reused** by org create, org detail, and customer booking |
| `widgets/concert_event_form_widgets.dart` | 711 | Responsive form layout, step nav, talent picker, tier editors |

Org concerts are stored through the **audition API** with `is_event: true` (`OrgEventService`).

### 5.11 Talent Module

| Screen | Purpose |
|---|---|
| `talent_auditions_screen.dart` (1,597 lines) | Browse auditions (open/closed tabs, filters), apply to roles; embeds `TalentAuditionRoleDetailsScreen` |
| `talent_detail_screen.dart` (1,451 lines) | Public talent profile: media, categories, pricing, socials; customer "Book Now" FAB (subscription-gated) |
| `talent_work_screen.dart` (1,447 lines) | Work queue tabs: Request / Interested (Accepted-Declined) / Confirmed; accept/decline via `OrderServices.updateOrderStatus` |
| `work_request_detail_screen.dart` (1,286 lines) | Single order detail: accept/decline, chat, find PR, review customer |
| `talent_find_new_pr_screen.dart` | Search/request a PR for an order (`OrderServices.updatePROrder`) |
| `verify_talent_details_screen.dart` | Pass-through stub → immediately redirects pending talents to profile completion |

### 5.12 PR (Talent Manager) Module

| Screen | Purpose |
|---|---|
| `pr_work_screen.dart` (1,153 lines) | Dashboard: event cards, All/Active/Past filter; embeds `MyTalentsScreen` roster |
| `my_talent_works.dart` (1,300 lines) | Per-talent work view — **~90% duplicate of `talent_work_screen.dart`**; PR can accept/decline on behalf of managed talent |
| `pr_work_detail_screen.dart` | Order detail with talent/customer cards; chat respects `allow_pr_chat` |
| `pr_events_list_screen.dart` | Full event list with Upcoming/Past tabs |

PR reuses the talent-side `WorkRequestDetailScreen` for order detail.

### 5.13 Chat Module

**Transport:** HTTP REST + FCM push-to-refresh. **Not** real-time streaming — Socket.IO (`socket_service.dart`) is an unused stub, and Firestore isn't used for chat.

- Chats are **order-scoped**: messages live in an `individual_chat[]` array on a backend document per order.
- Message shape (built client-side in `ChatServices`): `message_id` (client-computed max+1), sender key by role (`product_id` for talent, `publicrelation_id` for PR, `id` for customer), `sender_type`, `chat_type`, `is_private_chat`, `message`/`image_url`, timestamp, sender name/image.
- **Three chat types:** `customer_talent`, `customer_pr`, and `talent_pr` (private).
- **`chat_screen.dart` (~2,649 lines)** — the single active unified chat: sets `globals.currentlyOpenOrderId` for notification dedup, loads via `ChatServices.fetchChatByOrderId`, filters by `is_private_chat` (not `chat_type` — a correctness risk), sends per role, triggers push via `chatnotification_service.dart`, listens to `chatRefreshProvider`, and embeds a payment bottom sheet.
- **`group_chat_options_screen.dart`** — the chat entry hub from event/work detail screens; also toggles `allow_pr_chat` on the order.
- **Four screens are entirely commented out:** `customer_chats_screen.dart`, `customer_group_chat_screen.dart`, `talent_group_chat_screen.dart`, `pr_group_chat_screen.dart`. `GroupChatServices` (group_chat[] writes) has no active UI.
- Sending a message: fetch full history → append → POST the entire array back (race-prone with concurrent senders).

### 5.14 Profile Module

```
ProfileScreen (hub, ~1,537 lines — also contains SettingsScreen and MyPrScreen classes)
├── MyProfileScreen             (edit name / phone-with-OTP / password)
│   └── ChangePasswordScreen    (OTP verify → resetUserPassword + login-ID rotation)
├── CompleteProfilePersonalInfoScreen (~2,365 lines, talent step 1: identity,
│   │                            categories, photos, socials, physicals, languages)
│   └── CompleteProfileBusinessInfoScreen (~1,571 lines, step 2: business contact,
│       │                        per-category pricing, govt ID uploads)
│       └── ProfileVerificationProgressScreen ("verification in progress")
├── MyPlanScreen → ChoosePlanScreen
├── SettingsScreen
│   ├── VerifyIdentityScreen    (DigiLocker via flutter_digilocker_aadhar_pan —
│   │                            placeholder credentials, non-functional)
│   └── Delete Account          (OTP + UserServices.deleteCustomer)
└── PrivacyPolicyScreen
```

Role-specific behavior: talents get an "Update Your Profile" CTA and "My PR's"; customers get a Favorites menu (currently a no-op); orgs load data via `orgUserProvider`.

### 5.15 Plans & Payments Module

```
MyPlanScreen / event flow / talent detail
  → ChoosePlanScreen        (plans via UserServices.getAllCustomerPlans;
  │                          selection → selectedSubscriptionPlanProvider;
  │                          purchase → OrderService.orderUpsert)
  → PaymentWebView          (auto-submit HTML POST form to
  │                          https://houseoftalent.in:1230/api/pay;
  │                          intercepts upi://, gpay://, phonepe://, tez:// deep links)
  → PaymentResponseScreen   (success/failure by URL match "payment-success/" /
                             "payment-failure/"; refreshes subscriptionProvider)
```

The gateway is a custom backend endpoint with PayU-style form fields (`txnid`, `productinfo`, etc.); no payment SDK is embedded. `choose_plan_screen.dart` hardcodes a ~60-line order-status workflow array in the purchase payload. The same `PaymentWebView` is reused for concert seat bookings via `EventBookingPaymentService`.

### 5.16 Notifications Pipeline

```
FCM message
 → PushNotificationService (notification_service.dart)
    • foreground: shows local notification (flutter_local_notifications);
      suppressed + chatRefreshProvider triggered if that chat is already open
    • background/cold-start: handleBackgroundMessage / initial-message handling
 → NotificationPayload.fromMap (notification_payload_model.dart)
 → NotificationRouter (notification_router.dart)
    • chat → ChatScreen (resolves chatType, isPrivateChat, role — can
      downgrade talent/PR to customer if they own the order)
    • event_created / pr_assigned / order_request_* → role-specific screens
    • audition_* → talent role detail or org audition detail
    • org_event_created → SnackBar only ("coming soon" — no navigation)
```

Outbound pushes are triggered client-side by the sender via `chatnotification_service.dart` POSTs to the notification API, which fans out to recipient FCM tokens.

### 5.17 Shared Widgets (`lib/widgets/`)

Actively reused:

| Widget | Used by |
|---|---|
| `profile_image_widget.dart` | 20+ screens — universal avatar (network/asset/file) |
| `shimmer_widgets.dart` | Home, feed, events, chat, PR loading states |
| `app_bar_circular_back_leading.dart` | Circular orange back button across secondary screens |
| `selectable_chip.dart` | Feed, talent detail, org, profile filters |
| `filter_bottom_sheet.dart` | Home explore filters |
| `event_ticket_ui.dart` | Ticket list + QR pass cards |
| `event_show_date_selector.dart`, `user_event_banner_carousel.dart`, `user_org_event_card.dart` | Concert browse/booking |
| `seat_canvas_preview.dart` | Layout builder tools |
| `pin_put.dart` | OTP entry (Pinput + SmartAuth) in profile flows |
| `create_new_bottom_sheet.dart` | Org "create new" sheet |
| `review_talents_bottom_sheet.dart` | Event detail reviews |
| `audition_type_tabs.dart` | Audition filter tabs |
| `error handlers/toast_widget.dart` | `HOTSnackbarWidget` snackbars |
| `profile_gate_logout_button.dart` | Profile-completion gate |

**~15 widget files have zero imports** (dead): `post_card.dart`, `video_card.dart`, `chat/message_bubble.dart` (chat uses a private inline builder instead), `chat/image_picker.dart` (fully commented), `loader_widget.dart`, `multiple_dropdown.dart`, `filter_slider.dart`, `full_screen_image_viewer.dart`, `image_upload_section.dart`, `business_contact_section.dart`, `event_selection_section.dart`, `event_questions_display_widget.dart`, `error handlers/retry_widget.dart`, all three `form_fields/` files (one of which, `form_email_field.dart`, misdeclares its class as `FormTextField` — a duplicate class name), and `profile_screen/profile_text_field.dart`. `profile_screen/top_portion.dart` is an empty file.

### 5.18 Utilities (`lib/utils/`)

| File | Purpose |
|---|---|
| `ticket_tier_utils.dart` | Tier resolution, sale windows, GST/pricing breakdown, INR formatting |
| `org_event_seat_utils.dart` | Seat map colors, 5-minute hold detection, availability, grid config, booking validation |
| `ticket_status_utils.dart` | Seat status constants (`open`/`blocked`/`booked`) |
| `user_org_event_display.dart` | Banner URL, venue line, date formatting, bookable dates |
| `org_event_responsive.dart` | Tablet/landscape breakpoints, 640px max content width |
| `event_ticket_qr_crypto.dart` | AES encrypt/decrypt of ticket QR payloads (hardcoded key; legacy zero-IV support) |
| `event_date_utils.dart` | Event-ended checks for post-event review gating |

---

## 6. Data Flow Between Modules

Typical happy path:

```
Screen (ConsumerStatefulWidget)
  → ref.read(xProvider.notifier).fetch...()
    → SomeService.method()            [static class, http.post]
      → https://houseoftalent.ecbee.net:{port}/{service}/{action}
    ← JSON parsed inside the notifier
  ← state = state.copyWith(...)       [UI rebuilds via ref.watch]
```

Common deviations from the pattern:

1. Screens read `HiveStorageService` / `SharedPreferencesHelper` directly for user ID, business type, and profile image, bypassing providers.
2. `feed_screen.dart` copies provider state into local `setState` fields rather than watching.
3. `image_upload_provider.dart` performs multipart HTTP itself, skipping the service layer.
4. `PushNotificationService` reads providers via the app-level `ProviderContainer` outside the widget tree.
5. Chat open-state is tracked in **both** `global_variables.dart` and `activeChatOrderIdProvider` (two sources of truth).
6. Cross-flow handoffs use small `StateProvider`s (e.g. `preSelectedTalentIdProvider` from talent detail → event creation).

---

## 7. Local Persistence Strategy

```
┌──────────────────────────────────────────────────────────┐
│ global_variables.dart — in-memory session flags          │
│ (isWorkMode, isTalent, isPR, userID, currentlyOpenOrderId)│
├──────────────────────────────────────────────────────────┤
│ SharedPreferencesHelper (screens/shared_preferences.dart) │
│ — legacy "*_local_storage" key names mapped onto Hive     │
├──────────────────────────────────────────────────────────┤
│ LocalStorageService — typed async wrapper over Hive       │
├──────────────────────────────────────────────────────────┤
│ HiveStorageService — Hive box "houseOfTalentBox"          │
│ (web: non-persistent in-memory Map wrapper)               │
└──────────────────────────────────────────────────────────┘
```

Stored keys include the core session (`user_id`, `login_id`, `phone_number`, `email`, `name`), role data (`business_type`, `customer_type`, `product_id`, `pr_id`, `talent_id`), profile extras (`status`, `profile_image`, `alias`, `about_me`), and flags (`has_subscription`, `has_seen_onboarding`, `work_mode_flag`). `saveUserData()` bulk-saves the login response; `clearUserData()` (logout) preserves the onboarding flag. Draft persistence is used for in-progress auditions and org registration.

Notes: on **web**, Hive init is skipped, so all "persistence" is a Map cleared on refresh. `main.dart` routes on the legacy key name `phone_number_local_storage`, which the helper maps to Hive's `phone_number` — a fragile indirection.

---

## 8. Navigation Flow

Navigation is imperative (`Navigator.push(MaterialPageRoute(...))`) with a global `navigatorKey` for notification deep-linking. Top-level flow:

```
App start
 ├── has_seen_onboarding == false → OnboardingScreen → /login
 ├── no stored phone number       → LoginScreen
 │      ├── unknown number → AccountTypeSelectionScreen → Register* → LoginScreen
 │      └── success → HomeScreen (pushAndRemoveUntil)
 └── logged in → HomeScreen (role-based tabs, §4)
        ├── Talent card → TalentDetailScreen → (Book Now) → CreateEventStep1…3
        │     → TalentSelectionScreen → ReviewEventDetailsScreen → success → Home
        ├── Concert card → UserOrgEventDetailScreen → UserEventBookingScreen
        │     → PaymentWebView → PaymentResponseScreen
        ├── Event/work detail → GroupChatOptionsScreen → ChatScreen
        ├── Header avatar → ProfileScreen → (My Profile / Plan / Settings / …)
        └── FCM tap → NotificationRouter → ChatScreen / event / audition screens
```

`MyAppRouteObserver` (a `RouteObserver`) only logs route changes. Registered named routes: `/onboarding`, `/login`, `/account-type`, `/home`.

---

## 9. Assets & Resources

- **Images:** ~70 individually registered PNG/JPG files in `assets/images/` — logos, tab icons (filled/unfilled variants), registration illustrations, placeholders, role logos, form-field icons. Registered file-by-file in `pubspec.yaml` rather than by directory.
- **Fonts:** Playpen Sans (regular) and Roboto (regular/bold/italic) in `assets/fonts/`; `google_fonts` is also used at runtime.
- **Launcher icons:** generated by `flutter_launcher_icons` from `assets/images/favicon.png` (adaptive icons, min SDK 21, notification icon).

---

## 10. External Dependencies

| Category | Packages | Usage |
|---|---|---|
| State | `flutter_riverpod` | All app state (StateNotifier pattern) |
| Networking | `http`, `socket_io_client`*, `web_socket_channel`* | REST calls; *socket packages unused |
| Firebase | `firebase_core`, `firebase_messaging`, `firebase_auth`*, `firebase_storage`*, `cloud_firestore`* | FCM push only; *auth/storage/firestore appear unused in active code |
| Storage | `hive`, `path_provider`, `path` | Local session/drafts |
| Notifications | `flutter_local_notifications` | Foreground/local display of FCM |
| Media | `image_picker`, `file_picker`, `video_player`, `video_thumbnail`, `widget_zoom`, `pinch_zoom` | Feed/profile media, uploads |
| UI | `google_fonts`, `animated_text_kit`, `pinput`, `smart_auth`, `shimmer`, `percent_indicator`, `dotted_border`, `toggle_list`, `syncfusion_flutter_sliders`, `range_slider_flutter`, `flutter_sliding_up_panel`, `visibility_detector`, `timeago`, `fluttertoast` | Various UI elements |
| Payments / web | `webview_flutter`, `url_launcher`, `android_intent_plus` | Payment WebView + UPI deep links |
| Security | `crypto`, `encrypt` | Password hashing (HMAC), ticket QR AES |
| Tickets | `qr_flutter` | QR code rendering |
| Identity | `flutter_digilocker_aadhar_pan` | DigiLocker verification (stub credentials) |
| Misc | `intl`, `permission_handler`, `flutter_sound`*, `cupertino_icons` | Formatting, permissions; *flutter_sound unused in active chat |
| Dev | `flutter_lints`, `flutter_launcher_icons` | Lints, icon generation |

---

## 11. Platform-Specific Configuration

### Android

| Setting | Value |
|---|---|
| Application ID / namespace | `com.house.of.talent` |
| Gradle | Kotlin DSL, Java 17, core-library desugaring |
| min SDK | 21 (via launcher-icons config; SDK versions delegated to Flutter) |
| Firebase | `google-services.json` present — shared project `labes-common-app-a2fa5` containing many unrelated app IDs |
| Permissions | `INTERNET`, `ACCESS_NETWORK_STATE` |
| Network | `usesCleartextTraffic="true"` + permissive `network_security_config.xml` ⚠️ |
| Signing | Release keystore `key.jks` with **plaintext passwords in `build.gradle.kts`** ⚠️ |
| Other | Portrait-only; FCM channel `default_channel`; UPI/https/geo intent queries; duplicate `MainActivity.kt` in a stale package `com.house.of.house_of_talent` |

### iOS

| Setting | Value |
|---|---|
| Bundle ID | `com.house.of.talent`; display name "House of Talent" |
| Platform | iOS 13.0 (Podfile) |
| Firebase | `GoogleService-Info.plist` present |
| Permissions | Photo library usage description; `remote-notification` background mode |
| Other | Portrait (iPad allows landscape); UPI/payment app query schemes |

### Web / Desktop

Minimal web scaffold only (title still says `house_of_talent_new`); no desktop platform folders. Hive persistence is non-functional on web (in-memory only).

---

## 12. Potential Issues & Code Smells

### Security (highest priority)

| # | Issue | Location |
|---|---|---|
| 1 | Release keystore + plaintext store/key passwords committed | `android/app/build.gradle.kts`, `android/app/key.jks` |
| 2 | Hardcoded AES-256 ticket-QR key (`1234…12`) | `lib/config/primary_config_data.dart` |
| 3 | Weak password hashing — HMAC-SHA256 with a fixed `[0..15]` salt | `lib/services/encryption_service.dart` |
| 4 | Cleartext HTTP permitted for all domains | `AndroidManifest.xml`, `network_security_config.xml` |
| 5 | No transport auth (no tokens/headers) — identity via body fields | all services |
| 6 | Firebase project shared with unrelated apps | `google-services.json` |
| 7 | DigiLocker placeholder credentials shipped | `verify_identity_screen.dart` |

### God files / monoliths

`create_audition_screen.dart` (4,537), `feed_screen.dart` (3,465), `create_event_screen.dart` (2,870), `chat_screen.dart` (2,649), `home_screen.dart` (2,449), `complete_profile_personal_info_screen.dart` (2,365), `register_organization_screen.dart` (2,190), plus ~10 more files over 1,200 lines. Several embed multiple full screens in one file (`create_audition_screen`, `profile_screen`, `talent_auditions_screen`, `pr_work_screen`).

### Duplication

- Three ~950-line near-identical registration screens (User/Talent/PR).
- `my_talent_works.dart` is ~90% a copy of `talent_work_screen.dart`.
- `_RejectEventModal` duplicated in 3 files; `_RightOnlyRangeThumbShape` in 2.
- Event-list parsing repeated across 4 notifiers (`events_providers.dart`, `home_providers.dart`).
- Event submit logic duplicated (`review_event_details_screen.dart` vs unused `EventFlowHelpers.submitEventRequest`).
- `_mapApiPostToFeedPost` exists in both `feed_screen.dart` and `feed_posts_provider.dart`.
- `order_service.dart` vs `order_services.dart`; `ManagerService.getAllManagersDuplicate` is an intentional duplicate.
- Duplicate class names: `EventModel` ×3, `SubscriptionPlan` ×2, `CategoryModel` ×2, `FormTextField` ×2.

### Dead / incomplete code

- ~10 unconsumed providers; `user_type_provider.dart` never exports its provider (and has broken init logic).
- 4 fully commented-out chat screens; group-chat service has no UI; Socket.IO stub with placeholder URL; `HttpLogger` and `UserTypeService` never imported.
- ~15 widget files with zero imports; `profile_screen/top_portion.dart` is empty.
- **Mock submits:** `ReviewTalentScreen` and `ReviewCustomerScreen` build payloads but never call the API.
- Stubs: Favorites menu no-op, "Your Managers" quick action no-op, `org_event_created` notification routes to a SnackBar, hardcoded seed manager names, `loginUsingOtp` never called, orphaned `create_layout_screen.dart`.

### API / data-layer issues

- `editEvent = ":6554/event/update"` — malformed URL (leading colon).
- Inconsistent hardcoded `user_id` values across services (`23` in config, `17`, `1` elsewhere).
- Client-side `message_id` assignment and full-array read-modify-write for chat and feed interactions — race-prone.
- `ChatScreen` filters loaded messages only by `is_private_chat`, not `chat_type`.
- No shared HTTP client/interceptors; error handling inconsistent (swallow / print / rethrow); heavy `print` logging of full payloads.
- `ValidationService.validateEmail` accepts empty strings; `UpdaterService` ignores its `age` parameter.

### Architecture / state

- Mutable globals (`global_variables.dart`) duplicate provider state (chat open-order tracked in two places).
- Session state split across Hive, `SharedPreferencesHelper` (legacy key-name mapping), `LocalStorageService`, and globals; routing in `main.dart` bypasses Riverpod entirely.
- `feed_screen` mirrors provider state into `setState`; many screens use `ref.read` + imperative updates rather than watching.
- Providers colocated inconsistently (in `lib/providers/`, screen files, a service file, and a model file).
- `ProviderContainer` never disposed; no `autoDispose` usage.
- README/web title still carry the boilerplate/old project name; `.gitignore` does not exclude `key.jks` or `google-services.json`.

---

## 13. Suggestions for Improvement & Refactoring

Ordered roughly by impact:

1. **Rotate and externalize secrets.** Move keystore passwords to `key.properties`/env (git-ignored), rotate the committed keystore, replace the hardcoded ticket-QR AES key with a server-provisioned key, and adopt real password hashing (bcrypt/argon2 server-side; at minimum per-user salts).
2. **Introduce a shared HTTP client.** One `ApiClient` with base-URL construction, JSON envelope handling (`success`/`result.data`), logging, timeouts, and unified error types. This removes ~20 copies of POST boilerplate and fixes the `editEvent` URL bug and the inconsistent `user_id` values in one place.
3. **Add server-side auth.** Issue a session/JWT token at login and send it in headers; stop trusting client-supplied IDs.
4. **Split the god files.** Extract embedded sub-screens (audition role screens, `SettingsScreen`, `MyPrScreen`, `PostPage`) into their own files; break wizards into per-step widgets. Target: no file over ~600 lines.
5. **Deduplicate registration** into a single parameterized flow (role config object), and merge `my_talent_works.dart` with `talent_work_screen.dart` behind a role parameter.
6. **Consolidate state management.** Delete the ~10 dead providers, replace `global_variables.dart` with the existing providers, centralize the session in one auth provider used by `main.dart` routing, and make `feed_screen` watch `feedPostsProvider` instead of mirroring it.
7. **Fix functional gaps:** wire up the review submissions (`ReviewTalentScreen`, `ReviewCustomerScreen`), the `org_event_created` notification route, and either remove or finish group chat, Socket.IO, DigiLocker, and Favorites.
8. **Make chat robust:** filter by `chat_type` on load, move `message_id` assignment server-side, and switch to append-only message endpoints instead of full-array rewrites (same for feed likes/comments).
9. **Clean the tree:** delete the ~15 unused widgets, 4 commented chat screens, `HttpLogger`, `UserTypeService`, `create_layout_screen.dart`; move misplaced widget files out of `services/`; consolidate the three `EventModel` classes and move `TalentModel` into `lib/models/`.
10. **Adopt a router** (GoRouter) for declarative navigation and deep links — this would also simplify `NotificationRouter`.
11. **Platform hygiene:** remove the stale `MainActivity` package, disable cleartext traffic (or scope it to specific hosts), git-ignore signing/Firebase files, update the README, and consider a dedicated Firebase project.
12. **Testing:** the project has no meaningful tests. Start with unit tests for utils (`ticket_tier_utils`, `event_ticket_qr_crypto`, seat utils) and the new `ApiClient`, then notifier tests.

---

## 14. Overall Project Summary

House of Talent is a feature-rich, four-role talent marketplace built with Flutter and Riverpod against a custom port-per-microservice REST backend, with Firebase used solely for push notifications. Functionally it covers a wide surface: talent discovery and booking, org-run auditions and seated concert ticketing (with a genuinely well-factored interactive seat editor), a social feed, order-scoped chat, subscriptions, and a WebView/UPI payment flow.

Architecturally, the codebase shows a project that grew fast: a reasonable layered intent (screens → providers → services → API) is undermined by very large monolithic screen files (several 2,000–4,500 lines), heavy duplication (registration screens, PR/talent work screens, event parsing), a significant amount of dead or commented-out code (unused providers, chat screens, widgets, sockets), and parallel state systems (Riverpod, Hive, legacy wrappers, and mutable globals). The most urgent items are security-related: committed signing credentials, a hardcoded AES key, weak client-side password hashing, and an unauthenticated API trust model.

The good news is that the fixes are largely mechanical and incremental: a shared HTTP client, secret externalization, file splitting, and dead-code removal would substantially improve maintainability without changing product behavior. The seat-grid editor, shimmer loading states, notification deep-link router, and the draft-persistence patterns in the org wizards are solid foundations to build on.

---

*Document generated from static analysis of the repository. Line counts are approximate and reflect the codebase at the time of analysis.*
