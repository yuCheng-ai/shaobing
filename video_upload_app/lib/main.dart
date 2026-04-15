import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '视频录制上传',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const VideoRecorderPage(),
    );
  }
}

class VideoRecorderPage extends StatefulWidget {
  const VideoRecorderPage({super.key});

  @override
  State<VideoRecorderPage> createState() => _VideoRecorderPageState();
}

class _VideoRecorderPageState extends State<VideoRecorderPage> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  bool _isRecording = false;
  bool _isInitialized = false;
  Timer? _uploadTimer;
  List<CameraDescription>? _cameras;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    // 请求相机权限
    var status = await Permission.camera.request();
    if (status != PermissionStatus.granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('需要相机权限才能录制视频')),
      );
      return;
    }

    // 请求麦克风权限
    status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('需要麦克风权限才能录制视频')),
      );
      return;
    }

    // 获取可用相机
    _cameras = await availableCameras();
    if (_cameras!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('没有可用的相机')),
      );
      return;
    }

    // 初始化相机控制器
    _controller = CameraController(
      _cameras![0], // 使用默认相机
      ResolutionPreset.high,
    );

    _initializeControllerFuture = _controller.initialize();
    await _initializeControllerFuture;
    setState(() {
      _isInitialized = true;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _uploadTimer?.cancel();
    super.dispose();
  }

  Future<void> _startRecording() async {
    if (!_isInitialized || _isRecording) return;

    try {
      await _initializeControllerFuture;
      
      // 开始录制
      await _controller.startVideoRecording();
      setState(() {
        _isRecording = true;
      });

      // 每5秒上传一次切片
      _uploadTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
        await _uploadVideoSlice();
      });
    } catch (e) {
      print('开始录制失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('开始录制失败: $e')),
      );
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;

    try {
      _uploadTimer?.cancel();
      final XFile videoFile = await _controller.stopVideoRecording();
      setState(() {
        _isRecording = false;
      });

      // 上传最后一个切片
      await _uploadVideoSlice();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('录制已停止')),
      );
    } catch (e) {
      print('停止录制失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('停止录制失败: $e')),
      );
    }
  }

  Future<void> _uploadVideoSlice() async {
    try {
      // 获取应用文档目录
      final directory = await getApplicationDocumentsDirectory();
      final videoPath = '${directory.path}/temp_video.mp4';

      // 模拟视频切片（实际应用中需要实现真正的切片逻辑）
      // 这里简化处理，直接使用当前录制的视频
      if (_isRecording) {
        // 注意：实际应用中需要实现视频的实时切片
        // 这里只是示例，实际需要更复杂的处理
      }

      // 创建文件对象
      final file = File(videoPath);
      if (!file.existsSync()) {
        return;
      }

      // 构建请求
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('http://your-pc-ip:8080/upload'), // 替换为你的PC端接口地址
      );
      request.files.add(await http.MultipartFile.fromPath('video', videoPath));

      // 发送请求
      var response = await request.send();
      if (response.statusCode == 200) {
        print('视频切片上传成功');
      } else {
        print('视频切片上传失败: ${response.statusCode}');
      }
    } catch (e) {
      print('上传失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('视频录制上传'),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isInitialized
                ? CameraPreview(_controller)
                : const Center(child: CircularProgressIndicator()),
          ),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: _isRecording ? _stopRecording : _startRecording,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isRecording ? Colors.red : Colors.blue,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  ),
                  child: Text(
                    _isRecording ? '停止录制' : '开始录制',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}