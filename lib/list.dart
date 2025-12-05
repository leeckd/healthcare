// lib/list.dart
import 'package:flutter/material.dart';
import 'package:camera/camera.dart'; // CameraDescription 사용을 위해 추가
import 'benchpress.dart';
import 'deadlift.dart';
import 'forefoot.dart';
import 'midfoot.dart';
import 'rearfoot.dart';
import 'squat.dart';

class ListScreen extends StatelessWidget {
  // 🌟 allCameras 매개변수를 받도록 생성자 수정 (main.dart 오류 해결)
  final List<CameraDescription> allCameras;

  const ListScreen({super.key, required this.allCameras});

  // 각 운동 화면에 allCameras를 전달하는 함수 형태로 exercises 목록 수정
  List<Map<String, dynamic>> get exercises => [
    {'name': '벤치', 'icon': Icons.fitness_center, 'pageBuilder': (cameras) => BenchPressScreen(allCameras: cameras)},
    {'name': '데드', 'icon': Icons.directions_run, 'pageBuilder': (cameras) => DeadliftScreen(allCameras: cameras)},
    {'name': '포어풋', 'icon': Icons.sports_gymnastics, 'pageBuilder': (cameras) => ForefootScreen(allCameras: cameras)},
    {'name': '미드풋', 'icon': Icons.sports_martial_arts, 'pageBuilder': (cameras) => MidfootScreen(allCameras: cameras)},
    {'name': '리어풋', 'icon': Icons.run_circle_outlined, 'pageBuilder': (cameras) => RearfootScreen(allCameras: cameras)},
    {'name': '스쿼트', 'icon': Icons.accessibility_new, 'pageBuilder': (cameras) => SquatScreen(allCameras: cameras)},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('운동 선택'),
        backgroundColor: Colors.black,
        elevation: 0,
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: GridView.builder(
          itemCount: exercises.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
          ),
          itemBuilder: (context, index) {
            final item = exercises[index];
            return _exerciseTile(
              context,
              item['name'],
              item['icon'],
              item['pageBuilder'], // pageBuilder 함수 전달
            );
          },
        ),
      ),
    );
  }

  // Widget page 대신 Function(List<CameraDescription>) pageBuilder로 변경
  Widget _exerciseTile(BuildContext context, String title, IconData icon, Function(List<CameraDescription>) pageBuilder) {
    return GestureDetector(
      onTap: () {
        // 🌟 allCameras를 전달하여 화면 생성 및 이동
        Navigator.push(context, MaterialPageRoute(builder: (_) => pageBuilder(allCameras)));
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.redAccent.withOpacity(0.45)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: Colors.redAccent),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
            )
          ],
        ),
      ),
    );
  }
}

// ⚠️ 참고: benchpress.dart, deadlift.dart 등의 운동 파일에도
// final List<CameraDescription> allCameras; 와 생성자가 추가되어야 합니다.
// (예: BenchPressScreen({super.key, required this.allCameras});)