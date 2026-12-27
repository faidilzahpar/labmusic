import 'dart:io';

import 'package:dio/dio.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? errorCode;
  final Map<String, String> fieldErrors;

  const ApiException({
    required this.message,
    this.statusCode,
    this.errorCode,
    this.fieldErrors = const {},
  });

  @override
  String toString() => message;

  factory ApiException.fromDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return const ApiException(
          message:
              'Server membutuhkan waktu terlalu lama merespons. Coba lagi beberapa saat.',
          errorCode: 'TIMEOUT',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          message:
              'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
          errorCode: 'CONNECTION_ERROR',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Permintaan dibatalkan.',
          errorCode: 'CANCELLED',
        );
      case DioExceptionType.badResponse:
        return _fromResponse(e.response);
      default:
        if (e.error is SocketException) {
          return const ApiException(
            message:
                'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
            errorCode: 'CONNECTION_ERROR',
          );
        }
        return const ApiException(
          message: 'Terjadi kesalahan jaringan. Silakan coba lagi.',
          errorCode: 'UNKNOWN_ERROR',
        );
    }
  }

  static ApiException _fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final data = response?.data;

    String? serverMessage;
    String? errorCode;
    final fields = <String, String>{};

    if (data is Map<String, dynamic>) {
      serverMessage = data['message']?.toString();
      errorCode = data['error_code']?.toString();
      if (data['errors'] is Map) {
        (data['errors'] as Map).forEach((k, v) {
          fields[k.toString()] = v.toString();
        });
      }
    }

    if (serverMessage != null && serverMessage.isNotEmpty) {
      return ApiException(
        message: serverMessage,
        statusCode: status,
        errorCode: errorCode,
        fieldErrors: fields,
      );
    }

    switch (status) {
      case 400:
        return ApiException(
          message: 'Input tidak valid. Periksa kembali data Anda.',
          statusCode: status,
          errorCode: errorCode,
          fieldErrors: fields,
        );
      case 401:
        return ApiException(
          message: 'Sesi tidak valid atau kredensial salah.',
          statusCode: status,
          errorCode: errorCode,
        );
      case 403:
        return ApiException(
          message: 'Anda tidak memiliki izin untuk aksi ini.',
          statusCode: status,
          errorCode: errorCode,
        );
      case 404:
        return ApiException(
          message: 'Data tidak ditemukan.',
          statusCode: status,
          errorCode: errorCode,
        );
      case 409:
        return ApiException(
          message: 'Data sudah terdaftar.',
          statusCode: status,
          errorCode: errorCode,
        );
      case 413:
        return ApiException(
          message: 'Ukuran file terlalu besar (maks. 50 MB audio / 5 MB cover).',
          statusCode: status,
          errorCode: errorCode,
        );
      case 415:
        return ApiException(
          message: 'Format file tidak didukung.',
          statusCode: status,
          errorCode: errorCode,
        );
      default:
        return ApiException(
          message: 'Terjadi kesalahan pada server. Silakan coba lagi.',
          statusCode: status,
          errorCode: errorCode,
        );
    }
  }
}