import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/network/network_providers.dart';
import 'package:taggit/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:taggit/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:taggit/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:taggit/features/auth/domain/repositories/auth_repository.dart';

/// Dependency wiring for the auth feature. The only file in the feature that
/// knows which concrete implementations are used.

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  final config = ref.watch(appConfigProvider);
  return config.useMockApi
      ? FakeAuthRemoteDataSource()
      : HttpAuthRemoteDataSource(ref.watch(dioProvider));
});

final authLocalDataSourceProvider = Provider<AuthLocalDataSource>(
  (ref) => AuthLocalDataSource(ref.watch(secureStoreProvider)),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(
    remote: ref.watch(authRemoteDataSourceProvider),
    local: ref.watch(authLocalDataSourceProvider),
  ),
);
