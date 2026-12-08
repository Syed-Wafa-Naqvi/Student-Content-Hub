enum StudyLanguage {
  english('en', 'English', 'English', false),
  romanUrdu('ur_roman', 'Roman Urdu', 'Roman Urdu (Aasan Lafzon Mein)', false),
  nastaliqUrdu('ur_nastaliq', 'Urdu (اردو)', 'Nastaliq Urdu (اردو)', true),
  custom('custom', 'Other Language', 'Custom Language', false);

  final String code;
  final String shortLabel;
  final String displayName;
  final bool isRtl;

  const StudyLanguage(this.code, this.shortLabel, this.displayName, this.isRtl);

  static StudyLanguage fromCode(String? code) {
    for (final lang in StudyLanguage.values) {
      if (lang.code == code) return lang;
    }
    return StudyLanguage.english;
  }

  String promptDirective([String? customLanguageName]) {
    switch (this) {
      case StudyLanguage.english:
        return 'Respond in clear, concise academic English.';
      case StudyLanguage.romanUrdu:
        return 'Respond in clear Roman Urdu (Urdu written in Latin/English alphabet, e.g., "Yeh concept is tarah kaam karta hai...") while keeping key technical terms in English for clarity.';
      case StudyLanguage.nastaliqUrdu:
        return 'Respond in clear Nastaliq Urdu script (اردو رسم الخط), keeping essential technical programming/scientific terms alongside their Urdu explanations so students can understand easily.';
      case StudyLanguage.custom:
        final target = (customLanguageName ?? '').trim();
        return target.isNotEmpty
            ? 'Respond in $target, keeping essential technical terms clear.'
            : 'Respond in clear academic English.';
    }
  }
}

class ResourcePageText {
  final int page;
  final String text;

  const ResourcePageText({required this.page, required this.text});

  factory ResourcePageText.fromJson(Map<String, dynamic> json) {
    return ResourcePageText(
      page: (json['page'] as num?)?.toInt() ?? 1,
      text: json['text']?.toString() ?? '',
    );
  }
}

class ResourceContentData {
  final int resourceId;
  final String title;
  final String description;
  final String courseCode;
  final String department;
  final String semester;
  final String resourceType;
  final String fileType;
  final String fileUrl;
  final int totalPages;
  final String extractionStatus;
  final String extractionMethod;
  final List<ResourcePageText> pages;
  final String fullText;

  const ResourceContentData({
    required this.resourceId,
    required this.title,
    required this.description,
    required this.courseCode,
    required this.department,
    required this.semester,
    required this.resourceType,
    required this.fileType,
    required this.fileUrl,
    required this.totalPages,
    required this.extractionStatus,
    this.extractionMethod = 'native',
    required this.pages,
    required this.fullText,
  });

  factory ResourceContentData.fromJson(Map<String, dynamic> json) {
    final res = json['resource'] is Map ? json['resource'] as Map<String, dynamic> : <String, dynamic>{};
    final rawPages = json['pages'] is List ? json['pages'] as List : const <dynamic>[];
    return ResourceContentData(
      resourceId: (res['id'] as num?)?.toInt() ?? 0,
      title: res['title']?.toString() ?? 'Study Document',
      description: res['description']?.toString() ?? '',
      courseCode: res['course_code']?.toString() ?? '',
      department: res['department']?.toString() ?? '',
      semester: res['semester']?.toString() ?? '',
      resourceType: res['resource_type']?.toString() ?? 'lecture_note',
      fileType: json['file_type']?.toString() ?? '',
      fileUrl: json['file_url']?.toString() ?? '',
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 0,
      extractionStatus: json['extraction_status']?.toString() ?? 'ok',
      extractionMethod: json['extraction_method']?.toString() ?? 'native',
      pages: rawPages.whereType<Map<String, dynamic>>().map(ResourcePageText.fromJson).toList(),
      fullText: json['full_text']?.toString() ?? '',
    );
  }
}

class SummaryResult {
  final String summary;
  final List<String> takeaways;
  final String selfCheckQuestion;

  const SummaryResult({
    required this.summary,
    required this.takeaways,
    this.selfCheckQuestion = '',
  });

