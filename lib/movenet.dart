// lib/movenet.dart
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as imglib;
import 'package:camera/camera.dart';

class MoveNet {
  Interpreter? _interpreter;
  int inputSize = 192;
  bool _loaded = false;

  // 1. 모델 로드 (경로: assets/movenet.tflite)
  Future<void> loadModel({String modelName = 'movenet.tflite', int? inputSizeHint}) async {
    try {
      if (inputSizeHint != null) inputSize = inputSizeHint;

      final String fullPath = 'assets/$modelName';

      final ByteData data = await rootBundle.load(fullPath);
      final Uint8List bytes = data.buffer.asUint8List();

      _interpreter = Interpreter.fromBuffer(bytes, options: InterpreterOptions()..threads = 4);

      _loaded = true;
      print('🌟🌟 MoveNet model loaded successfully from buffer ($fullPath)! 🌟🌟');
    } catch (e) {
      _loaded = false;
      print('❌❌ ERROR LOADING MODEL: $e ❌❌');
      print('🚨 Failed to load from buffer. Check file name and existence: assets/movenet.tflite');
    }
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }

  /// 2. CameraImage (YUV420)를 RGB 이미지로 변환
  imglib.Image _convertCameraImage(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final imglib.Image img = imglib.Image(width, height);
    final Plane yPlane = image.planes[0];
    final Plane uPlane = image.planes[1];
    final Plane vPlane = image.planes[2];
    final Uint8List y = yPlane.bytes;
    final Uint8List u = uPlane.bytes;
    final Uint8List v = vPlane.bytes;
    final int uvRowStride = uPlane.bytesPerRow;
    final int uvPixelStride = uPlane.bytesPerPixel ?? 1;
    int yp = 0;
    for (int j = 0; j < height; j++) {
      for (int i = 0; i < width; i++) {
        final int uvIndex = (j ~/ 2) * uvRowStride + (i ~/ 2) * uvPixelStride;
        final int yVal = y[yp];
        final int uVal = u[uvIndex];
        final int vVal = v[uvIndex];
        int r = (yVal + (1.370705 * (vVal - 128))).round();
        int g = (yVal - (0.337633 * (uVal - 128)) - (0.698001 * (vVal - 128))).round();
        int b = (yVal + (1.732446 * (uVal - 128))).round();
        r = r.clamp(0, 255);
        g = g.clamp(0, 255);
        b = b.clamp(0, 255);
        img.setPixelRgba(i, j, r, g, b);
        yp++;
      }
    }
    return img;
  }

  /// 3. RGB 이미지를 MoveNet 입력 텐서 (int8) 형태로 전처리
  List<List<List<List<int>>>> _preprocess(imglib.Image src) {
    imglib.Image resized = imglib.copyResizeCropSquare(src, inputSize);
    final List<List<List<List<int>>>> input = List.generate(1, (_) =>
        List.generate(inputSize, (_) =>
            List.generate(inputSize, (_) =>
                List.filled(3, 0)
            )
        )
    );
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final int px = resized.getPixel(x, y);
        final int r = imglib.getRed(px);
        final int g = imglib.getGreen(px);
        final int b = imglib.getBlue(px);
        input[0][y][x][0] = r;
        input[0][y][x][1] = g;
        input[0][y][x][2] = b;
      }
    }
    return input;
  }

  /// 4. 포즈 추정 및 키포인트 반환
  Future<List<List<double>>> estimatePose(CameraImage image) async {
    if (!_loaded || _interpreter == null) {
      return [];
    }

    try {
      final imglib.Image img = _convertCameraImage(image);
      final input = _preprocess(img);

      // 모델 출력 형태 [1, 1, 17, 3]에 맞춰 버퍼 준비
      final output = List.filled(1 * 1 * 17 * 3, 0.0).reshape([1, 1, 17, 3]);

      _interpreter!.run(input, output);

      List<List<double>> finalKeypoints = [];
      double totalScore = 0.0;

      final List outputData = output[0][0];

      for (int i = 0; i < 17; i++) {
        final double yNorm = outputData[i][0];
        final double xNorm = outputData[i][1];
        final double score = outputData[i][2];

        totalScore += score;

        finalKeypoints.add([yNorm, xNorm, score]);
      }

      final double averageScore = totalScore / 17;

      // 🚨 [핵심 수정] 평균 신뢰도 필터링을 제거하여 모든 데이터를 PosePainter로 보냅니다.
      // PosePainter에서 개별 키포인트 신뢰도(0.5)를 기준으로 필터링합니다.
      print('Avg Confidence Score: ${averageScore.toStringAsFixed(2)}. Sending all 17 keypoints data to painter.');

      return finalKeypoints;

    } catch (e) {
      print('❌❌ ERROR during TFLite inference: $e ❌❌');
      return [];
    }
  }
}