// lib/widgets/pose_painter.dart
import 'package:flutter/material.dart';
import 'dart:ui';

// MoveNet 17 Keypoint Indices 및 관절 연결 정의
// [start, end]
const List<List<int>> EDGES = [
  // 얼굴
  [0, 1], [0, 2], [1, 3], [2, 4],
  // 몸통
  [5, 6], [5, 11], [6, 12], [11, 12],
  // 왼쪽 팔 (사용자 시점 기준)
  [5, 7], [7, 9],
  // 오른쪽 팔
  [6, 8], [8, 10],
  // 왼쪽 다리
  [11, 13], [13, 15],
  // 오른쪽 다리
  [12, 14], [14, 16]
];

class PosePainter extends CustomPainter {
  final List<List<double>> keypoints; // [y, x, score] 형태의 17개 키포인트
  final bool isFrontCamera;        // 카메라 좌우 반전 처리를 위한 플래그
  final double renderWidth;        // 카메라 미리보기 위젯의 너비
  final double renderHeight;       // 카메라 미리보기 위젯의 높이
  final double imageWidth;         // MoveNet 입력 이미지의 너비
  final double imageHeight;        // MoveNet 입력 이미지의 높이
  final bool isPoseCorrect;          // 자세 정확도 상태

  PosePainter({
    required this.keypoints,
    required this.isFrontCamera,
    required this.renderWidth,
    required this.renderHeight,
    required this.imageWidth,
    required this.imageHeight,
    required this.isPoseCorrect,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (keypoints.isEmpty) return;

    final double canvasWidth = size.width;

    // 키포인트 그리기 스타일
    final Paint pointPaint = Paint()
      ..color = Colors.yellow
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round;

    // 관절 연결선 스타일: isPoseCorrect 값에 따라 색상 변경
    final Paint linePaint = Paint()
      ..color = isPoseCorrect ? Colors.green : Colors.red // 포즈가 정확하면 녹색, 아니면 빨간색
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;

    // 키포인트의 최종 캔버스 좌표를 저장할 리스트
    List<Offset> pointOffsets = [];

    //---------------------------------------------------------
    // 1. 키포인트 위치 계산 및 그리기 (X/Y 축 교체 및 좌우 반전 처리 포함)
    //---------------------------------------------------------
    for (var point in keypoints) {
      // 🚨 [X/Y 축 교체] 누워있는 문제를 해결하기 위해 Y와 X의 역할을 바꿉니다.
      // MoveNet은 일반적으로 [Y, X, Score] 순서로 반환되지만, 모바일 환경에 맞게 교체합니다.
      final double normY = point[1]; // Y 대신 X 좌표를 Y축에 매핑
      final double normX = point[0]; // X 대신 Y 좌표를 X축에 매핑

      final double score = point[2];

      if (score < 0.2) continue; // 신뢰도가 낮은 점은 무시

      // 정규화 좌표를 렌더링 영역 크기(renderWidth/Height)에 맞게 스케일링합니다.
      double pixelX = normX * renderWidth;
      double pixelY = normY * renderHeight;

      // 🚨 [좌우 반전 조건 변경]
      // 좌우 반전 문제를 해결하기 위해 조건을 반대로 적용합니다. (전면 카메라가 아닐 때 반전)
      if (!isFrontCamera) {
        // 캔버스 너비(canvasWidth)를 기준으로 반전시켜 좌우를 뒤집습니다.
        pixelX = canvasWidth - pixelX;
      }

      final offset = Offset(pixelX, pixelY);
      pointOffsets.add(offset);

      // 점을 캔버스에 그립니다.
      canvas.drawCircle(offset, 5.0, pointPaint);
    }

    //---------------------------------------------------------
    // 2. 관절 연결선 그리기
    //---------------------------------------------------------
    if (pointOffsets.length == 17) {
      for (var edge in EDGES) {
        final int startIdx = edge[0];
        final int endIdx = edge[1];

        // 시작점과 끝점 모두 신뢰도가 충분히 높을 때만 선을 그립니다.
        if (keypoints[startIdx][2] > 0.2 && keypoints[endIdx][2] > 0.2) {

          // 이미 좌표 변환 처리가 완료된 캔버스 좌표를 사용합니다.
          final Offset startPoint = pointOffsets[startIdx];
          final Offset endPoint = pointOffsets[endIdx];

          canvas.drawLine(startPoint, endPoint, linePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant PosePainter oldDelegate) {
    // 키포인트, 카메라 설정, 자세 정확도 상태가 변경될 때만 다시 그립니다.
    return oldDelegate.keypoints != keypoints ||
        oldDelegate.isFrontCamera != isFrontCamera ||
        oldDelegate.renderWidth != renderWidth ||
        oldDelegate.renderHeight != renderHeight ||
        oldDelegate.isPoseCorrect != isPoseCorrect;
  }
}