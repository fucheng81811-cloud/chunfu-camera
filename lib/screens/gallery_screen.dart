import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/inspection_photo.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'cloud_settings_screen.dart';

enum _GalleryFilter {
  all('全部'),
  pending('待上傳'),
  uploaded('已上傳'),
  failed('失敗');

  final String label;
  const _GalleryFilter(this.label);
}

class GalleryScreen extends StatefulWidget {
  final AppController controller;

  const GalleryScreen({super.key, required this.controller});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  _GalleryFilter _filter = _GalleryFilter.all;

  List<InspectionPhoto> _filtered(List<InspectionPhoto> all) {
    switch (_filter) {
      case _GalleryFilter.all:
        return all;
      case _GalleryFilter.pending:
        return all
            .where((p) =>
                p.uploadStatus == UploadStatus.pending ||
                p.uploadStatus == UploadStatus.uploading)
            .toList();
      case _GalleryFilter.uploaded:
        return all.where((p) => p.uploadStatus == UploadStatus.uploaded).toList();
      case _GalleryFilter.failed:
        return all.where((p) => p.uploadStatus == UploadStatus.failed).toList();
    }
  }

  Future<void> _uploadAllPending() async {
    final cloud = widget.controller.cloudSettings;
    if (!cloud.enabled || !cloud.isConfigured) {
      final goSettings = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceDark,
          title: const Text('尚未設定雲端資料夾'),
          content: const Text('請先至雲端設定頁填入 NAS / WebDAV 或自訂伺服器 API 資訊。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('前往設定'),
            ),
          ],
        ),
      );
      if (goSettings == true && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CloudSettingsScreen(controller: widget.controller),
          ),
        );
      }
      return;
    }

    final (ok, fail) = await widget.controller.uploadAllPending();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('批次上傳完成：成功 $ok 張，失敗 $fail 張'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final all = widget.controller.photos;
        final items = _filtered(all);
        final pendingCount = widget.controller.pendingOrFailedCount;

        return Scaffold(
          appBar: AppBar(
            title: Text('巡檢相簿（${all.length}）'),
            actions: [
              if (pendingCount > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.safetyAmber,
                      foregroundColor: const Color(0xFF0F172A),
                    ),
                    onPressed: widget.controller.isBatchUploading
                        ? null
                        : _uploadAllPending,
                    icon: widget.controller.isBatchUploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF0F172A),
                            ),
                          )
                        : const Icon(Icons.cloud_upload_rounded, size: 18),
                    label: Text('上傳 ($pendingCount)'),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              // Filter Chips Bar
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: _GalleryFilter.values.map((f) {
                    final selected = _filter == f;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: selected,
                        selectedColor: AppTheme.safetyAmber.withAlpha(55),
                        side: BorderSide(
                          color: selected
                              ? AppTheme.safetyAmber
                              : AppTheme.borderDark,
                        ),
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.photo_camera_back_rounded,
                              size: 56,
                              color: AppTheme.textSecondary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              all.isEmpty ? '尚未拍攝任何工程勘驗照片' : '此分類目前沒有照片',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(14),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.82,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final photo = items[index];
                          return _PhotoGridCard(
                            photo: photo,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PhotoDetailScreen(
                                    controller: widget.controller,
                                    photoId: photo.id,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PhotoGridCard extends StatelessWidget {
  final InspectionPhoto photo;
  final VoidCallback onTap;

  const _PhotoGridCard({required this.photo, required this.onTap});

  Color _statusColor(UploadStatus status) {
    switch (status) {
      case UploadStatus.uploaded:
        return AppTheme.statusSuccess;
      case UploadStatus.uploading:
        return AppTheme.statusInfo;
      case UploadStatus.failed:
        return AppTheme.statusError;
      case UploadStatus.pending:
        return AppTheme.safetyAmber;
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = File(photo.localFilePath);
    final statusColor = _statusColor(photo.uploadStatus);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.cardDark,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderDark),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (file.existsSync())
                    Image.file(file, fit: BoxFit.cover)
                  else
                    const Center(
                      child: Icon(
                        Icons.broken_image_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A).withAlpha(215),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: statusColor.withAlpha(180)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (photo.uploadStatus == UploadStatus.uploading)
                            SizedBox(
                              width: 10,
                              height: 10,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                                color: statusColor,
                              ),
                            )
                          else
                            Icon(Icons.circle, size: 8, color: statusColor),
                          const SizedBox(width: 4),
                          Text(
                            photo.uploadStatus.label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    photo.serialNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.safetyAmberLight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    photo.inspectionItem.isNotEmpty
                        ? photo.inspectionItem
                        : photo.projectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    DateFormat('MM/dd HH:mm').format(photo.capturedAt),
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PhotoDetailScreen extends StatelessWidget {
  final AppController controller;
  final String photoId;

  const PhotoDetailScreen({
    super.key,
    required this.controller,
    required this.photoId,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final matches = controller.photos.where((p) => p.id == photoId);
        final photo = matches.isEmpty ? null : matches.first;

        if (photo == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('照片檢視')),
            body: const Center(child: Text('找不到此照片紀錄')),
          );
        }

        final file = File(photo.localFilePath);

        return Scaffold(
          appBar: AppBar(
            title: Text(photo.serialNumber),
            actions: [
              IconButton(
                tooltip: '上傳至雲端',
                onPressed: photo.uploadStatus == UploadStatus.uploading
                    ? null
                    : () async {
                        final res = await controller.uploadPhotoById(photo.id);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(res.message)),
                        );
                      },
                icon: const Icon(Icons.cloud_upload_rounded),
              ),
              IconButton(
                tooltip: '刪除照片',
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: AppTheme.surfaceDark,
                      title: const Text('刪除巡檢照片？'),
                      content: const Text('此操作會移除 App 內的巡檢紀錄與本機檔案（不影響已上傳至雲端的副本）。'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('取消'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.statusError,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('刪除'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await controller.deletePhoto(photo.id);
                    if (context.mounted) Navigator.of(context).pop();
                  }
                },
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.statusError,
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: Container(
                  color: Colors.black,
                  width: double.infinity,
                  child: file.existsSync()
                      ? InteractiveViewer(
                          minScale: 1,
                          maxScale: 4,
                          child: Image.file(file, fit: BoxFit.contain),
                        )
                      : const Center(
                          child: Text('本機圖片檔案遺失'),
                        ),
                ),
              ),
              Container(
                width: double.infinity,
                color: AppTheme.surfaceDark,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: SafeArea(
                  top: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _DetailLine('工程名稱', photo.projectName),
                      _DetailLine('巡檢項目', photo.inspectionItem),
                      _DetailLine(
                        '拍攝時間',
                        DateFormat('yyyy/MM/dd HH:mm:ss').format(photo.capturedAt),
                      ),
                      _DetailLine('拍攝地點', photo.locationAddress),
                      if (photo.customNote.isNotEmpty)
                        _DetailLine('自訂備註', photo.customNote),
                      _DetailLine(
                        '雲端狀態',
                        photo.uploadStatus == UploadStatus.uploaded &&
                                photo.remotePath != null
                            ? '已上傳至 ${photo.remotePath}'
                            : photo.uploadError != null
                                ? '${photo.uploadStatus.label}（${photo.uploadError}）'
                                : photo.uploadStatus.label,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailLine extends StatelessWidget {
  final String label;
  final String value;

  const _DetailLine(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
