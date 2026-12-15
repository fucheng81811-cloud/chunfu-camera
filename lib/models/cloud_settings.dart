import 'package:intl/intl.dart';

enum CloudProtocol {
  webdav('WebDAV（NAS / Nextcloud / Synology / QNAP）'),
  httpMultipart('HTTP Multipart API（自訂後端伺服器）');

  final String label;
  const CloudProtocol(this.label);

  static CloudProtocol fromName(String? name) {
    return CloudProtocol.values.firstWhere(
      (e) => e.name == name,
      orElse: () => CloudProtocol.webdav,
    );
  }
}

class CloudSettings {
  final bool enabled;
  final CloudProtocol protocol;
  final String serverUrl;
  final String folderTemplate;
  final String username;
  final String authHeaderName;
  final String authPrefix;
  final String multipartFileField;
  final bool autoUploadAfterCapture;
  final bool wifiOnly;
  final bool allowSelfSignedCert;

  const CloudSettings({
    this.enabled = false,
    this.protocol = CloudProtocol.webdav,
    this.serverUrl = '',
    this.folderTemplate = '/{project}/{date}',
    this.username = '',
    this.authHeaderName = 'Authorization',
    this.authPrefix = 'Bearer ',
    this.multipartFileField = 'file',
    this.autoUploadAfterCapture = true,
    this.wifiOnly = false,
    this.allowSelfSignedCert = false,
  });

  bool get isConfigured => serverUrl.trim().isNotEmpty;

  /// Expands dynamic placeholders like `{project}`, `{item}`, `{date}`, `{month}`
  /// and sanitizes path segments to keep NAS/server folders safe.
  String resolveFolderPath({
    required String projectName,
    required String inspectionItem,
    required DateTime capturedAt,
  }) {
    final dateStr = DateFormat('yyyy-MM-dd').format(capturedAt);
    final monthStr = DateFormat('yyyy-MM').format(capturedAt);

    final raw = folderTemplate
        .replaceAll('{project}', _sanitizeSegment(projectName, fallback: '未命名工程'))
        .replaceAll('{item}', _sanitizeSegment(inspectionItem, fallback: '一般巡檢'))
        .replaceAll('{date}', dateStr)
        .replaceAll('{month}', monthStr);

    final segments = raw
        .split('/')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s != '.' && s != '..')
        .toList();

    return segments.isEmpty ? '' : '/${segments.join('/')}';
  }

  static String _sanitizeSegment(String input, {required String fallback}) {
    final cleaned = input
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  CloudSettings copyWith({
    bool? enabled,
    CloudProtocol? protocol,
    String? serverUrl,
    String? folderTemplate,
    String? username,
    String? authHeaderName,
    String? authPrefix,
    String? multipartFileField,
    bool? autoUploadAfterCapture,
    bool? wifiOnly,
    bool? allowSelfSignedCert,
  }) {
    return CloudSettings(
      enabled: enabled ?? this.enabled,
      protocol: protocol ?? this.protocol,
      serverUrl: serverUrl ?? this.serverUrl,
      folderTemplate: folderTemplate ?? this.folderTemplate,
      username: username ?? this.username,
      authHeaderName: authHeaderName ?? this.authHeaderName,
      authPrefix: authPrefix ?? this.authPrefix,
      multipartFileField: multipartFileField ?? this.multipartFileField,
      autoUploadAfterCapture:
          autoUploadAfterCapture ?? this.autoUploadAfterCapture,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      allowSelfSignedCert: allowSelfSignedCert ?? this.allowSelfSignedCert,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'protocol': protocol.name,
        'serverUrl': serverUrl,
        'folderTemplate': folderTemplate,
        'username': username,
        'authHeaderName': authHeaderName,
        'authPrefix': authPrefix,
        'multipartFileField': multipartFileField,
        'autoUploadAfterCapture': autoUploadAfterCapture,
        'wifiOnly': wifiOnly,
        'allowSelfSignedCert': allowSelfSignedCert,
      };

  factory CloudSettings.fromJson(Map<String, dynamic> json) {
    return CloudSettings(
      enabled: (json['enabled'] as bool?) ?? false,
      protocol: CloudProtocol.fromName(json['protocol'] as String?),
      serverUrl: (json['serverUrl'] as String?) ?? '',
      folderTemplate: (json['folderTemplate'] as String?) ?? '/{project}/{date}',
      username: (json['username'] as String?) ?? '',
      authHeaderName: (json['authHeaderName'] as String?) ?? 'Authorization',
      authPrefix: (json['authPrefix'] as String?) ?? 'Bearer ',
      multipartFileField: (json['multipartFileField'] as String?) ?? 'file',
      autoUploadAfterCapture: (json['autoUploadAfterCapture'] as bool?) ?? true,
      wifiOnly: (json['wifiOnly'] as bool?) ?? false,
      allowSelfSignedCert: (json['allowSelfSignedCert'] as bool?) ?? false,
    );
  }
}
