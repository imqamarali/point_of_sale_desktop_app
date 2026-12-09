// Stub file for web - provides empty implementations
// This file is used when compiling for web where dart:io is not available

class Directory {
  Directory(String path);
  static Directory get current =>
      throw UnimplementedError('Directory.current not available on web');
  Future<bool> exists() => Future.value(false);
  Future<Directory> create({bool recursive = false}) =>
      throw UnimplementedError('Directory.create not available on web');
  String get path => '';
}

class File {
  File(String path);
  Future<bool> exists() => Future.value(false);
  Future<String> readAsString() =>
      throw UnimplementedError('File.readAsString not available on web');
  Future<File> writeAsString(String contents) =>
      throw UnimplementedError('File.writeAsString not available on web');
  String get path => '';
}
