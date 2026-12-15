import 'package:flutter/material.dart';

import '../models/cloud_settings.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class CloudSettingsScreen extends StatefulWidget {
  final AppController controller;

  const CloudSettingsScreen({super.key, required this.controller});

  @override
  State<CloudSettingsScreen> createState() => _CloudSettingsScreenState();
}

class _CloudSettingsScreenState extends State<CloudSettingsScreen> {
  late bool _enabled;
  late CloudProtocol _protocol;
  late final TextEditingController _serverUrlCtrl;
  late final TextEditingController _folderCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _secretCtrl;
  late final TextEditingController _authHeaderCtrl;
  late final TextEditingController _authPrefixCtrl;
  late final TextEditingController _fileFieldCtrl;
  late bool _autoUpload;
  late bool _wifiOnly;
  late bool _allowSelfSigned;

  bool _obscureSecret = true;
  bool _isTesting = false;
  String? _testMessage;
  bool _testSuccess = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.cloudSettings;
    _enabled = s.enabled;
    _protocol = s.protocol;
    _serverUrlCtrl = TextEditingController(text: s.serverUrl);
    _folderCtrl = TextEditingController(text: s.folderTemplate);
    _usernameCtrl = TextEditingController(text: s.username);
    _secretCtrl = TextEditingController(text: widget.controller.cloudSecret);
    _authHeaderCtrl = TextEditingController(text: s.authHeaderName);
    _authPrefixCtrl = TextEditingController(text: s.authPrefix);
    _fileFieldCtrl = TextEditingController(text: s.multipartFileField);
    _autoUpload = s.autoUploadAfterCapture;
    _wifiOnly = s.wifiOnly;
    _allowSelfSigned = s.allowSelfSignedCert;
  }

  @override
  void dispose() {
    _serverUrlCtrl.dispose();
    _folderCtrl.dispose();
    _usernameCtrl.dispose();
    _secretCtrl.dispose();
    _authHeaderCtrl.dispose();
    _authPrefixCtrl.dispose();
    _fileFieldCtrl.dispose();
    super.dispose();
  }

  CloudSettings _buildCurrentSettings() {
    return CloudSettings(
      enabled: _enabled,
      protocol: _protocol,
      serverUrl: _serverUrlCtrl.text.trim(),
      folderTemplate: _folderCtrl.text.trim().isEmpty
          ? '/{project}/{date}'
          : _folderCtrl.text.trim(),
      username: _usernameCtrl.text.trim(),
      authHeaderName: _authHeaderCtrl.text.trim().isEmpty
          ? 'Authorization'
          : _authHeaderCtrl.text.trim(),
      authPrefix: _authPrefixCtrl.text,
      multipartFileField: _fileFieldCtrl.text.trim().isEmpty
          ? 'file'
          : _fileFieldCtrl.text.trim(),
      autoUploadAfterCapture: _autoUpload,
      wifiOnly: _wifiOnly,
      allowSelfSignedCert: _allowSelfSigned,
    );
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTesting = true;
      _testMessage = null;
    });
    final res = await widget.controller.testCloudConnection(
      settings: _buildCurrentSettings(),
      secret: _secretCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _testSuccess = res.success;
      _testMessage = res.message;
    });
  }

  Future<void> _save() async {
    final settings = _buildCurrentSettings();
    await widget.controller.updateCloudSettings(
      settings,
      secret: _secretCtrl.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已儲存雲端資料夾上傳設定')),
    );
    Navigator.of(context).pop();
  }

  void _insertPlaceholder(String token) {
    final current = _folderCtrl.text;
    final next = current.endsWith('/') || current.isEmpty
        ? '$current$token'
        : '$current/$token';
    setState(() => _folderCtrl.text = next);
  }

  @override
  Widget build(BuildContext context) {
    final previewSettings = _buildCurrentSettings();
    final cfg = widget.controller.watermarkConfig;
    final previewPath = previewSettings.resolveFolderPath(
      projectName: cfg.projectName,
      inspectionItem: cfg.inspectionItem,
      capturedAt: DateTime.now(),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('自訂伺服器 / NAS 雲端設定'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text(
              '儲存',
              style: TextStyle(
                color: AppTheme.safetyAmber,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        children: [
          Card(
            child: SwitchListTile(
              title: const Text(
                '啟用雲端資料夾上傳',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                '拍完照片後可自動或手動批次上傳至公司 NAS 或自訂伺服器',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
              ),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
          ),
          const SizedBox(height: 14),

          // Protocol Selection
          const Text(
            '傳輸協定',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<CloudProtocol>(
            segments: const [
              ButtonSegment(
                value: CloudProtocol.webdav,
                icon: Icon(Icons.dns_rounded),
                label: Text('WebDAV / NAS'),
              ),
              ButtonSegment(
                value: CloudProtocol.httpMultipart,
                icon: Icon(Icons.api_rounded),
                label: Text('HTTP API'),
              ),
            ],
            selected: {_protocol},
            onSelectionChanged: (set) => setState(() {
              _protocol = set.first;
              _testMessage = null;
            }),
          ),
          const SizedBox(height: 16),

          // Endpoint URL
          TextField(
            controller: _serverUrlCtrl,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: _protocol == CloudProtocol.webdav
                  ? 'WebDAV 伺服器根目錄網址'
                  : 'HTTP Multipart 上傳 API 端點',
              hintText: _protocol == CloudProtocol.webdav
                  ? 'https://nas.company.com:5006/Engineering'
                  : 'https://api.company.com/v1/inspections/upload',
              prefixIcon: const Icon(Icons.link_rounded),
            ),
          ),
          const SizedBox(height: 14),

          // Dynamic Target Folder Template
          TextField(
            controller: _folderCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: '雲端目標資料夾路徑範本',
              hintText: '/{project}/{date}',
              prefixIcon: Icon(Icons.folder_rounded),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ('{project}', '工程名稱'),
              ('{item}', '巡檢項目'),
              ('{date}', '日期 YYYY-MM-DD'),
              ('{month}', '月份 YYYY-MM'),
            ].map((pair) {
              return ActionChip(
                label: Text('${pair.$1} (${pair.$2})',
                    style: const TextStyle(fontSize: 11.5)),
                backgroundColor: AppTheme.cardDark,
                side: const BorderSide(color: AppTheme.borderDark),
                onPressed: () => _insertPlaceholder(pair.$1),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppTheme.surfaceDark,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.borderDark),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.subdirectory_arrow_right_rounded,
                  size: 16,
                  color: AppTheme.safetyAmber,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '實際資料夾預覽：$previewPath/',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.safetyAmberLight,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Credentials section
          const Text(
            '驗證資訊（密碼／Token 以裝置加密安全儲存）',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (_protocol == CloudProtocol.webdav) ...[
            TextField(
              controller: _usernameCtrl,
              decoration: const InputDecoration(
                labelText: 'NAS / WebDAV 帳號',
                prefixIcon: Icon(Icons.person_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _secretCtrl,
              obscureText: _obscureSecret,
              decoration: InputDecoration(
                labelText: 'NAS / WebDAV 密碼',
                prefixIcon: const Icon(Icons.lock_rounded),
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscureSecret = !_obscureSecret),
                  icon: Icon(
                    _obscureSecret
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                  ),
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _authHeaderCtrl,
                    decoration: const InputDecoration(
                      labelText: '驗證 Header 名稱',
                      hintText: 'Authorization',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _authPrefixCtrl,
                    decoration: const InputDecoration(
                      labelText: '值前綴',
                      hintText: 'Bearer ',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _secretCtrl,
              obscureText: _obscureSecret,
              decoration: InputDecoration(
                labelText: 'API Token / 金鑰（選填）',
                prefixIcon: const Icon(Icons.vpn_key_rounded),
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscureSecret = !_obscureSecret),
                  icon: Icon(
                    _obscureSecret
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _fileFieldCtrl,
              decoration: const InputDecoration(
                labelText: 'Multipart 檔案欄位名稱',
                hintText: 'file',
                prefixIcon: Icon(Icons.attach_file_rounded),
              ),
            ),
          ],
          const SizedBox(height: 18),

          // Behavior toggles
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('拍完照片立即背景上傳'),
                  subtitle: const Text(
                    '若工地無網路訊號，會自動保留於待上傳佇列，稍後可一鍵補傳',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  value: _autoUpload,
                  onChanged: (v) => setState(() => _autoUpload = v),
                ),
                const Divider(height: 1, color: AppTheme.borderDark),
                SwitchListTile(
                  title: const Text('僅於 Wi-Fi 環境上傳'),
                  subtitle: const Text(
                    '節省行動網路流量，回到工務所連上 Wi-Fi 再批次上傳',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  value: _wifiOnly,
                  onChanged: (v) => setState(() => _wifiOnly = v),
                ),
                const Divider(height: 1, color: AppTheme.borderDark),
                SwitchListTile(
                  title: const Text('允許自簽 SSL 憑證（內網 NAS 專用）'),
                  subtitle: const Text(
                    '若公司內部 NAS 使用自簽 HTTPS 憑證可開啟此選項',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  value: _allowSelfSigned,
                  onChanged: (v) => setState(() => _allowSelfSigned = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Test Connection & Save Actions
          if (_testMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (_testSuccess
                        ? AppTheme.statusSuccess
                        : AppTheme.statusError)
                    .withAlpha(32),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _testSuccess
                      ? AppTheme.statusSuccess
                      : AppTheme.statusError,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _testSuccess
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    color: _testSuccess
                        ? AppTheme.statusSuccess
                        : AppTheme.statusError,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _testMessage!,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isTesting ? null : _testConnection,
                  icon: _isTesting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering_rounded),
                  label: const Text('測試連線'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('儲存設定'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
