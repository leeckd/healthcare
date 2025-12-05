// lib/pose_detection_screen.dart
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'movenet.dart';
import 'widgets/pose_painter.dart';
import 'pose_classifier.dart';

//////////////////////////////////////////////////////
/// MoveNet + Camera 화면
//////////////////////////////////////////////////////
class PoseDetectionScreen extends StatefulWidget {
  final List<CameraDescription> allCameras;

  const PoseDetectionScreen({super.key, required this.allCameras});

  @override
  _PoseDetectionScreenState createState() => _PoseDetectionScreenState();
}

class _PoseDetectionScreenState extends State<PoseDetectionScreen> {
  CameraController? _cameraController;
  MoveNet moveNet = MoveNet();
  PoseClassifier poseClassifier = PoseClassifier();

  List<List<double>> _keypoints = [];
  int _cameraIndex = 0;
  bool _isProcessing = false;

  // 자세 상태 및 운동 이름 변수
  bool _isPoseCorrect = false;
  String _currentExerciseName = '대기 중';
  double _lastMaxScore = 0.0;

  // 🚨 [수정 반영] 모델 출력인 4개 클래스 (인덱스 0, 1, 2, 3)에 맞춥니다.
  static const Map<int, String> _exerciseClasses = {
    0: '부정확 / 대기',
    1: '포어풋',
    2: '미드풋',
    3: '리어풋',
  };

  @override
  void initState() {
    super.initState();
    moveNet.loadModel();
    poseClassifier.loadModel();

    _cameraIndex = widget.allCameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
    if (_cameraIndex == -1) _cameraIndex = 0;

    initCamera(_cameraIndex);
  }

  // 자세 비교 함수: TFLite 분류 모델 사용
  Future<void> _checkPoseCorrectness(List<List<double>> currentKeypoints) async {
    if (currentKeypoints.isEmpty) {
      if (_isPoseCorrect != false) {
        setState(() {
          _isPoseCorrect = false;
          _currentExerciseName = '감지 안 됨';
          _lastMaxScore = 0.0;
        });
      }
      return;
    }

    final List<String> scores = currentKeypoints.sublist(0, 5).map((kp) => kp[2].toStringAsFixed(2)).toList();
    print('Classifier Input Scores (First 5 KPs): $scores');

    final List<double>? result;

    try {
      result = await poseClassifier.classifyPose(currentKeypoints);
    } catch (e) {
      print('🚨 CRITICAL ERROR: Pose classification failed due to TFLite model error: $e');
      return;
    }

    if (result == null) {
      print('🚨 WARNING: Pose classification result is null. Model likely failed to run or load.');
      return;
    }

    final int bestClassIndex = result[0].toInt();
    final double maxScore = result[1];

    // TFLite 모델이 내뱉는 최종 결과와 점수를 명확히 출력
    print('>>>> TFLITE OUTPUT (Index, Score): [${bestClassIndex}, ${maxScore.toStringAsFixed(2)}]');

    // 정확하다고 판단할 신뢰도 임계값을 0.10으로 유지
    const double CLASSIFICATION_CONFIDENCE_THRESHOLD = 0.10;

    final bool isCorrect =
        bestClassIndex != 0 && maxScore > CLASSIFICATION_CONFIDENCE_THRESHOLD;

    final String detectedName = _exerciseClasses[bestClassIndex] ?? '알 수 없음';

    // 상태 업데이트 로직
    bool shouldUpdate = false;
    if (_isPoseCorrect != isCorrect) {
      _isPoseCorrect = isCorrect;
      shouldUpdate = true;
    }
    if (_currentExerciseName != detectedName) {
      _currentExerciseName = detectedName;
      shouldUpdate = true;
    }
    if (_lastMaxScore != maxScore) {
      _lastMaxScore = maxScore;
      shouldUpdate = true;
    }


    if (shouldUpdate) {
      setState(() {
        print('Detected: $_currentExerciseName, Score: ${maxScore.toStringAsFixed(2)}, Correct: $_isPoseCorrect');
      });
    }
  }

