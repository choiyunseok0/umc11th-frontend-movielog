// 워크북 서버 통신 설정
import 'package:dio/dio.dart';

import 'auth_interceptor.dart';
import 'token_storage.dart';

Dio createMovieLogClient() {
  return Dio(
    BaseOptions(
      baseUrl: 'https://workbook.devnoco.com',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
}

Dio createAuthenticatedMovieLogClient(
  TokenStorage storage, {
  AuthInterceptor? interceptor,
}) {
  final client = createMovieLogClient();
  client.interceptors.add(interceptor ?? AuthInterceptor(storage));
  return client;
}

class MovieLogClients {
  MovieLogClients(TokenStorage storage, AuthInterceptor interceptor)
    : public = createMovieLogClient(),
      authenticated = createAuthenticatedMovieLogClient(
        storage,
        interceptor: interceptor,
      );

  final Dio public;
  final Dio authenticated;

  void close() {
    public.close();
    authenticated.close();
  }
}
