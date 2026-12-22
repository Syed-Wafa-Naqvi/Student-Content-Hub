import 'package:dio/dio.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';

class AIRepository {
  final Dio _dio;
  AIRepository(this._dio);

  Future<ResourceContentData> fetchResourceContent(int resourceId, {int? page}) async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>(
      'ai/resources/$resourceId/content/',
      queryParameters: page != null ? {'page': page} : null,
    );
    return ResourceContentData.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<List<Map<String, dynamic>>> fetchArtifacts(
    int resourceId, {
    String? artifactType,
    String? language,
    int? pageNumber,
  }) async {
    final params = <String, dynamic>{
      if (artifactType != null) 'artifact_type': artifactType,
      if (language != null) 'language': language,
      if (pageNumber != null) 'page_number': pageNumber,
    };
    // @api App: backend API request
    final res = await _dio.get<dynamic>(
      'ai/resources/$resourceId/artifacts/',
      queryParameters: params.isEmpty ? null : params,
    );
    final list = (res.data is Map ? res.data['data'] : res.data) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> saveArtifact({
    required int resourceId,
    required String artifactType,
    required String language,
    int? pageNumber,
    String title = '',
    String contentText = '',
    Map<String, dynamic> contentJson = const {},
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/resources/$resourceId/artifacts/',
      data: {
        'artifact_type': artifactType,
        'language': language,
        'page_number': pageNumber,
        'title': title,
        'content_text': contentText,
        'content_json': contentJson,
      },
    );
    final data = (res.data is Map ? res.data['data'] : res.data) as Map? ?? const {};
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> fetchCoursePastPapersContext(String courseCode) async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/courses/${Uri.encodeComponent(courseCode)}/past-papers-context/');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> saveCourseExamPattern({
    required String courseCode,
    required String language,
    required String contentText,
  }) async {
    // @api App: backend API request
    await _dio.post<dynamic>(
      'ai/courses/${Uri.encodeComponent(courseCode)}/exam-pattern/',
      data: {'language': language, 'content_text': contentText},
    );
  }

  Future<List<Map<String, dynamic>>> fetchSearchContext() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/search-context/');
    final list = (res.data is Map ? res.data['items'] : const <dynamic>[]) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> extractUploadedFile({
    required List<int> bytes,
    required String filename,
  }) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    // @api App: backend API request
    final res = await _dio.post<dynamic>('ai/extract-upload/', data: formData);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> saveResourceOcrText({
    required int resourceId,
    required String text,
  }) async {
    // @api App: backend API request
    await _dio.post<dynamic>('ai/resources/$resourceId/ocr-text/', data: {'text': text});
  }

