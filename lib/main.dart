import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/camera_screen.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  final controller = AppController();
  await controller.init();

  runApp(FieldWatermarkCameraApp(controller: controller));
}

class FieldWatermarkCameraApp extends StatelessWidget {
  final AppController controller;

  const FieldWatermarkCameraApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '工程浮水印相機',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: CameraScreen(controller: controller),
    );
  }
}
