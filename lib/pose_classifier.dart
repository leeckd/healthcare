// lib/pose_classifier.dart
import 'dart:math';
import 'dart:typed_data'; // Float32List 사용을 위해 다시 추가
import 'package:tflite_flutter/tflite_flutter.dart';

class PoseClassifier {
  Interpreter? _interpreter;
  bool _isModelLoaded = false;

  Future<void> loadModel() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/converted_pose_model.tflite');
      _isModelLoaded = true;
      print('✅ Pose Classifier model loaded successfully.');

      final outputTensor = _interpreter!.getOutputTensor(0);
      print('>>> TFLITE OUTPUT TENSOR SHAPE: ${outputTensor.shape}');

    } catch (e) {
      print('❌ Failed to load Pose Classifier model: $e');
      _isModelLoaded = false;
    }
  }

  void dispose() {
    _interpreter?.close();
  }

  Future<List<double>?> classifyPose(List<List<double>> currentKeypoints) async {
    if (!_isModelLoaded || _interpreter == null) {
      print('Classifier not loaded or ready.');
      return null;
    }

    // 1. 입력 데이터 Flattening (17 * 3 = 51개의 double)
    List<double> flatInput = [];
    for (var keypoint in currentKeypoints) {
      flatInput.addAll(keypoint);
    }

    // 🚨 [최종 시도 수정]
    // 1차원 List<double>을 Float32List로 변환하여 메모리 타입을 명시합니다.
    var floatInput = Float32List.fromList(flatInput);

    // run 메서드에 Float32List를 [1, 51] 텐서로 전달하기 위해 List로 감쌉니다.
    // 이 방식이 TFLite 런타임에 가장 명시적인 Float32 텐서 정보를 전달합니다.
    var input = [floatInput];

    // 2. 출력 버퍼 준비 (크기 4로 최종 확정)
    // 출력 버퍼도 Float32List를 사용합니다.
    var output = Float32List(4).reshape([1, 4]);

    try {
      // 3. 모델 실행
      _interpreter!.run(input, output);
    } catch (e) {
      print('❌ TFLite model execution failed: $e');
      print('DEBUG: Input list size: ${flatInput.length}');
      return null;
    }

    // 4. 결과 분석
    List<double> probabilities = output.first.cast<double>();

    int bestClassIndex = 0;
    double maxScore = 0.0;

    for (int i = 0; i < probabilities.length; i++) {
      if (probabilities[i] > maxScore) {
        maxScore = probabilities[i];
        bestClassIndex = i;
      }
    }

    return [bestClassIndex.toDouble(), maxScore];
  }
}