# CSC661 Lunari — 10-Minute Presentation Script

## 0:00–0:45 — Introduction

[Show the title screen.]

Good day. My name is **Siti Maisarah**, and this is my CSC661 project: **Lunari**, a personal journaling app built with Flutter and Firebase.

The app helps users record and organize private diary entries. Two advanced features I will demonstrate are **voice-to-text diary entry**, which lets a user dictate instead of typing, and **biometric unlock**, which adds a local identity check without storing the user's Firebase password on the device. The app also includes mood tracking, photo memories, search, location and weather information, and a trash area for deleted entries.

## 0:45–3:00 — App Demonstration

[Open the login screen.]

I’ll begin by signing in with an email and password. A user can optionally enable biometric unlock on this device. The app authenticates with Firebase first, then asks the operating system to verify the user before saving the biometric preference. The password itself is never persisted. On a later launch, biometric unlock verifies access to the existing Firebase session; it does not pretend that a fingerprint is a Firebase password.

[Sign in, then open the diary screen.]

The diary screen shows the current weather and approximate coordinates when location access is available. To create an entry, I select a mood, optionally attach a photo from the gallery, and tap the microphone. I can dictate a short note, review the recognized text, and save it. Each entry records its mood, description, date, optional photo, and available location and weather details.

[Create an entry using voice input.]

Entries and their photos appear in the list. I can search by mood or description, open an entry to review its photo memory, edit it, or move it to the trash. Mood statistics summarize the entries by feeling. The bottom navigation also opens the profile and trash screens. These workflows make the app useful for both quick journaling and reviewing patterns over time.

[Search, edit, and move an entry to trash. Show the trash screen if time allows.]

## 3:00–7:30 — Code Walkthrough

[Show the project folders.]

The refactor separates the application into presentation, state management, repositories, and a model. The UI sends user actions to Cubits. Cubits coordinate work and emit states. Repositories handle Firebase operations. Dependency injection supplies the repositories and Cubits, so widgets do not construct Firebase services themselves.

[Open `lib/models/diary_entry.dart`.]

`DiaryEntry` is the domain model. It contains the document ID, user ID, mood, description, creation time, location, weather, and optional deletion time. `fromJson` accepts Firestore timestamps and JSON date strings, while `toJson` creates a serializable map. Equatable gives the model value equality, which also makes state comparisons and tests predictable.

[Open `lib/data/repositories/auth_repository.dart`.]

`AuthRepository` wraps Firebase Authentication and local authentication. Email sign-in and account creation go through Firebase Auth. The repository never saves a password. Secure storage holds only the biometric-unlock preference. Biometric access is allowed only when a Firebase user session already exists and the user has opted in. Signing out clears that preference.

[Open `lib/data/repositories/diary_repository.dart`.]

`DiaryRepository` owns Firestore access for the `diaries` and `deleted_diaries` collections. It filters queries by the signed-in user, converts Firestore snapshots into `DiaryEntry` objects, and checks ownership before updates and deletes. Moving an entry to trash and restoring it use transactions so the copy and removal happen together. Firestore security rules provide the final server-side ownership check; client checks alone are not a security boundary.

[Open the Cubit and state files.]

`AuthCubit` exposes initial, loading, success, and error states. The login page reacts to those states using `BlocBuilder` and `BlocListener`, rather than calling Firebase directly or managing a large set of widget state.

`DiaryCubit` exposes initial, loading, loaded, and error states. It fetches entries from the repository, keeps the entry stream active for updates, applies search to the loaded list, and calls the repository for create, update, and trash operations. After a successful mutation, it refreshes the entries and emits a success message. Failures are emitted as error states for the UI to show.

[Show `lib/di/service_locator.dart` and `lib/main.dart`.]

The service locator registers Firebase instances and repositories, then creates Cubits with their repository dependencies. `main.dart` initializes Firebase and the locator before building the app. A `MultiBlocProvider` provides the authentication Cubit, and the diary screen receives its own diary Cubit.

[Show `test/diary_cubit_test.dart`.]

The focused Cubit tests use Mocktail to mock the diary repository. One verifies that adding an entry emits loading and loaded states; the other verifies that a repository failure emits an error state. This keeps the state-management behavior testable without connecting to Firestore.

## 7:30–8:45 — Strengths

The main strength is separation of concerns: Firebase code is in repositories, state transitions are in Cubits, and widgets focus on rendering and user input. Dependency injection makes these pieces easier to replace and test.

The app also avoids storing reusable passwords, scopes diary operations to the authenticated user, uses transactions for trash operations, and has explicit loading and error states. Search and voice input make entry creation practical, while mood statistics and weather details add context to the diary.

## 8:45–9:45 — Weaknesses and Future Work

There is still work to do. The trash and profile screens have not yet been fully migrated to the same Cubit-and-repository pattern, and authentication does not yet have dedicated Cubit tests. The current tests focus on diary-add success and failure rather than full integration or widget flows.

Biometric unlock depends on the device having biometrics enrolled and on Firebase maintaining a signed-in session. Weather and location also depend on permissions and network availability. Future improvements would include migrating the remaining screens, adding authentication and widget tests, and improving offline behavior and accessibility.

## 9:45–10:00 — Closing

[Return to the diary screen.]

To conclude, this project combines personal journaling features with a clearer Flutter architecture. The voice-to-text and biometric-unlock flows improve convenience, while repositories, Cubits, Equatable states, and tests make the code easier to maintain. Thank you for watching.
