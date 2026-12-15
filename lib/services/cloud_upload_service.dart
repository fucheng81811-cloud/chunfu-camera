import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../models/cloud_settings.dart';
import '../models/inspection_photo.dart';

class CloudUploadResult {
  final bool success;
  final String? remotePath;
  final String message;

  const CloudUploadResult({
    required this.success,
    this.remotePath,
    required this.message,
  });
}

/// Handles uploading captured inspection photos to a custom NAS/WebDAV folder
/// or a custom HTTP Multipart API endpoint.
class CloudUploadService {
  Dio _buildDio(CloudSettings settings) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 30),
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    if (settings.allowSelfSignedCert) {
      dio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () {
          final client = HttpClient();
          client.badCertificateCallback = (_, __, ___) => true;
          return client;
        },
      );
    }

    return dio;
  }

  Future<bool> _canUploadOnCurrentNetwork(CloudSettings settings) async {
    final results = await Connectivity().checkConnectivity();
    if (results.contains(ConnectivityResult.none) || results.isEmpty) {
      return false;
    }
    if (settings.wifiOnly) {
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    }
    return true;
  }

  /// Verifies server connectivity and credentials before saving or uploading.
  Future<CloudUploadResult> testConnection({
    required CloudSettings settings,
    required String secret,
  }) async {
    final baseUrl = _normalizeBaseUrl(settings.serverUrl);
    if (baseUrl.isEmpty) {
      return const CloudUploadResult(
        success: false,
        message: '請先輸入伺服器或 NAS 網址',
      );
    }

    final dio = _buildDio(settings);
    try {
      if (settings.protocol == CloudProtocol.webdav) {
        final headers = _webdavAuthHeaders(settings.username, secret);
        headers['Depth'] = '0';

        final response = await dio.request<dynamic>(
          baseUrl,
          options: Options(method: 'PROPFIND', headers: headers),
        );

        final code = response.statusCode ?? 0;
        if (code == 207 || (code >= 200 && code < 300)) {
          return CloudUploadResult(
            success: true,
            message: 'WebDAV 連線成功（HTTP $code）',
          );
        }
        if (code == 401 || code == 403) {
          return CloudUploadResult(
            success: false,
            message: '驗證失敗（HTTP $code），請確認帳號與密碼',
          );
        }
        return CloudUploadResult(
          success: false,
          message: '伺服器回應異常（HTTP $code），請確認 WebDAV 路徑是否正確',
        );
      } else {
        final headers = _apiAuthHeaders(settings, secret);
        final response = await dio.request<dynamic>(
          baseUrl,
          options: Options(method: 'OPTIONS', headers: headers),
        );
        final code = response.statusCode ?? 0;
        if (code >= 200 && code < 400 || code == 405) {
          return CloudUploadResult(
            success: true,
            message: '伺服器可連線（HTTP $code）',
          );
        }
        if (code == 401 || code == 403) {
          return CloudUploadResult(
            success: false,
            message: '權限驗證失敗（HTTP $code），請確認 Token / Header 設定',
          );
        }
        return CloudUploadResult(
          success: false,
          message: '端點回應狀態碼 HTTP $code',
        );
      }
    } on DioException catch (e) {
      return CloudUploadResult(
        success: false,
        message: '連線失敗：${e.message ?? e.type.name}',
      );
    } catch (e) {
      return CloudUploadResult(success: false, message: '連線失敗：$e');
    } finally {
      dio.close();
    }
  }

  /// Uploads an [InspectionPhoto] to the configured WebDAV folder or HTTP API.
  Future<CloudUploadResult> uploadPhoto({
    required InspectionPhoto photo,
    required CloudSettings settings,
    required String secret,
  }) async {
    if (!settings.enabled || !settings.isConfigured) {
      return const CloudUploadResult(
        success: false,
        message: '尚未啟用或設定雲端上傳',
      );
    }

    final networkOk = await _canUploadOnCurrentNetwork(settings);
    if (!networkOk) {
      return CloudUploadResult(
        success: false,
        message: settings.wifiOnly
            ? '目前非 Wi-Fi 網路，已暫存待上傳'
            : '目前無網路連線，已暫存待上傳',
      );
    }

    final file = File(photo.localFilePath);
    if (!await file.exists()) {
      return const CloudUploadResult(
        success: false,
        message: '找不到本機照片檔案',
      );
    }

    final resolvedFolder = settings.resolveFolderPath(
      projectName: photo.projectName,
      inspectionItem: photo.inspectionItem,
      capturedAt: photo.capturedAt,
    );

    if (settings.protocol == CloudProtocol.webdav) {
      return _uploadViaWebDav(
        file: file,
        photo: photo,
        folderPath: resolvedFolder,
        settings: settings,
        secret: secret,
      );
    } else {
      return _uploadViaMultipartApi(
        file: file,
        photo: photo,
        folderPath: resolvedFolder,
        settings: settings,
        secret: secret,
      );
    }
  }

  Future<CloudUploadResult> _uploadViaWebDav({
    required File file,
    required InspectionPhoto photo,
    required String folderPath,
    required CloudSettings settings,
    required String secret,
  }) async {
    final dio = _buildDio(settings);
    final baseUrl = _normalizeBaseUrl(settings.serverUrl);
    final authHeaders = _webdavAuthHeaders(settings.username, secret);

    try {
      // 1. Recursively ensure target folders exist via MKCOL
      final folderSegments = folderPath
          .split('/')
          .where((s) => s.trim().isNotEmpty)
          .toList();

      var currentUrl = baseUrl;
      for (final segment in folderSegments) {
        currentUrl = '$currentUrl/${Uri.encodeComponent(segment)}';
        final mkcolRes = await dio.request<dynamic>(
          currentUrl,
          options: Options(method: 'MKCOL', headers: authHeaders),
        );
        final code = mkcolRes.statusCode ?? 0;
        // 201 Created, 405 Method Not Allowed (already exists), 301/302 OK
        if (code == 401 || code == 403) {
          return CloudUploadResult(
            success: false,
            message: '建立雲端資料夾權限不足（HTTP $code）',
          );
        }
      }

      // 2. Upload JPEG file via PUT
      final targetUrl = '$currentUrl/${Uri.encodeComponent(photo.fileName)}';
      final bytes = await file.readAsBytes();
      final putHeaders = {
        ...authHeaders,
        'Content-Type': 'image/jpeg',
        'Content-Length': bytes.length.toString(),
      };

      final putRes = await dio.put<dynamic>(
        targetUrl,
        data: Stream.fromIterable([bytes]),
        options: Options(headers: putHeaders),
      );

      final statusCode = putRes.statusCode ?? 0;
      if (statusCode >= 200 && statusCode < 300) {
        final displayPath =
            '${folderPath.isEmpty ? '' : folderPath}/${photo.fileName}';
        return CloudUploadResult(
          success: true,
          remotePath: displayPath,
          message: '已上傳至 $displayPath',
        );
      }

      return CloudUploadResult(
        success: false,
        message: 'WebDAV 上傳失敗（HTTP $statusCode）',
      );
    } on DioException catch (e) {
      return CloudUploadResult(
        success: false,
        message: 'WebDAV 網路錯誤：${e.message ?? e.type.name}',
      );
    } catch (e) {
      return CloudUploadResult(success: false, message: 'WebDAV 上傳錯誤：$e');
    } finally {
      dio.close();
    }
  }

  Future<CloudUploadResult> _uploadViaMultipartApi({
    required File file,
    required InspectionPhoto photo,
    required String folderPath,
    required CloudSettings settings,
    required String secret,
  }) async {
    final dio = _buildDio(settings);
    final endpoint = settings.serverUrl.trim();
    final headers = _apiAuthHeaders(settings, secret);
    final fileField = settings.multipartFileField.trim().isEmpty
        ? 'file'
        : settings.multipartFileField.trim();

    try {
      final formData = FormData.fromMap({
        'folder': folderPath,
        'project_name': photo.projectName,
        'inspection_item': photo.inspectionItem,
        'serial_number': photo.serialNumber,
        'captured_at': photo.capturedAt.toIso8601String(),
        'location_address': photo.locationAddress,
        if (photo.latitude != null) 'latitude': photo.latitude.toString(),
        if (photo.longitude != null) 'longitude': photo.longitude.toString(),
        'custom_note': photo.customNote,
        fileField: await MultipartFile.fromFile(
          file.path,
          filename: photo.fileName,
          contentType: DioMediaType('image', 'jpeg'),
        ),
      });

      final response = await dio.post<dynamic>(
        endpoint,
        data: formData,
        options: Options(headers: headers),
      );

      final code = response.statusCode ?? 0;
      if (code >= 200 && code < 300) {
        String remotePath = '$folderPath/${photo.fileName}';
        if (response.data is Map && (response.data as Map)['path'] != null) {
          remotePath = (response.data as Map)['path'].toString();
        }
        return CloudUploadResult(
          success: true,
          remotePath: remotePath,
          message: 'API 上傳成功（HTTP $code）',
        );
      }

      return CloudUploadResult(
        success: false,
        message: 'API 上傳失敗（HTTP $code）',
      );
    } on DioException catch (e) {
      return CloudUploadResult(
        success: false,
        message: 'API 網路錯誤：${e.message ?? e.type.name}',
      );
    } catch (e) {
      return CloudUploadResult(success: false, message: 'API 上傳錯誤：$e');
    } finally {
      dio.close();
    }
  }

  static String _normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static Map<String, dynamic> _webdavAuthHeaders(
    String username,
    String password,
  ) {
    final headers = <String, dynamic>{};
    if (username.trim().isNotEmpty || password.isNotEmpty) {
      final token = base64Encode(utf8.encode('${username.trim()}:$password'));
      headers['Authorization'] = 'Basic $token';
    }
    return headers;
  }

  static Map<String, dynamic> _apiAuthHeaders(
    CloudSettings settings,
    String secret,
  ) {
    final headers = <String, dynamic>{};
    if (secret.trim().isNotEmpty && settings.authHeaderName.trim().isNotEmpty) {
      headers[settings.authHeaderName.trim()] =
          '${settings.authPrefix}${secret.trim()}';
    }
    return headers;
  }
}
