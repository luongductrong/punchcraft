# Flutter Development Rules for Punchcraft

These rules apply when agents add or edit Flutter and Dart code in this repository. Read `pubspec.yaml`, `analysis_options.yaml`, and the relevant code before choosing where code belongs or adding a dependency. Apply the rules to the area you are working on and preserve the existing structure outside the scope of the change.

## Feature-first organization

Organize code by business feature, then by responsibility within each feature. Each feature owns its screens, state, and data access code. Create a directory when there is a file to put in it. A screen with only local state can start as a single file.

The tree below shows where code can go in a feature that uses an API. `training` is an example feature name.

```text
lib/
├── main.dart
├── app/                            # App initialization, routing, dependency wiring
├── core/
│   └── network/                    # HTTP transport and shared request policies
├── shared/
│   ├── widgets/                    # Shared, feature-independent widgets
│   ├── theme/                      # Theme and design tokens
│   └── formatting/                 # Shared formatting functions
└── features/
    └── training/
        ├── presentation/
        │   ├── training_screen.dart
        │   ├── training_view_model.dart
        │   └── widgets/
        │       └── training_card.dart
        ├── data/
        │   ├── training_repository.dart
        │   └── remote/
        │       ├── training_api.dart
        │       └── training_dto.dart
        └── domain/
            └── training_session.dart
```

`main.dart` is the entry point. Put app-wide configuration and dependency creation in `app/` when initialization needs to be split out. Keep HTTP transport in `core/` and shared components in `shared/`. Both depend only on feature-independent code.

