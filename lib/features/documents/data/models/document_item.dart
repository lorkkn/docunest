import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/date_format.dart';

/// How close a document is to its expiry date.
enum ExpiryStatus { none, valid, upcoming, overdue }

/// An electronic copy attached to a document.
///
/// The file itself lives in cloud storage (Supabase Storage) at
/// [storagePath]; [url] is its public download link. Both are null only for
/// old placeholder entries created before lab 6.
class DocumentFile {
  final String id;
  final String name;
  final int sizeBytes;
  final String mimeType;
  final String? storagePath;
  final String? url;

  const DocumentFile({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.mimeType,
    this.storagePath,
    this.url,
  });

  bool get isImage => mimeType.startsWith('image/');

  /// True when the file was uploaded and can be shown or downloaded.
  bool get isStored => storagePath != null && url != null;

  /// "PDF", "JPG", "PNG" — from the file extension.
  String get typeLabel {
    final dot = name.lastIndexOf('.');
    return dot == -1 ? 'FILE' : name.substring(dot + 1).toUpperCase();
  }

  String get sizeLabel {
    if (sizeBytes >= 1024 * 1024) {
      return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(sizeBytes / 1024).ceil()} KB';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sizeBytes': sizeBytes,
    'mimeType': mimeType,
    'storagePath': storagePath,
    'url': url,
  };

  factory DocumentFile.fromJson(Map<String, dynamic> json) => DocumentFile(
    id: json['id'] as String,
    name: json['name'] as String,
    sizeBytes: (json['sizeBytes'] as num).toInt(),
    mimeType: json['mimeType'] as String,
    storagePath: json['storagePath'] as String?,
    url: json['url'] as String?,
  );
}

/// Which files can be attached to a document (FR 4.1.16).
abstract final class AttachmentRules {
  static const maxBytes = 10 * 1024 * 1024;
  static const allowedExtensions = ['pdf', 'jpg', 'jpeg', 'png'];

  static String? mimeTypeFor(String fileName) {
    final dot = fileName.lastIndexOf('.');
    final ext = dot == -1 ? '' : fileName.substring(dot + 1).toLowerCase();
    return switch (ext) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      _ => null,
    };
  }

  /// Reason why the file is rejected, or null when it can be attached.
  static String? validate(String fileName, int sizeBytes) {
    if (mimeTypeFor(fileName) == null) {
      return '“$fileName” is not a PDF, JPG or PNG file.';
    }
    if (sizeBytes > maxBytes) {
      return '“$fileName” is larger than 10 MB.';
    }
    return null;
  }
}

/// A personal document record (lab 2 spec, "Особисті документи").
class DocumentItem {
  /// Documents expiring within this many days are shown as "upcoming".
  static const upcomingWindowDays = 90;

  final String id;
  final String name;

  /// Null means the document is in "No category".
  final String? categoryId;
  final DateTime issueDate;

  /// Null means the document never expires ("No expiry").
  final DateTime? expiryDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<DocumentFile> files;

  const DocumentItem({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.issueDate,
    required this.expiryDate,
    required this.createdAt,
    required this.updatedAt,
    required this.files,
  });

  ExpiryStatus expiryStatus({DateTime? now}) {
    final expiry = expiryDate;
    if (expiry == null) return ExpiryStatus.none;
    final today = DateFormatter.dateOnly(now ?? DateTime.now());
    final days = DateFormatter.dateOnly(expiry).difference(today).inDays;
    if (days < 0) return ExpiryStatus.overdue;
    if (days <= upcomingWindowDays) return ExpiryStatus.upcoming;
    return ExpiryStatus.valid;
  }

  String get expiryLabel =>
      expiryDate == null ? 'No expiry' : DateFormatter.short(expiryDate!);

  /// Name of the first attached file, shown as "Filename" in the preview.
  String get primaryFileName => files.isEmpty ? '—' : files.first.name;

  DocumentItem copyWith({
    String? name,
    String? Function()? categoryId,
    DateTime? issueDate,
    DateTime? Function()? expiryDate,
    DateTime? updatedAt,
    List<DocumentFile>? files,
  }) {
    return DocumentItem(
      id: id,
      name: name ?? this.name,
      categoryId: categoryId != null ? categoryId() : this.categoryId,
      issueDate: issueDate ?? this.issueDate,
      expiryDate: expiryDate != null ? expiryDate() : this.expiryDate,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      files: files ?? this.files,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'categoryId': categoryId,
    'issueDate': issueDate.toIso8601String(),
    'expiryDate': expiryDate?.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'files': files.map((file) => file.toJson()).toList(),
  };

  factory DocumentItem.fromJson(Map<String, dynamic> json) => DocumentItem(
    id: json['id'] as String,
    name: json['name'] as String,
    categoryId: json['categoryId'] as String?,
    issueDate: DateTime.parse(json['issueDate'] as String),
    expiryDate: json['expiryDate'] == null
        ? null
        : DateTime.parse(json['expiryDate'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    files: (json['files'] as List<dynamic>)
        .map((file) => DocumentFile.fromJson(file as Map<String, dynamic>))
        .toList(),
  );

  /// Firestore fields of `users/{uid}/documents/{id}` (the id is the doc key).
  Map<String, dynamic> toFirestore() => {
    'name': name,
    'categoryId': categoryId,
    'issueDate': Timestamp.fromDate(issueDate),
    'expiryDate': expiryDate == null ? null : Timestamp.fromDate(expiryDate!),
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
    'files': files.map((file) => file.toJson()).toList(),
  };

  factory DocumentItem.fromFirestore(String id, Map<String, dynamic> data) =>
      DocumentItem(
        id: id,
        name: data['name'] as String,
        categoryId: data['categoryId'] as String?,
        issueDate: (data['issueDate'] as Timestamp).toDate(),
        expiryDate: (data['expiryDate'] as Timestamp?)?.toDate(),
        createdAt: (data['createdAt'] as Timestamp).toDate(),
        updatedAt: (data['updatedAt'] as Timestamp).toDate(),
        files: ((data['files'] as List<dynamic>?) ?? const [])
            .map(
              (file) =>
                  DocumentFile.fromJson(Map<String, dynamic>.from(file as Map)),
            )
            .toList(),
      );
}
