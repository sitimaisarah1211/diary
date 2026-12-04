import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:local_auth/local_auth.dart';

import '../data/repositories/auth_repository.dart';
import '../data/repositories/diary_repository.dart';
import '../data/repositories/event_repository.dart';
import '../features/auth/auth_cubit.dart';
import '../features/calendar/calendar_cubit.dart';
import '../features/diary/diary_cubit.dart';

final GetIt getIt = GetIt.instance;

Future<void> setupServiceLocator() async {
  getIt.registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance);
  getIt.registerLazySingleton<FirebaseFirestore>(
    () => FirebaseFirestore.instance,
  );
  getIt.registerLazySingleton<FlutterSecureStorage>(
    () => const FlutterSecureStorage(),
  );
  getIt.registerLazySingleton<LocalAuthentication>(
    () => LocalAuthentication(),
  );
  getIt.registerLazySingleton<AuthRepository>(
    () => AuthRepository(
      firebaseAuth: getIt<FirebaseAuth>(),
      secureStorage: getIt<FlutterSecureStorage>(),
      localAuthentication: getIt<LocalAuthentication>(),
    ),
  );
  getIt.registerLazySingleton<DiaryRepository>(
    () => DiaryRepository(
      firestore: getIt<FirebaseFirestore>(),
      firebaseAuth: getIt<FirebaseAuth>(),
    ),
  );
  getIt.registerLazySingleton<EventRepository>(
    () => EventRepository(
      firestore: getIt<FirebaseFirestore>(),
      firebaseAuth: getIt<FirebaseAuth>(),
    ),
  );
  getIt.registerFactory<AuthCubit>(
    () => AuthCubit(authRepository: getIt<AuthRepository>()),
  );
  getIt.registerFactory<DiaryCubit>(
    () => DiaryCubit(diaryRepository: getIt<DiaryRepository>()),
  );
  getIt.registerFactory<CalendarCubit>(
    () => CalendarCubit(eventRepository: getIt<EventRepository>()),
  );
}
