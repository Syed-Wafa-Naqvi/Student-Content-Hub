import 'package:fpdart/fpdart.dart';
import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/report.dart';
import '../../domain/repositories/report_repository.dart';
import '../datasources/report_remote_datasource.dart';

class ReportRepositoryImpl implements ReportRepository {
  final ReportRemoteDataSource remoteDataSource;

  ReportRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, Unit>> createReport({
    required dynamic resourceId,
    ReportType? type,
    required String reason,
    String? description,
  }) async {
    try {
      await remoteDataSource.createReport(
        resourceId: resourceId,
        reason: reason,
        description: description,
      );
      return const Right(unit);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on ValidationException catch (e) {
      return Left(ValidationFailure(message: e.message, errors: e.errors));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on DioException catch (e) {
      return Left(ServerFailure(message: e.message ?? 'An unexpected server error occurred'));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Unit>> submitReport({
    required dynamic resourceId,
    required String reason,
    String? description,
  }) {
    return createReport(
      resourceId: resourceId,
      reason: reason,
      description: description,
    );
  }

  @override
  Future<Either<Failure, List<Report>>> fetchReports({int? page}) async {
    try {
      final reports = await remoteDataSource.fetchReports(page: page);
      return Right(reports.map((r) => r.toEntity()).toList());
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteReport({required dynamic reportId}) async {
    try {
      await remoteDataSource.deleteReport(reportId: reportId);
      return const Right(unit);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }
}