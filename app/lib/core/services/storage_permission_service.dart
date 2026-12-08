import 'package:flutter/services.dart';

class StoragePermissionService {
  static const MethodChannel _channel = MethodChannel(
    'com.example.docfinder/documents',
  );

  Future<bool> requestStoragePermission() async =>
      await _channel.invokeMethod<bool>('pickFolder') ?? false;

  Future<bool> checkStoragePermission() async =>
      await _channel.invokeMethod<bool>('hasFolder') ?? false;

  Future<bool> supportsAllFilesAccess() async =>
      await _channel.invokeMethod<bool>('supportsAllFilesAccess') ?? false;

  Future<bool> checkAllFilesAccess() async =>
      await _channel.invokeMethod<bool>('hasAllFilesAccess') ?? false;

  Future<bool> requestAllFilesAccess() async =>
      await _channel.invokeMethod<bool>('requestAllFilesAccess') ?? false;

  Future<List<String>> getAccessibleStorageRoots() async {
    final roots = await _channel.invokeListMethod<String>(
      'accessibleStorageRoots',
    );
    if (roots == null || roots.isEmpty) {
      throw StateError('Android did not return a readable storage volume.');
    }
    return roots;
  }

  Future<String?> getSelectedFolderName() =>
      _channel.invokeMethod<String>('selectedFolderName');
}
