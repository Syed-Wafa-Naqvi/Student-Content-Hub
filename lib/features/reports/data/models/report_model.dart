import '../../domain/entities/report.dart';

class ReportModel extends Report {
  final String? resourceTitle;
  final String? reporterUsername;
  final String? adminNotes;

  const ReportModel({
    required super.id,
    required super.resourceId,
    required super.userId,
    required super.reason,
    required super.description,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.resourceTitle,
    this.reporterUsername,
    this.adminNotes,
  });

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    final reasonStr = (json['reason']?.toString() ?? 'other').toLowerCase();
    ReportReason reason = ReportReason.other;
    if (reasonStr.contains('inaccura')) {
      reason = ReportReason.inaccuracy;
    } else if (reasonStr.contains('inappropriat')) {
      reason = ReportReason.inappropriate;
    } else if (reasonStr.contains('copyright')) {
      reason = ReportReason.copyright;
    }

    final statusStr = (json['status']?.toString() ?? 'pending').toLowerCase();
    ReportStatus status = ReportStatus.pending;
    if (statusStr.contains('review')) {
      status = ReportStatus.reviewed;
    } else if (statusStr.contains('resolv')) {
      status = ReportStatus.resolved;
    } else if (statusStr.contains('dismiss')) {
      status = ReportStatus.dismissed;
    }

    return ReportModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      resourceId: json['resource'] is int
          ? json['resource'] as int
          : int.tryParse(json['resource_id']?.toString() ?? json['resource']?.toString() ?? '0') ?? 0,
      userId: json['reporter'] is int
          ? json['reporter'] as int
          : int.tryParse(json['user_id']?.toString() ?? json['reporter']?.toString() ?? '0') ?? 0,
      resourceTitle: json['resource_title']?.toString(),
      reporterUsername: json['reporter_username']?.toString(),
      reason: reason,
      description: json['description']?.toString() ?? json['details']?.toString() ?? '',
      status: status,
      adminNotes: json['admin_notes']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'resource': resourceId,
      'reporter': userId,
      'reason': reason.name,
      'description': description,
      'status': status.name,
      'admin_notes': adminNotes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Report toEntity() => this;
}