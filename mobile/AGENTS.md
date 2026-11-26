# AGENTS.md

## Hierarchy
* **Explicit hierarchy:** Explicit task instructions > AGENTS.md > existing project conventions > general Dart/Flutter conventions.

## Interaction Guidelines
* **Formatting:** Use the `dart_format` tool to ensure consistent code formatting.
* **Fixes:** Use the `dart_fix` tool to automatically fix many common errors, and to help code conform to configured analysis options.

## Project Structure
* **Standard Structure:** Assumes a standard Flutter project structure with `lib/main.dart` as the primary application entry point.
* **Composition over Inheritance:** Favor composition for building complex widgets and logic.
* **Avoid being repetitive:** Similar Flutter widgets should be shared accros the codebase, by putting them inside `lib/design/widgets` (or a subfolder).
* **Widgets are for UI:** Everything in Flutter's UI is a widget. Compose complex UIs from smaller, reusable widgets.
* **Immutability:** Prefer immutable data structures. Widgets (especially `StatelessWidget`) should be immutable.
* **State Management:** Separate ephemeral state and app state. Use Riverpod for app state to handle the separation of concerns.
* **Logical Layers:** Organize the project into logical layers:
  * Presentation (widgets, screens).
  * Domain (business logic classes).
  * Data (model classes, API clients).
  * Core (shared classes, utilities, and extension types).
* **Feature-based Organization:** Organize code by feature, where each feature has its own presentation, domain, and data subfolders. This improves navigability and scalability.

## Data Flow
* **Data Structures:** Define data structures (classes) to represent the data used in the application.
* **Data Abstraction:** Abstract data sources (e.g., API calls, database operations) using Repositories/Services to promote testability.

## Code Quality
* **General guideline:** the app code structure must stay organized, clear, optimized and maintainable.
* **Code structure:** Adhere to maintainable code structure and separation of concerns (e.g., UI logic separate from business logic).
* **Naming conventions:** Avoid abbreviations and use meaningful, consistent, descriptive names for variables, functions, and classes.
* **Conciseness:** Write code that is as short as it can be while remaining clear.
* **Simplicity:** Write straightforward code. Code that is clever or obscure is difficult to maintain.
* **Error Handling:** Anticipate and handle potential errors. Don't let your code fail silently.
* **Styling:**
  * Classes should use `PascalCase`.
  * Members/variables/functions/enums should use `camelCase`.
  * Files should use `snake_case`.
  * Constructors parameters should be named, and must have a trailing comma to ensure proper multiline formatting. Super parameters should go first.
  * You should prefer shorthands with constructors (eg `.zero` instead of `EdgeInsets.zero`, `.center` instead of `Alignment.center`). It improves readability and may reduce imports count.
* **Typing:**
  * Local variables should always be typed, unless special needs. They should be final.
  * Lambda parameters should not be typed.
  * Maps, sets, lists literals should not be typed, unless needed.

## Dart Best Practices
* **Async/Await:** Ensure proper use of `async`/`await` for asynchronous
  operations with robust error handling.
  * Use `Future`s, `async`, and `await` for asynchronous operations. Avoid using `unawaited`.
  * Use `Stream`s for sequences of asynchronous events.
* **Null Safety:** Write code that is soundly null-safe. Leverage Dart's null safety features. Avoid `!` unless the value is guaranteed to be non-null.
* **Switch Statements:** Prefer using exhaustive `switch` statements or expressions, which don't require `break` statements.
* **Exception Handling:** Use `try-catch` blocks for handling exceptions, and use exceptions appropriate for the type of exception. Use custom exceptions for situations specific to your code.
* **Arrow Functions:** Use arrow syntax for simple one-line functions.

## Flutter Best Practices
* **Immutability:** Widgets (especially `StatelessWidget`) are immutable; when the UI needs to change, Flutter rebuilds the widget tree.
* **Composition:** Prefer composing smaller widgets over extending existing ones. Use this to avoid deep widget nesting.
* **Private Widgets:** Use small, private `Widget` classes instead of private helper methods that return a `Widget`.
* **Build Methods:** Break down large `build()` methods into smaller, reusable private Widget classes.
* **List Performance:** Use `ListView.builder` or `SliverList` for long lists to create lazy-loaded lists for performance.
* **Isolates:** Use `compute()` to run expensive calculations in a separate isolate to avoid blocking the UI thread, such as JSON parsing.
* **Const Constructors:** Use `const` constructors for widgets and in `build()` methods whenever possible to reduce rebuilds.
* **Build Method Performance:** Avoid performing expensive operations, like network calls or complex computations, directly within `build()` methods.

## Comments
* **Document:** You should always document public and private members, functions, constructors. You don't need to document what's been overridden as it's already documented in the parent.
  * **`dartdoc`:** Write `dartdoc`-style comments for all public APIs.
  * **Use `///` for doc comments:** This allows documentation generation tools to pick them up.
  * **Document for the user:** Write documentation with the reader in mind. If you had a question and found the answer, add it to the documentation where you first looked. This ensures the documentation answers real-world questions.
  * **Start with a single-sentence summary:** The first sentence should be a concise, user-centric summary ending with a period.
  * **Separate the summary:** Add a blank line after the first sentence to create a separate paragraph. This helps tools create better summaries.
  * **Avoid redundancy:** Don't repeat information that's obvious from the code's context, like the class name or signature.
