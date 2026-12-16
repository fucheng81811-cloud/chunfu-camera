# 春福浮水印相機（Field Watermark Camera）

專為**工程勘驗、工地巡檢、施工查驗**設計的 Flutter 跨平台原生 App（支援 Android / iOS）。

## 核心功能

- **深色半透明專業工程銘牌（即時預覽 + 高解析寫入）**
  - 高對比深色霧面底板搭配安全橘黃強調條，在戶外強光或混凝土灰牆背景下依然清晰易讀。
  - 使用 Flutter `dart:ui` 原生繪製引擎直接將繁體中文浮水印壓印於高解析照片（最長邊 2400px、JPEG 品質 88），並於背景 Isolate 壓縮存檔，避免拍照卡頓。
  - 支援自訂銘牌四角位置（左下 / 右下 / 左上 / 右上）與背景不透明度。
- **自動抓取時間日期與地點**
  - 即時顯示並於快門按下瞬間鎖定 `YYYY/MM/DD HH:mm:ss (週X)`。
  - 自動讀取 GPS 經緯度、精準度誤差與反向地理編碼地址；若位於地下室或無訊號區，可一鍵切換手動輸入地點。
- **工程勘驗欄位與自訂備註**
  - 支援**工程名稱**、**巡檢項目**（內建常用工程查驗快捷標籤）、**檢驗編號**（支援自訂前綴與拍完自動遞增流水號，如 `CHK-20261215-001`）、以及多行**自訂備註**。
  - 點擊取景畫面上的浮水印銘牌即可立即編輯。
- **本機相簿與自訂伺服器 / NAS 雲端資料夾上傳**
  - 拍照後自動存入系統相簿（`工程巡檢照片`）與 App 巡檢紀錄。
  - 支援 **WebDAV（Synology / QNAP NAS / Nextcloud）** 與 **HTTP Multipart API（公司自訂後端）**。
  - 支援動態雲端資料夾路徑範本（例如 `/{project}/{date}`、`/{month}/{project}/{item}`），WebDAV 模式會自動遞迴執行 `MKCOL` 建立遠端資料夾。
  - 支援**離線佇列與批次補傳**、**僅 Wi-Fi 上傳**、**內網 NAS 自簽 SSL 憑證**、以及裝置加密儲存帳號密碼／Token。

---

## 專案結構

```text
field_watermark_camera/
├── android/app/src/main/AndroidManifest.xml   # Android 相機、GPS、相簿、網路權限
├── ios/Runner/Info.plist                      # iOS 相機、GPS、相簿權限說明
├── lib/
│   ├── main.dart                              # App 進入點
│   ├── theme/app_theme.dart                   # 工地高對比深色主題
│   ├── models/
│   │   ├── watermark_config.dart              # 浮水印欄位與即時快照模型
│   │   ├── location_info.dart                 # GPS 座標與地址模型
│   │   ├── cloud_settings.dart                # WebDAV / HTTP API 設定與路徑展開
│   │   └── inspection_photo.dart              # 巡檢照片紀錄與上傳狀態
│   ├── services/
│   │   ├── location_service.dart              # GPS 定位與反向地理編碼
│   │   ├── watermark_renderer.dart            # 高解析浮水印合成與 Isolate JPEG 壓縮
│   │   ├── storage_service.dart               # 設定持久化、加密金鑰與系統相簿寫入
│   │   └── cloud_upload_service.dart          # WebDAV (MKCOL+PUT) 與 HTTP Multipart 上傳
│   ├── state/app_controller.dart              # 狀態管理與批次上傳佇列
│   ├── widgets/
│   │   ├── watermark_overlay_card.dart        # 取景器即時工程銘牌預覽
│   │   └── watermark_editor_sheet.dart        # 浮水印欄位、備註與地點編輯面板
│   └── screens/
│       ├── camera_screen.dart                 # 主相機畫面
│       ├── gallery_screen.dart                # 巡檢相簿、狀態篩選與照片詳情頁
│       └── cloud_settings_screen.dart         # NAS / 自訂伺服器雲端資料夾設定頁
└── test/models_and_paths_test.dart            # 單元測試
```

---

## 快速建置與執行指南

