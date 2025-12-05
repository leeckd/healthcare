// lib/squat.dart
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'pose_detection_screen.dart';

class SquatScreen extends StatelessWidget {
  final List<CameraDescription> allCameras;

  const SquatScreen({super.key, required this.allCameras});

  @override
  Widget build(BuildContext context) {
    return _exercisePage(
      context,
      title: "스쿼트",
      description: "하체와 코어를 단련하는 대표적인 운동입니다.\n자세 분석을 시작해보세요!",
      allCameras: allCameras,
    );
  }
}

Widget _exercisePage(BuildContext context, {
  required String title,
  required String description,
  required List<CameraDescription> allCameras,
}) {
  return Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      title: Text(title),
      backgroundColor: Colors.black,
      elevation: 0,
    ),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(description,
              style: TextStyle(fontSize: 18, color: Colors.white70)),
          const Spacer(),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PoseDetectionScreen(allCameras: allCameras)),
                );
              },
              child: const Text("자세 측정 시작"),
            ),
          ),
        ],
      ),
    ),
  );
}