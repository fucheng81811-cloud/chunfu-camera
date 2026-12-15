enum UploadStatus {
  pending('待上傳'),
  uploading('上傳中'),
  uploaded('已上傳'),
  failed('上傳失敗');

  final String label;
  const UploadStatus(this.label);

  static UploadStatus fromName(String? name) {
    return UploadStatus.values.firstWhere(
      (e) => e.name == name,
      orElse: () => UploadStatus.pending,
    );
  }
}

class InspectionPhoto {
  final String id;
  final String localFilePath;
  final String fileName;
  final DateTime capturedAt;
  final String projectName;
  final String inspectionItem;
  final String serialNumber;
  final String locationAddress;
  final double? latitude;
  final double? longitude;
  final String customNote;
  final UploadStatus uploadStatus;
  final String? remotePath;
  final String? uploadError;
  final DateTime? uploadedAt;

  const InspectionPhoto({
    required this.id,
    required this.localFilePath,
    required this.fileName,
    required this.capturedAt,
    required this.projectName,
    required this.inspectionItem,
    required this.serialNumber,
    required this.locationAddress,
    this.latitude,
    this.longitude,
    required this.customNote,
    this.uploadStatus = UploadStatus.pending,
    this.remotePath,
    this.uploadError,
    this.uploadedAt,
  });

  InspectionPhoto copyWith({
    UploadStatus? uploadStatus,
    String? remotePath,
    String? uploadError,
    DateTime? uploadedAt,
    bool clearError = false,
  }) {
    return InspectionPhoto(
      id: id,
      localFilePath: localFilePath,
      fileName: fileName,
      capturedAt: capturedAt,
      projectName: projectName,
      inspectionItem: inspectionItem,
      serialNumber: serialNumber,
      locationAddress: locationAddress,
      latitude: latitude,
      longitude: longitude,
      customNote: customNote,
      uploadStatus: uploadStatus ?? this.uploadStatus,
      remotePath: remotePath ?? this.remotePath,
      uploadError: clearError ? null : (uploadError ?? this.uploadError),
      uploadedAt: uploadedAt ?? this.uploadedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'localFilePath': localFilePath,
        'fileName': fileName,
        'capturedAt': capturedAt.toIso8601String(),
        'projectName': projectName,
        'inspectionItem': inspectionItem,
        'serialNumber': serialNumber,
        'locationAddress': locationAddress,
        'latitude': latitude,
        'longitude': longitude,
        'customNote': customNote,
        'uploadStatus': uploadStatus.name,
        'remotePath': remotePath,
        'uploadError': uploadError,
        'uploadedAt': uploadedAt?.toIso8601String(),
      };

  factory InspectionPhoto.fromJson(Map<String, dynamic> json) {
    return InspectionPhoto(
      id: json['id'] as String,
      localFilePath: json['localFilePath'] as String,
      fileName: json['fileName'] as String,
      capturedAt: DateTime.parse(json['capturedAt'] as String),
      projectName: (json['projectName'] as String?) ?? '',
      inspectionItem: (json['inspectionItem'] as String?) ?? '',
      serialNumber: (json['serialNumber'] as String?) ?? '',
      locationAddress: (json['locationAddress'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      customNote: (json['customNote'] as String?) ?? '',
      uploadStatus: UploadStatus.fromName(json['uploadStatus'] as String?),
      remotePath: json['remotePath'] as String?,
      uploadError: json['uploadError'] as String?,
      uploadedAt: json['uploadedAt'] != null
          ? DateTime.parse(json['uploadedAt'] as String)
          : null,
    );
  }
}
