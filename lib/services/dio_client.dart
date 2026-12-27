import 'package:dio/dio.dart';

import '../config/api_config.dart';
import 'session_service.dart';

class DioClient {
  final Dio dio;

  DioClient({
    required SessionService sessionService,
    required void Function() onUnauthorized,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: '${ApiConfig.apiBaseUrl}/api',
            connectTimeout: const Duration(seconds: 60),
            receiveTimeout: const Duration(seconds: 60),
            sendTimeout: const Duration(seconds: 120),
            headers: {
              'Accept': 'application/json',
            },
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final isAuthEndpoint = options.path.startsWith('/auth/login') ||
              options.path.startsWith('/auth/register');

          if (!isAuthEndpoint) {
            final token = sessionService.getToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final status = error.response?.statusCode;
          final path = error.requestOptions.path;
          final isLoginRequest = path.startsWith('/auth/login');

          if (status == 401 && !isLoginRequest) {
            onUnauthorized();
          }
          handler.next(error);
        },
      ),
    );
  }
}