  factory SummaryResult.fromJson(Map<String, dynamic> json) {
    final rawTakeaways = json['takeaways'] is List ? json['takeaways'] as List : const <dynamic>[];
    return SummaryResult(
      summary: json['summary']?.toString() ?? '',
      takeaways: rawTakeaways.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList(),
      selfCheckQuestion: json['self_check_question']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'summary': summary,
        'takeaways': takeaways,
        'self_check_question': selfCheckQuestion,
      };
}

class FlashcardItem {
  final String front;
  final String back;
  final int? sourceResourceId;
  final String? sourceResourceTitle;
  final int? sourcePage;

  const FlashcardItem({
    required this.front,
    required this.back,
    this.sourceResourceId,
    this.sourceResourceTitle,
    this.sourcePage,
  });

  factory FlashcardItem.fromJson(Map<String, dynamic> json) {
    return FlashcardItem(
      front: json['front']?.toString() ?? '',
      back: json['back']?.toString() ?? '',
      sourceResourceId: (json['source_resource_id'] as num?)?.toInt(),
      sourceResourceTitle: json['source_resource_title']?.toString(),
      sourcePage: (json['source_page'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'front': front,
        'back': back,
        if (sourceResourceId != null) 'source_resource_id': sourceResourceId,
        if (sourceResourceTitle != null) 'source_resource_title': sourceResourceTitle,
        if (sourcePage != null) 'source_page': sourcePage,
      };
}

class MindMapNode {
  final String label;
  final List<MindMapNode> children;

  const MindMapNode({required this.label, this.children = const []});

  factory MindMapNode.fromJson(Map<String, dynamic> json) {
    final rawChildren = json['children'] is List ? json['children'] as List : const <dynamic>[];
    return MindMapNode(
      label: json['label']?.toString() ?? 'Concept',
      children: rawChildren.whereType<Map<String, dynamic>>().map(MindMapNode.fromJson).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'children': children.map((c) => c.toJson()).toList(),
      };
}

class QuizQuestion {
  final String id;
  final String question;
  final String type; // 'mcq' | 'short'
  final List<String> options;
  final String correctAnswer;
  final String explanation;
  final String topic;
  final int? sourceResourceId;
  final String? sourceResourceTitle;
  final int? sourcePage;

  const QuizQuestion({
    required this.id,
    required this.question,
    required this.type,
    required this.options,
    required this.correctAnswer,
    required this.explanation,
    required this.topic,
    this.sourceResourceId,
    this.sourceResourceTitle,
    this.sourcePage,
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json, [int fallbackIdx = 1]) {
    final rawOpts = json['options'] is List ? json['options'] as List : const <dynamic>[];
    return QuizQuestion(
      id: (json['id'] ?? fallbackIdx).toString(),
      question: json['question']?.toString() ?? '',
      type: (json['type']?.toString() == 'short') ? 'short' : 'mcq',
      options: rawOpts.map((e) => e.toString()).toList(),
      correctAnswer: json['correct_answer']?.toString() ?? '',
      explanation: json['explanation']?.toString() ?? '',
      topic: json['topic']?.toString() ?? 'General',
      sourceResourceId: (json['source_resource_id'] as num?)?.toInt(),
      sourceResourceTitle: json['source_resource_title']?.toString(),
      sourcePage: (json['source_page'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'type': type,
        'options': options,
        'correct_answer': correctAnswer,
        'explanation': explanation,
        'topic': topic,
        if (sourceResourceId != null) 'source_resource_id': sourceResourceId,
        if (sourceResourceTitle != null) 'source_resource_title': sourceResourceTitle,
        if (sourcePage != null) 'source_page': sourcePage,
      };
}

class QuestionFeedbackItem {
  final String questionId;
  final bool isCorrect;
  final String feedback;
  final String topic;

  const QuestionFeedbackItem({
    required this.questionId,
    required this.isCorrect,
    required this.feedback,
    required this.topic,
  });

  factory QuestionFeedbackItem.fromJson(Map<String, dynamic> json) {
    return QuestionFeedbackItem(
      questionId: json['question_id']?.toString() ?? '',
      isCorrect: json['is_correct'] == true,
      feedback: json['feedback']?.toString() ?? '',
      topic: json['topic']?.toString() ?? 'General',
    );
  }

  Map<String, dynamic> toJson() => {
        'question_id': questionId,
        'is_correct': isCorrect,
        'feedback': feedback,
        'topic': topic,
      };
}

class QuizGradeResult {
  final double score;
  final int totalQuestions;
  final String overallFeedback;
  final List<QuestionFeedbackItem> perQuestion;
  final List<Map<String, String>> weakTopics;

  const QuizGradeResult({
    required this.score,
    required this.totalQuestions,
    required this.overallFeedback,
    required this.perQuestion,
    required this.weakTopics,
  });

  factory QuizGradeResult.fromJson(Map<String, dynamic> json) {
    final rawPerQ = json['per_question'] is List ? json['per_question'] as List : const <dynamic>[];
    final rawWeak = json['weak_topics'] is List ? json['weak_topics'] as List : const <dynamic>[];
    return QuizGradeResult(
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      totalQuestions: (json['total_questions'] as num?)?.toInt() ?? rawPerQ.length,
      overallFeedback: json['overall_feedback']?.toString() ?? '',
      perQuestion: rawPerQ.whereType<Map<String, dynamic>>().map(QuestionFeedbackItem.fromJson).toList(),
      weakTopics: rawWeak
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => {'topic': m['topic']?.toString() ?? '', 'feedback': m['feedback']?.toString() ?? ''})
          .where((m) => m['topic']!.isNotEmpty)
          .toList(),
    );
  }
}

class AISearchMatch {
  final int resourceId;
  final double score;
  final String reason;

  const AISearchMatch({
    required this.resourceId,
    required this.score,
    required this.reason,
  });

  factory AISearchMatch.fromJson(Map<String, dynamic> json) {
    return AISearchMatch(
      resourceId: (json['id'] as num?)?.toInt() ?? 0,
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      reason: json['reason']?.toString() ?? '',
    );
  }
}

class GeneratedStudyPlanResult {
  final String title;
  final String aiAdvice;
  final List<Map<String, dynamic>> items;

  const GeneratedStudyPlanResult({
    required this.title,
    required this.aiAdvice,
    required this.items,
  });

  factory GeneratedStudyPlanResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] is List ? json['items'] as List : const <dynamic>[];
    return GeneratedStudyPlanResult(
      title: json['title']?.toString() ?? 'AI Revision Plan',
      aiAdvice: json['ai_advice']?.toString() ?? '',
      items: rawItems.whereType<Map<String, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList(),
    );
  }
}

class AdminReportTriage {
  final String severity;
  final String recommendedAction;
  final String summary;
  final String draftAdminNote;

  const AdminReportTriage({
    required this.severity,
    required this.recommendedAction,
    required this.summary,
    required this.draftAdminNote,
  });

  factory AdminReportTriage.fromJson(Map<String, dynamic> json) {
    return AdminReportTriage(
      severity: json['severity']?.toString() ?? 'medium',
      recommendedAction: json['recommended_action']?.toString() ?? 'review',
      summary: json['summary']?.toString() ?? '',
      draftAdminNote: json['draft_admin_note']?.toString() ?? '',
    );
  }
}

class AdminMetadataSuggestion {
  final String suggestedDepartment;
  final String suggestedSemester;
  final String suggestedCourseCode;
  final String suggestedDescription;
  final List<String> suggestedTags;
  final String summary;

  const AdminMetadataSuggestion({
    required this.suggestedDepartment,
    required this.suggestedSemester,
    required this.suggestedCourseCode,
    required this.suggestedDescription,
    required this.suggestedTags,
    required this.summary,
  });

  factory AdminMetadataSuggestion.fromJson(Map<String, dynamic> json) {
    final rawTags = json['suggested_tags'] is List ? json['suggested_tags'] as List : const <dynamic>[];
    return AdminMetadataSuggestion(
      suggestedDepartment: json['suggested_department']?.toString() ?? '',
      suggestedSemester: json['suggested_semester']?.toString() ?? '',
      suggestedCourseCode: json['suggested_course_code']?.toString() ?? '',
      suggestedDescription: json['suggested_description']?.toString() ?? '',
      suggestedTags: rawTags.map((e) => e.toString()).toList(),
      summary: json['summary']?.toString() ?? '',
    );
  }
}

class ChatTurn {
  final String role; // 'user' | 'assistant'
  final String content;
  final int? pageRef;

  const ChatTurn({required this.role, required this.content, this.pageRef});
}
