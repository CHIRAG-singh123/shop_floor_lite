// Stub file for web platform
// This file is used when dart:io is not available (web platform)

import 'dart:typed_data';

// Stub types for web
class FileSystemEntity {
  final String path;
  FileSystemEntity(this.path);
  
  Future<void> delete() async {}
  Future<FileStat> stat() async => FileStat(this, 0, DateTime.now());
}

class File extends FileSystemEntity {
  File(String path) : super(path);
  
  File get absolute => File(path);
  Future<DateTime> lastModified() async => DateTime.now();
  bool existsSync() => false;
  
  Future<bool> exists() async => false;
  Future<File> copy(String newPath) async => File(newPath);
  Future<void> writeAsBytes(Uint8List bytes) async {}
  Future<Uint8List> readAsBytes() async => Uint8List(0);
  Future<int> length() async => 0;
}

class Directory extends FileSystemEntity {
  Directory(String path) : super(path);
  
  Future<bool> exists() async => false;
  Future<Directory> create({bool recursive = false}) async => Directory(path);
  Stream<FileSystemEntity> list() => const Stream.empty();
  Future<void> delete({bool recursive = false}) async {}
}

class FileStat {
  final FileSystemEntity? file;
  final int size;
  final DateTime modified;
  FileStat(this.file, this.size, this.modified);
}