  Future<List<Map<String, dynamic>>> retrieveCourseChunks({
    required String courseCode,
    required String query,
  }) async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>(
      'ai/courses/${Uri.encodeComponent(courseCode)}/retrieve/',
      queryParameters: {'q': query},
    );
    final list = (res.data is Map ? res.data['chunks'] : const <dynamic>[]) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // Tutor & Helpdesk Sessions
  Future<List<Map<String, dynamic>>> fetchTutorSessions({String? mode}) async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>(
      'ai/tutor/sessions/',
      queryParameters: mode != null ? {'mode': mode} : null,
    );
    final list = res.data is Map && res.data['results'] is List
        ? res.data['results'] as List
        : (res.data is List ? res.data as List : const <dynamic>[]);
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> createTutorSession({
    int? resourceId,
    String courseCode = '',
    required String mode,
    required String title,
    String language = 'en',
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/tutor/sessions/',
      data: {
        'resource': resourceId,
        'course_code': courseCode,
        'mode': mode,
        'title': title,
        'language': language,
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> deleteTutorSession(int sessionId) async {
    // @api App: backend API request
    await _dio.delete<dynamic>('ai/tutor/sessions/$sessionId/');
  }

  Future<Map<String, dynamic>> addTutorMessage({
    required int sessionId,
    required String role,
    required String content,
    int? pageRef,
    String? language,
    List<Map<String, dynamic>>? sources,
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/tutor/sessions/$sessionId/messages/',
      data: {
        'role': role,
        'content': content,
        'page_ref': pageRef,
        if (language != null) 'language': language,
        if (sources != null) 'sources_json': sources,
      },
    );
    final data = (res.data is Map ? res.data['data'] : res.data) as Map? ?? const {};
    return Map<String, dynamic>.from(data);
  }

  // Practice Quizzes & Opt-in Weak Topics
  Future<List<Map<String, dynamic>>> fetchQuizzes() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/quizzes/');
    final list = res.data is Map && res.data['results'] is List
        ? res.data['results'] as List
        : (res.data is List ? res.data as List : const <dynamic>[]);
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> saveQuiz({
    int? resourceId,
    required String courseCode,
    required String title,
    required String language,
    required bool trackWeakTopics,
    required List<QuizQuestion> questions,
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/quizzes/',
      data: {
        'resource': resourceId,
        'course_code': courseCode,
        'title': title,
        'language': language,
        'track_weak_topics': trackWeakTopics,
        'questions_json': questions.map((q) => q.toJson()).toList(),
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> deleteQuiz(int quizId) async {
    // @api App: backend API request
    await _dio.delete<dynamic>('ai/quizzes/$quizId/');
  }

  Future<Map<String, dynamic>> submitQuizAttempt({
    required int quizId,
    required Map<String, String> answers,
    required QuizGradeResult gradeResult,
    required bool trackWeakTopics,
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/quizzes/$quizId/submit/',
      data: {
        'answers_json': answers,
        'score': gradeResult.score,
        'total_questions': gradeResult.totalQuestions,
        'feedback_json': {
          'overall_feedback': gradeResult.overallFeedback,
          'per_question': gradeResult.perQuestion.map((e) => e.toJson()).toList(),
        },
        'track_weak_topics': trackWeakTopics,
        'weak_topics': trackWeakTopics ? gradeResult.weakTopics : const <dynamic>[],
      },
    );
    final data = (res.data is Map ? res.data['data'] : res.data) as Map? ?? const {};
    return Map<String, dynamic>.from(data);
  }

  Future<List<Map<String, dynamic>>> fetchWeakTopics() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/weak-topics/');
    final list = (res.data is Map ? res.data['data'] : res.data) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> toggleWeakTopicResolved(int id) async {
    // @api App: backend API request
    await _dio.post<dynamic>('ai/weak-topics/$id/');
  }

  Future<void> deleteWeakTopic(int id) async {
    // @api App: backend API request
    await _dio.delete<dynamic>('ai/weak-topics/$id/');
  }

  Future<void> clearWeakTopics() async {
    // @api App: backend API request
    await _dio.delete<dynamic>('ai/weak-topics/');
  }

  // Study Plans
  Future<List<Map<String, dynamic>>> fetchStudyPlans() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/study-plans/');
    final list = (res.data is Map ? res.data['data'] : res.data) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> saveStudyPlan({
    required String title,
    required List<Map<String, dynamic>> examDates,
    required List<Map<String, dynamic>> deadlines,
    required List<String> timetable,
    required String language,
    required String aiAdvice,
    required List<Map<String, dynamic>> items,
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/study-plans/',
      data: {
        'title': title,
        'exam_dates_json': examDates,
        'deadlines_json': deadlines,
        'timetable_json': timetable,
        'language': language,
        'ai_advice': aiAdvice,
        'items': items,
      },
    );
    final data = (res.data is Map ? res.data['data'] : res.data) as Map? ?? const {};
    return Map<String, dynamic>.from(data);
  }

  Future<void> deleteStudyPlan(int planId) async {
    // @api App: backend API request
    await _dio.delete<dynamic>('ai/study-plans/$planId/');
  }

  Future<void> toggleStudyPlanItem(int itemId, bool isCompleted) async {
    // @api App: backend API request
    await _dio.patch<dynamic>('ai/study-plan-items/$itemId/', data: {'is_completed': isCompleted});
  }

  // Admin AI
  Future<List<Map<String, dynamic>>> fetchAdminModerationContext() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/admin/moderation-context/');
    final list = (res.data is Map ? res.data['items'] : const <dynamic>[]) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> saveAdminReportInsight({
    required int reportId,
    required AdminReportTriage triage,
    bool applyNote = false,
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/admin/reports/$reportId/insight/',
      data: {
        'severity': triage.severity,
        'recommended_action': triage.recommendedAction,
        'summary': triage.summary,
        'draft_admin_note': triage.draftAdminNote,
        'apply_note': applyNote,
      },
    );
    final data = (res.data is Map ? res.data['data'] : res.data) as Map? ?? const {};
    return Map<String, dynamic>.from(data);
  }

  Future<List<Map<String, dynamic>>> fetchAdminCatalogAuditContext() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/admin/catalog-audit/');
    final list = (res.data is Map ? res.data['items'] : const <dynamic>[]) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> saveAdminCatalogAudit({
    required int resourceId,
    required AdminMetadataSuggestion suggestion,
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/admin/resources/$resourceId/audit/',
      data: {
        'suggested_department': suggestion.suggestedDepartment,
        'suggested_semester': suggestion.suggestedSemester,
        'suggested_course_code': suggestion.suggestedCourseCode,
        'suggested_description': suggestion.suggestedDescription,
        'suggested_tags_json': suggestion.suggestedTags,
        'summary': suggestion.summary,
      },
    );
    final data = (res.data is Map ? res.data['data'] : res.data) as Map? ?? const {};
    return Map<String, dynamic>.from(data);
  }

  Future<void> applyAdminCatalogAudit(int resourceId) async {
    // @api App: backend API request
    await _dio.post<dynamic>('ai/admin/resources/$resourceId/apply-audit/', data: <String, dynamic>{});
  }

  // Diagnostic AI Error Logging (persisted to backend logger & SQLite for admins)
  Future<void> reportErrorLog({
    required String contextTag,
    required String platform,
    required String errorMessage,
    String stackTrace = '',
  }) async {
    if (errorMessage.trim().isEmpty) return;
    try {
      // @api App: backend API request
      await _dio.post<dynamic>(
        'ai/logs/error/',
        data: {
          'context_tag': contextTag,
          'platform': platform,
          'error_message': errorMessage,
          'stack_trace': stackTrace,
        },
      );
    } catch (_) {
      // Never cascade logging failures back into the UI
    }
  }

  Future<List<Map<String, dynamic>>> fetchAdminErrorLogs() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/admin/error-logs/');
    final list = (res.data is Map ? res.data['items'] : const <dynamic>[]) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> fetchVivaSessions() async {
    // @api App: backend API request
    final res = await _dio.get<dynamic>('ai/viva/sessions/');
    final list = (res.data is Map ? res.data['items'] : const <dynamic>[]) as List? ?? const <dynamic>[];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> saveVivaSession({
    required String courseCode,
    required int numQuestions,
    required double scoreOutOf10,
    required List<Map<String, dynamic>> questions,
    required List<Map<String, dynamic>> turns,
    required Map<String, dynamic> summary,
  }) async {
    // @api App: backend API request
    final res = await _dio.post<dynamic>(
      'ai/viva/sessions/',
      data: {
        'course_code': courseCode,
        'num_questions': numQuestions,
        'score_out_of_10': scoreOutOf10,
        'questions_json': questions,
        'turns_json': turns,
        'summary_json': summary,
      },
    );
    final data = (res.data is Map ? res.data['data'] : res.data) as Map<dynamic, dynamic>? ?? const <dynamic, dynamic>{};
    return Map<String, dynamic>.from(data);
  }
}