> 本機若尚未安裝 Flutter SDK，請先至 [flutter.dev](https://docs.flutter.dev/get-started/install) 安裝 Flutter（建議 Flutter 3.29+）。

1. **補齊平台建置檔（Android / iOS 專案骨架）**
   在專案根目錄執行以下命令（Flutter 會自動產生對應你版本號的 Gradle 與 Xcode 專案檔，不會覆蓋 `lib/`、`pubspec.yaml` 與權限檔）：
   ```bash
   cd field_watermark_camera
   flutter create --org com.example.inspection --project-name field_watermark_camera .
   ```
   > 若 `flutter create` 提示覆蓋 `AndroidManifest.xml` 或 `Info.plist`，請確認保留本專案的權限設定。

2. **安裝套件並執行測試**
   ```bash
   flutter pub get
   flutter test
   ```

3. **連接實機測試**（建議使用實機測試相機與 GPS）
   ```bash
   flutter run
   ```

4. **打包 Android APK（供工地人員安裝）**
   ```bash
   flutter build apk --release
   ```
   產出檔案位置：`build/app/outputs/flutter-apk/app-release.apk`

---

## 免 Mac 打包 iOS `.ipa` 並安裝到 iPhone 測試（Windows 適用）

專案已內建 GitHub Actions 雲端 macOS 編譯腳本：`.github/workflows/build_ios_ipa.yml`。

1. **將專案推送至 GitHub**
   在 GitHub 建立一個新 Repository（公開或私有皆可），於本機專案目錄執行：
   ```bash
   git init
   git add .
   git commit -m "Initial commit: Field Watermark Camera"
   git branch -M main
   git remote add origin https://github.com/<你的帳號>/<Repo名稱>.git
   git push -u origin main
   ```
2. **下載雲端編譯好的 `.ipa`**
   - 開啟 GitHub 該專案頁面 → 點擊上方 **Actions** 分頁。
   - 等待 **Build iOS IPA (Unsigned)** 執行完成（約 5～8 分鐘，也可手動點 `Run workflow`）。
   - 進入該次執行紀錄，於下方 **Artifacts** 下載 `field_watermark_camera_ios_ipa` 並解壓縮取得 `field_watermark_camera_unsigned.ipa`。
3. **在 Windows 安裝至 iPhone（使用 Sideloadly）**
   - 安裝 [Sideloadly](https://sideloadly.io/) 與 Microsoft Store 版 iTunes（或 Apple Devices）以提供 iPhone 驅動程式。
   - 用傳輸線連接 iPhone 至 Windows 電腦並點選「信任這部電腦」。
   - 開啟 Sideloadly → 拖入 `field_watermark_camera_unsigned.ipa` → 輸入免費 Apple ID → 點擊 **Start** 完成簽署並安裝至 iPhone。
4. **iPhone 首次開啟設定**
   - 開啟開發者模式：**設定 → 隱私權與安全性 → 開發者模式**。
   - 信任憑證：**設定 → 一般 → VPN 與裝置管理** → 點選你的 Apple ID 並按「信任」。
   - 回到桌面即可開啟「工程浮水印相機」測試！（免費 Apple ID 簽署效期為 7 天，Sideloadly 支援連同 Wi-Fi 自動續簽。）

---

## 雲端資料夾設定說明

### 方式 A：連接 NAS（Synology / QNAP / Nextcloud）— WebDAV
1. 在 NAS 套件中心啟用 **WebDAV Server**（建議使用 HTTPS 預設埠 `5006`）。
2. 在 App 右上角點擊 **「雲端設定」** → 選擇 **WebDAV / NAS**。
3. 填入範例：
   - **伺服器根目錄網址**：`https://your-nas.ddns.net:5006/Engineering`
   - **目標資料夾範本**：`/{project}/{date}`
   - **帳號 / 密碼**：具有該共用資料夾讀寫權限的 NAS 帳號
   - 若使用內網自簽憑證，請開啟 **「允許自簽 SSL 憑證」**。
4. 點擊 **「測試連線」** 確認顯示 `WebDAV 連線成功`，再按 **「儲存設定」**。

### 方式 B：連接自訂伺服器 — HTTP Multipart API
App 會以 `POST multipart/form-data` 送出以下欄位：
- `file`（可自訂欄位名稱）：加上浮水印後的 JPEG 照片檔
- `folder`：依範本展開後的目標資料夾路徑（例如 `/台北捷運工程/2026-12-15`）
- `project_name`、`inspection_item`、`serial_number`、`captured_at`、`location_address`、`latitude`、`longitude`、`custom_note`

#### 後端接收範例（Python FastAPI）
```python
from pathlib import Path
from fastapi import FastAPI, File, Form, UploadFile

app = FastAPI()
UPLOAD_ROOT = Path("./uploads").resolve()

@app.post("/v1/inspections/upload")
async def upload_inspection_photo(
    file: UploadFile = File(...),
    folder: str = Form(""),
    serial_number: str = Form(""),
    project_name: str = Form(""),
    inspection_item: str = Form(""),
    custom_note: str = Form(""),
):
    safe_sub = folder.strip("/").replace("..", "")
    target_dir = (UPLOAD_ROOT / safe_sub).resolve()
    target_dir.mkdir(parents=True, exist_ok=True)
    target_file = target_dir / Path(file.filename).name
    target_file.write_bytes(await file.read())
    return {"ok": True, "path": f"/{safe_sub}/{target_file.name}"}
```
