import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../entities/report.dart';

enum ReportType { inaccuracy, inappropriate, copyright, other }

abstract class ReportRepository {
  Future<Either<Failure, List<Report>>> fetchReports({int? page});

  Future<Either<Failure, Unit>> createReport({
    required dynamic resourceId,
    ReportType? type,
    required String reason,
    String? description,
  });

  Future<Either<Failure, Unit>> submitReport({
    required dynamic resourceId,
    required String reason,
    String? description,
  });

  Future<Either<Failure, Unit>> deleteReport({required dynamic reportId});
}