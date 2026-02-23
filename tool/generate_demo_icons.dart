import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  final base = _buildBaseIcon(1024);

  _writePng(base, 'assets/icons/app_icon.png');

  _writeAndroidIconSet(base);
  _writeWindowsIco(base);
}

img.Image _buildBaseIcon(int size) {
  final image = img.Image(width: size, height: size);
  final background = img.ColorRgb8(230, 242, 255);
  final primary = img.ColorRgb8(30, 124, 134);
  final secondary = img.ColorRgb8(245, 245, 245);

  img.fill(image, color: background);

  final crossWidth = (size * 0.18).round();
  final crossLength = (size * 0.6).round();
  final center = (size / 2).round();

  final crossLeft = center - (crossWidth ~/ 2);
  final crossTop = center - (crossLength ~/ 2);

  img.fillRect(
    image,
    x1: crossLeft,
    y1: crossTop,
    x2: crossLeft + crossWidth,
    y2: crossTop + crossLength,
    color: primary,
  );

  img.fillRect(
    image,
    x1: center - (crossLength ~/ 2),
    y1: center - (crossWidth ~/ 2),
    x2: center + (crossLength ~/ 2),
    y2: center + (crossWidth ~/ 2),
    color: primary,
  );

  final pillWidth = (size * 0.36).round();
  final pillHeight = (size * 0.12).round();
  final pillX = center - (pillWidth ~/ 2);
  final pillY = center + (size * 0.25).round();

  img.fillRect(
    image,
    x1: pillX,
    y1: pillY,
    x2: pillX + pillWidth,
    y2: pillY + pillHeight,
    color: secondary,
  );

  img.fillRect(
    image,
    x1: pillX + (pillWidth * 0.5).round(),
    y1: pillY,
    x2: pillX + pillWidth,
    y2: pillY + pillHeight,
    color: img.ColorRgb8(210, 230, 240),
  );

  return image;
}

void _writeAndroidIconSet(img.Image base) {
  const androidSizes = {
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
  };

  for (final entry in androidSizes.entries) {
    final resized = img.copyResize(base, width: entry.value, height: entry.value);
    final dir = 'android/app/src/main/res/${entry.key}';
    Directory(dir).createSync(recursive: true);
    _writePng(resized, '$dir/ic_launcher.png');
    _writePng(resized, '$dir/ic_launcher_round.png');
  }
}

void _writeWindowsIco(img.Image base) {
  final icon = img.copyResize(base, width: 256, height: 256);
  final bytes = img.encodeIco(icon);
  final path = 'windows/runner/resources/app_icon.ico';
  File(path).writeAsBytesSync(bytes);
}

void _writePng(img.Image image, String path) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(img.encodePng(image));
}
