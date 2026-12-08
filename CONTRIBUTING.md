# Contributing Guide – College Buddy

Welcome to the **College Buddy** engineering team! This guide explains the repository conventions, design tokens, role system, and the step-by-step process for teammates adding new features.

---

## 🏛️ Core Principles

1. **Structure over Speed:** Three teammates build on this foundation. Clean boundaries and consistent conventions take priority over shortcuts.
2. **RLS First:** UI gates (`RoleGate`) are for user convenience only. All permissions and security rules MUST be enforced by PostgreSQL Row Level Security (RLS) policies in Supabase.
3. **No Secrets in Code:** Never commit `.env` files, Supabase `service_role` keys, or sensitive API keys. Use `AppEnv` and `.env.example`.
4. **Shared Tokens Only:** Do NOT hardcode colors or arbitrary padding numbers. Always import `package:college_buddy/core/constants/design_tokens.dart`.
5. **No Ad-Hoc Packages:** Consult the tech lead before adding any dependency outside the approved stack (`flutter_riverpod`, `go_router`, `supabase_flutter`, `flutter_dotenv`).
6. **Explicit Foreign-Key Hints in PostgREST:** When embedding `profiles(...)` (or any table with multiple FKs or M2M join tables like `posts` or `club_members`), always specify the FK constraint name (e.g., `profiles!posts_author_id_fkey(full_name)` or `profiles!club_members_user_id_fkey!inner(full_name)`) to prevent `PGRST201` ambiguity errors.
7. **Role Login Separation:** Official role accounts sign in via `RoleLoginForm` → `AuthController.signInWithRoleId` → `RoleIdMapper` (`@roles.collegebuddy.vnit`). Never hardcode role IDs, passwords, or role lists in Dart, and never log or print passwords or mapped role emails.

---

## 📁 Directory Structure & Layering

Every feature belongs in `lib/features/<feature_name>/` and follows the domain/data/presentation separation:

```text
lib/features/<feature_name>/
├── data/                         # Data sources and repositories communicating with Supabase
│   └── <feature>_repository.dart
├── domain/                       # Pure Dart data models & entities (no Flutter UI dependencies)
│   └── <model>_model.dart
└── presentation/
    ├── controllers/              # Riverpod StateNotifier / AsyncNotifier controllers
    │   └── <feature>_controller.dart
    ├── screens/                  # Full-screen pages
    │   └── <feature>_screen.dart
    └── widgets/                  # Feature-specific reusable UI components
        └── <feature>_card.dart
```

---

## 🚀 How to Add a New Feature Module (Step-by-Step)

For example, when Member 2 starts **Part 2 (Main Page)** or Member 3 starts **Part 3 (Communities)**:

### 1. Create the Feature Folder
Create the directory structure under `lib/features/<feature_name>/`:
```bash
mkdir -p lib/features/<feature_name>/{data,domain,presentation/controllers,presentation/screens,presentation/widgets}
```

### 2. Define Data Models
Create immutable data models in `domain/` with `fromJson` and `toJson`:
```dart
class PostModel {
  const PostModel({required this.id, required this.title, required this.body});
  final String id;
  final String title;
  final String body;

  factory PostModel.fromJson(Map<String, dynamic> json) => ...;
}
```

### 3. Create the Repository in `data/`
Communicate with Supabase using `supabaseClientProvider`:
```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';

final postRepositoryProvider = Provider<PostRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return PostRepository(supabase);
});
```

### 4. Build Riverpod Controllers in `presentation/controllers/`
Manage async state (loading, error, data) with Riverpod:
```dart
final postsListProvider = FutureProvider<List<PostModel>>((ref) async {
  return ref.watch(postRepositoryProvider).fetchApprovedPosts();
});
```

### 5. Build the UI in `presentation/screens/`
- Import design tokens: `import 'package:college_buddy/core/constants/design_tokens.dart';`
- Reuse core widgets: `AppButton`, `AppTextField`, `LoadingView`, `ErrorView`, `EmptyView`.
- Gate role-specific actions with `RoleGate`:
```dart
RoleGate(
  allowedRoles: [AppRole.councilMember],
  child: ApproveButton(onPressed: () => ...),
)
```

### 6. Register Routes in `lib/core/router/`
1. Add the path constant to `lib/core/router/app_routes.dart`:
   ```dart
   static const String postDetails = '/post/:id';
   static const String editProfile = '/profile/edit';
   ```
2. Add the `GoRoute` in `lib/core/router/app_router.dart`:
   ```dart
   GoRoute(
     path: AppRoutes.postDetails,
     builder: (context, state) => PostDetailsScreen(id: state.pathParameters['id']!),
   ),
   ```

---

## 🎨 Design Tokens Cheatsheet

Always import:
```dart
import 'package:college_buddy/core/constants/design_tokens.dart';
```

| Token Class | Available Tokens |
| :--- | :--- |
| **`AppColors`** | `primary`, `primaryLight`, `primaryDark`, `secondary`, `success`, `error`, `warning`, `info`, `surfaceLight`, `surfaceDark`, `textPrimaryLight`, `textPrimaryDark`, etc. |
| **`AppSpacing`** | `xxs` (4), `xs` (8), `sm` (12), `md` (16), `lg` (20), `xl` (24), `xxl` (32)<br>`radiusSm` (8), `radiusMd` (12), `radiusLg` (16), `radiusFull` (999)<br>`gapH8`, `gapH16`, `gapH24`, `gapW8`, `gapW16`, `screenPadding` |
| **`AppTextStyles`** | `displayLarge`, `displayMedium`, `titleLarge`, `titleMedium`, `titleSmall`, `bodyLarge`, `bodyMedium`, `bodySmall`, `labelLarge`, `labelMedium`, `labelSmall` |

---

## 👮 Roles & Permissions

Use `AppRole` enum and `currentUserRolesProvider`:
- Roles: `student`, `clubMember`, `classRep`, `sportsSecretary`, `councilMember`, `admin`.
- Helper checks:
  - `rolesState.hasRole(AppRole.councilMember)`
  - `rolesState.isCouncilMember`
  - `rolesState.isClassRepOf(classId)`
  - `rolesState.isAdmin`
- In UI, wrap with `RoleGate`:
  ```dart
  RoleGate(
    allowedRoles: [AppRole.classRep],
    scopeId: userClassId,
    child: CreateAnnouncementButton(),
  )
  ```

---

## ✅ Quality Checklist Before Committing

Before creating a pull request, run:
```bash
# 1. Run static analysis (zero issues allowed)
flutter analyze

# 2. Run test suite
flutter test
```
All PRs touching `lib/core/`, RLS migrations, or database schemas require review by the Tech Lead.