  Future<void> initCamera(int index) async {
    // 1. 기존 컨트롤러 정리
    await _cameraController?.dispose();

    // 🚨 [수정 반영] dispose된 컨트롤러 접근 오류 방지:
    if (mounted) {
      setState(() {
        _cameraController = null;
      });
    }

    // 새 컨트롤러 생성
    _cameraController = CameraController(
      widget.allCameras[index],
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _cameraController!.initialize();
    } catch (e) {
      print('Camera initialization error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('카메라 초기화에 실패했습니다. 권한을 확인하거나 앱을 다시 시작하세요.')),
        );
      }
      return;
    }

    _cameraController!.startImageStream((image) async {
      if (_isProcessing) return;
      _isProcessing = true;

      try {
        final result = await moveNet.estimatePose(image);
        if (mounted) {
          if (result != null && result.isNotEmpty) {
            _checkPoseCorrectness(result); // 자세 정확성 확인
            setState(() => _keypoints = result);
          } else {
            if (_isPoseCorrect != false || _currentExerciseName != '감지 안 됨') {
              setState(() {
                _isPoseCorrect = false;
                _currentExerciseName = '감지 안 됨';
                _lastMaxScore = 0.0;
              });
            }
          }
        }
      } catch (e) {
        print('Pose estimation error: $e');
      }

      _isProcessing = false;
    });

    // 2. 초기화 완료 후 최종 setState 호출
    if (mounted) {
      setState(() {});
    }
  }

  void switchCamera() {
    final nextIndex = (_cameraIndex + 1) % widget.allCameras.length;
    _cameraIndex = nextIndex;
    initCamera(_cameraIndex);
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    moveNet.dispose();
    poseClassifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // _cameraController가 null이거나 초기화 중이면 로딩 화면 반환
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
        )),
        backgroundColor: Colors.black,
      );
    }

    final bool isFrontCamera =
        _cameraController!.description.lensDirection == CameraLensDirection.front;

    final camera = _cameraController!.value;

    final double imageWidth = camera.previewSize!.height;
    final double imageHeight = camera.previewSize!.width;
    final double imageRatio = imageWidth / imageHeight;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          final screenHeight = constraints.maxHeight;

          double renderWidth = screenWidth;
          double renderHeight = screenWidth / imageRatio;
          double offsetX = 0.0;
          double offsetY = (screenHeight - renderHeight) / 2;

          if (renderHeight < screenHeight) {
            renderHeight = screenHeight;
            renderWidth = screenHeight * imageRatio;
            offsetX = (screenWidth - renderWidth) / 2;
            offsetY = 0.0;
          }

          return Stack(
            children: [
              // 1. 카메라 미리보기
              Positioned.fill(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: imageWidth,
                    height: imageHeight,
                    child: CameraPreview(_cameraController!),
                  ),
                ),
              ),

              // 2. 포즈 스켈레톤 오버레이
              if (_keypoints.isNotEmpty)
                Positioned(
                  left: offsetX,
                  top: offsetY,
                  width: renderWidth,
                  height: renderHeight,
                  child: CustomPaint(
                    painter: PosePainter(
                      keypoints: _keypoints,
                      imageWidth: imageWidth,
                      imageHeight: imageHeight,
                      renderWidth: renderWidth,
                      renderHeight: renderHeight,
                      isFrontCamera: isFrontCamera,
                      isPoseCorrect: _isPoseCorrect,
                    ),
                    child: Container(),
                  ),
                ),

              // 3. 카메라 전환 버튼
              Positioned(
                top: 50,
                right: 20,
                child: FloatingActionButton(
                  onPressed: switchCamera,
                  child: const Icon(Icons.cameraswitch),
                ),
              ),

              // 4. 자세 정확성 텍스트 피드백 표시 (점수 포함)
              Positioned(
                bottom: 20,
                left: 20,
                child: Text(
                  '운동: $_currentExerciseName (점수: ${_lastMaxScore.toStringAsFixed(2)})\n자세: ${_isPoseCorrect ? '정확함 (녹색)' : '부정확함 (빨간색)'}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _isPoseCorrect ? Colors.green : Colors.red,
                    backgroundColor: Colors.black54,
                  ),
                ),
              ),
            ], // Stack children 끝
          ); // Stack 끝
        }, // LayoutBuilder builder 끝
      ), // LayoutBuilder 끝
    ); // Scaffold 끝
  } // build 메서드 끝
} // _PoseDetectionScreenState 클래스 끝