import 'package:fpdart/fpdart.dart';
import '../errors/failures.dart';

typedef Result<T> = Future<Either<Failure, T>>;

typedef DataMap = Map<String, dynamic>;