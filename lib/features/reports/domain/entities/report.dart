import 'package:equatable/equatable.dart';

enum ReportReason {
  inaccuracy,
  inappropriate,
  copyright,
  other,
}

enum ReportStatus {
  pending,
  reviewed,
  resolved,
  dismissed,
}

class Report extends Equatable {
  final int id;
  final int resourceId;
  final int userId;
  final ReportReason reason;
  final String description;
  final ReportStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Report({
    required this.id,
    required this.resourceId,
    required this.userId,
    required this.reason,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  Report copyWith({
    int? id,
    int? resourceId,
    int? userId,
    ReportReason? reason,
    String? description,
    ReportStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Report(
      id: id ?? this.id,
      resourceId: resourceId ?? this.resourceId,
      userId: userId ?? this.userId,
      reason: reason ?? this.reason,
      description: description ?? this.description,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        resourceId,
        userId,
        reason,
        description,
        status,
        createdAt,
        updatedAt,
      ];
}