* **Comments:** Write clear comments for complex or non-obvious code. Avoid over-commenting.
* **Consistency is key:** Use consistent terminology throughout your documentation.
* **Be brief:** Write concisely.
* **Avoid jargon and acronyms:** Don't use abbreviations unless they are widely understood.
* **Use Markdown sparingly:** Avoid excessive markdown and never use HTML for formatting.
* **Use backticks for code:** Enclose code blocks in backtick fences, and specify the language.
* **Place doc comments before annotations:** Documentation should come before any metadata annotations.

## Localization
* **Use `slang`:** Use the `slang` tool to generate localization files.
* **Separate files:** Translations live in `lib/i18n/[locale]/[file].i18n.json`. Be coherent with the file structure and what you're translating.

## Accessibility (A11Y)
* **Check for what's handled by ForUI:** ForUI is accessible by design and has many accessibility features. Before wrapping every widget with a `Semantics`, ensure that it's not redundant with what ForUI already handles.

## Package Management
* **Pub Tool:** To manage packages, use the `pub` tool, if available.
* **External Packages:** If a new feature requires an external package, identify the most suitable, stable and maintained package from pub.dev.
* **Adding Dependencies:** To add a regular dependency, run `flutter pub add <package_name>`.
* **Adding Dev Dependencies:** To add a development dependency, run `flutter pub add dev:<package_name>`.
* **Dependency Overrides:** To add a dependency override, run `flutter pub add override:<package_name>:1.0.0`.
* **Removing Dependencies:** To remove a dependency, run `dart pub remove <package_name>`.

## Logging
* **Structured Logging:** Use the `log` function from `dart:developer` for structured logging that integrates with Dart DevTools.

## Testing
* **Running Tests:** To run tests, use `flutter test`.
* **Unit Tests:** Use `package:test` for unit tests.
* **Widget Tests:** Use `package:flutter_test` for widget tests.
* **Integration Tests:** Use `package:integration_test` for integration tests.
* **Assertions:** Prefer using `package:checks` for more expressive and readable assertions over the default `matchers`.
* **Convention:** Follow the Arrange-Act-Assert (or Given-When-Then) pattern.
* **Unit Tests:** Write unit tests for domain logic, data layer, and state management.
* **Widget Tests:** Write widget tests for UI components.
* **Integration Tests:** For broader application validation, use integration tests to verify end-to-end user flows.
* **integration_test package:** Use the `integration_test` package from the Flutter SDK for integration tests. Add it as a `dev_dependency` in `pubspec.yaml` by specifying `sdk: flutter`.
* **Mocks:** Prefer fakes or stubs over mocks. If mocks are absolutely necessary, use `mockito` to create mocks for dependencies.
* **Coverage:** Aim for high test coverage. Changes to domain logic, repositories, parsing or state behavior must include/update tests; pure visual changes do not require tests unless behavior changes.

## Visual Design & Theming
* **UI Framework:** ForUI is the design system. No Material component is used where ForUI provides one.
* **UI Design:** Build beautiful and intuitive user interfaces that follow modern design guidelines.
* **Centralized Theme:** The ForUI theme lives in `lib/design/theme/app_theme.dart`. All global customizations should go there.
* **Component Themes:** Use specific theme properties to customize the appearance of individual components.
* **Custom Fonts:** For custom fonts, use the `google_fonts` package. Define a `TextTheme` in `lib/design/theme/app_theme.dart` to apply fonts consistently.
* **Responsiveness:** Use `LayoutBuilder` or `MediaQuery` to create responsive UIs. Avoid `MediaQuery.of` and use `MediaQuery.sizeOf` (depending on what you want to get) instead.
* **Text:** Use `context.theme.typography` for text styles. `context.theme.typography.display` for display texts and `context.theme.typography.body` for body texts.

## Code Generation
* **Code Generation Tasks:** Use `build_runner` for all code generation tasks, such as for `copy_with_extension_gen`.
* **Running Build Runner:** After modifying files that require code generation, run the build command: `dart run build_runner build --delete-conflicting-outputs`.

## How to apply these instructions
* These rules apply to new and modified code.
* Do not refactor unrelated existing code solely to satisfy this file unless explicitly asked.
* When asked to bring the existing codebase into compliance, first identify violations and prioritize architectural/project-specific rules over stylistic cleanup.
* Preserve existing behavior unless the task explicitly requires a behavior change.
* Prefer the smallest coherent change that fully satisfies the task.

## Validation
* **At the end of a task:** Format, analyze and test.
  1. Run `dart format` to format modified Dart files.
  2. Run `dart analyze`.
  3. Run the tests relevant to the changed code.
  4. Run code generation when generated inputs changed.
  5. Do not consider the task complete while newly introduced analyzer errors or test failures remain.
