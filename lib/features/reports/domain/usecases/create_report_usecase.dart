import 'package:fpdart/fpdart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/report_repository.dart';
import '../../presentation/providers/report_provider.dart';

class CreateReportParams {
  final int resourceId;
  final String reason;
  final String? description;

  const CreateReportParams({
    required this.resourceId,
    required this.reason,
    this.description,
  });
}

class CreateReportUseCase {
  final ReportRepository _repository;

  const CreateReportUseCase(this._repository);

  Future<Either<Failure, Unit>> call(CreateReportParams params) async {
    return await _repository.createReport(
      resourceId: params.resourceId,
      reason: params.reason,
      description: params.description,
    );
  }
}

final createReportUseCaseProvider = Provider<CreateReportUseCase>((ref) {
  final repository = ref.watch(reportRepositoryProvider);
  return CreateReportUseCase(repository);
});