Flutter recommends separating the UI and data layers. Punchcraft applies that boundary within each feature to keep code for related changes in one place. [Flutter App Architecture](https://docs.flutter.dev/app-architecture/guide) · [Compass case study](https://docs.flutter.dev/app-architecture/case-study)

## Where code belongs

| What you are writing | Where it goes | Rule |
| --- | --- | --- |
| Feature screen | `features/<feature>/presentation/` | Compose the UI, read state, forward user events to the layer that handles them, and perform UI effects such as navigation. |
| Widget for one screen or feature | In the screen file or in the feature's `presentation/widgets/` | Keep a private widget in the screen file if only one screen uses it and the extracted widget is short. Move it to a separate file when the component has a clear responsibility, needs its own tests, or is reused within the feature. |
| Shared widget | `shared/widgets/` | Move a widget here when multiple features need the same behavior or the widget belongs to the design system. Pass data and callbacks through the constructor. |
| Helper function or extension | Near its callers or in a purpose-specific directory such as `shared/formatting/` | Name it after what it does, such as `formatSessionDuration`. Keep a function private if only one Dart library calls it. For shared helpers, pass required inputs such as the locale and prefer pure functions. |
| Theme, colors, typography | `shared/theme/` | Use the existing theme or tokens when screens need consistent styling. |
| State and presentation logic | `presentation/`, next to the screen | Follow the existing naming and state management conventions. For a new feature without an established convention, use the `_view_model.dart` suffix when a screen needs to coordinate data or asynchronous operations. |
| Repository | `features/<feature>/data/` | Provide a data API for callers of the feature. Coordinate remote and local sources, manage caching, and map DTOs to application models as needed. |
| Endpoints, DTOs, storage access | The feature's `data/remote/` or `data/local/` | The service knows the paths, parameters, schema, and conventions of the data source. A DTO represents the format used to exchange data with that source. |
| Business models and use cases | `features/<feature>/domain/` | Use this directory for models independent of the UI and storage schema or for business logic that is complex, reused, or coordinates multiple repositories. Keep it in pure Dart. |
| Shared HTTP client and middleware | `core/network/` | Reuse the transport across features. Put individual endpoints in the feature's `data/remote/`. |

Keep code with its owner until there is a clear reason to share it. Name directories after a specific responsibility. Avoid catch-all directories such as `common/`, `helpers/`, or `utils/` and files such as `constants.dart` that hold constants from multiple features. Endpoint constants belong in the API service. Business calculation rules belong to the feature that owns them.

## App colors and text

- Define app-owned Flutter colors in [`lib/shared/theme/app_theme.dart`](lib/shared/theme/app_theme.dart), including fallback palettes and colors for specific UI states. In widgets, read colors from the active `ColorScheme` or a named semantic color in a theme extension. Use the same approach for colors used by a single widget.
- Define all app-owned Flutter text shown or read to users in [`lib/shared/l10n/app_strings.dart`](lib/shared/l10n/app_strings.dart). This includes titles, labels, tooltips, hints, accessibility text, and user-facing errors from validation, repositories, or API services. Use `AppStrings` constants for fixed text and small methods for messages with parameters. Keep the catalog in plain Dart.

## Dependency direction and state

- The default call flow is `Screen → ViewModel → Repository → Service → HTTP client or local source`. When there is a use case, put it between the ViewModel and the Repository. Widgets render the state they receive and send events to the layer that owns it.
- Keep data-layer code independent of widgets. ViewModels can use the project's state management mechanism, but they receive data through dependencies and operate independently of `BuildContext`. Opening dialogs, showing snackbars, and navigating belong in the UI layer.
- When two features need the same data, reuse the model and repository through the owning feature's public API. Avoid importing another feature's internal widgets, ViewModels, DTOs, or services, and avoid circular dependencies. Put cross-feature orchestration where that flow is owned.
- Pass repositories, services, and clients through constructors. Create them during app initialization or feature wiring according to their lifecycle. Reuse the existing dependency injection mechanism. Introduce an abstraction when you need to swap implementations, substitute a fake, or expose a boundary between features.
- Use `setState` for short-lived UI state owned by a single widget, such as whether a card is expanded. Move state shared within a screen or logic for asynchronous operations into a ViewModel as needed. Represent loading, populated, empty, and error states explicitly according to the screen's behavior. Prefer immutable state when exposing it to consumers.

[Flutter Architecture Recommendations](https://docs.flutter.dev/app-architecture/recommendations) · [Flutter Dependency Injection Case Study](https://docs.flutter.dev/app-architecture/case-study/dependency-injection)

## Widgets and lifecycle

- Keep `build()` focused on rendering the UI. Trigger the initial load according to the screen or state manager's lifecycle. Refresh data through an explicit action. Avoid starting a new request or subscription on every rebuild.
- Prefer small widgets with focused responsibilities. When extracting a distinct UI component, use a widget class instead of a function that returns a `Widget`. Use `StatelessWidget` and `const` constructors when appropriate.
- Release controllers, listeners, and subscriptions owned by an object when its lifecycle ends. After `await`, check `context.mounted` before using `BuildContext` and check `mounted` before calling `setState` on a `State` object.

[Flutter Performance Best Practices](https://docs.flutter.dev/perf/best-practices) · [BuildContext.mounted](https://api.flutter.dev/flutter/widgets/BuildContext/mounted.html) · [State.dispose](https://api.flutter.dev/flutter/widgets/State/dispose.html)

## HTTP and error handling

1. Initialize the client with environment configuration and reuse it for an appropriate lifetime. The component that creates the client is responsible for closing or disposing of it if the library requires it. Put the base URL, timeouts, shared headers, and the shared mechanism for attaching authentication credentials in configuration or the transport layer.
2. The feature's API service builds endpoint requests, handles status codes according to the API contract, and decodes payloads into typed data. The repository maps data to application models when the structures differ and translates expected errors into types that callers can handle.
3. The ViewModel translates results into UI state. Show appropriate messages to the user. Keep raw responses and HTTP library exceptions in the data layer. Exclude tokens, identifying information, and sensitive content from logs.
4. Automatically retry only operations that the API contract guarantees are safe to repeat. Limit retry attempts and avoid duplicate writes when a request times out. If loads can overlap, cancel stale requests or ignore their results when they no longer match the current state.
5. Use the existing HTTP client if it meets the requirements. When the project first needs HTTP, choose a client based on those needs and pass it through the constructor so a fake can replace it in tests. Use the chosen error representation consistently, such as typed exceptions or `Result`.

[Flutter Networking Cookbook](https://docs.flutter.dev/cookbook/networking/fetch-data) · [Mock HTTP Dependencies](https://docs.flutter.dev/cookbook/testing/unit/mocking) · [Flutter Result Pattern](https://docs.flutter.dev/app-architecture/design-patterns/result)

## Dart conventions and checks

- Use `lowercase_with_underscores` for files and directories, `UpperCamelCase` for types, and `lowerCamelCase` for variables, functions, and constants. Prefer names that describe the role, such as `training_screen.dart`, `training_api.dart`, and `training_repository.dart`.
- Follow the existing lint rules. For new files, prefer relative imports between files within `lib/` as described in Effective Dart and use `package:punchcraft/...` for imports of `lib/` code from `test/`. Export only the types that callers outside the feature need.
- Mirror the source layout for new tests under `test/`, for example `test/features/training/presentation/training_view_model_test.dart`. Use unit tests for logic and error mapping, widget tests for rendering and interaction, and integration tests for important flows that span layers. Use a fake repository or client so unit and widget tests run independently of the server.
- When editing Dart, format the changed files with `dart format`, run `flutter analyze`, and run `flutter test` for the relevant scope. For changes affecting multiple features or shared infrastructure, run the full test suite if the environment supports it. Report any checks you could not run and why.

[Effective Dart Style](https://dart.dev/effective-dart/style) · [Effective Dart Usage](https://dart.dev/effective-dart/usage) · [Flutter Testing](https://docs.flutter.dev/testing/overview) · [Flutter CLI](https://docs.flutter.dev/reference/flutter-cli) · [Dart Formatter](https://dart.dev/tools/dart-format)

## Looking up documentation

<!-- context7 -->
Use Context7 MCP to look up current documentation when work involves an API, configuration, migration, setup, or use of a library, framework, SDK, CLI, or cloud service. Prefer Context7 for library documentation. Skip it for refactoring, writing scripts from scratch, debugging business logic, code review, and general programming concepts.

1. Call `resolve-library-id` with the library name and the full question. If the user supplies an exact ID in `/org/project` format, use that ID.
2. Select a result based on its name, relevance, example coverage, and source reputation. Rephrase the query if the results are unsuitable. Select documentation for the specified version.
3. Call `query-docs` with the selected ID and the full question, then use the returned documentation to implement the change or answer the question.
<!-- context7 -->
