import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';

class AIServiceException implements Exception {
  final String message;
  const AIServiceException(this.message);

  @override
  String toString() => message;
}

abstract class VaultAIService {
  Future<String> askCourseQA({
    required String courseCode,
    required List<Map<String, dynamic>> chunks,
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<String> explainSnippet({
    required String snippet,
    required StudyLanguage language,
    String? customLanguage,
    String level = 'Normal',
  });

  Future<String> transcribeImage({
    required Uint8List bytes,
    required String mimeType,
  });

  Future<Map<String, String>> transcribeAndStructureLectureAudio({
    required Uint8List bytes,
    required String mimeType,
  });

  Future<String> transcribeLectureAudio({
    required Uint8List audioBytes,
    required String mimeType,
    String style = 'roman_urdu',
  });

  Future<Map<String, dynamic>> suggestUploadMetadata({
    required String filename,
    required String extractedText,
    required List<String> existingCourses,
  });

  Future<String> analyzeUploadedDocument({
    required String filename,
    required String extractedText,
    required StudyLanguage language,
    String? customLanguage,
  });
  Future<SummaryResult> summarizePage({
    required String documentTitle,
    required String courseCode,
    required int pageNumber,
    required String pageText,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<SummaryResult> summarizeDocument({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<List<FlashcardItem>> generateFlashcards({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
    int count = 8,
  });

  Future<MindMapNode> generateMindMap({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<String> translateOrExplain({
    required String title,
    required String content,
    required StudyLanguage targetLanguage,
    String? customLanguage,
  });

  Future<String> checkPrerequisites({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<String> analyzeExamPattern({
    required String courseCode,
    required List<Map<String, dynamic>> resourcesContext,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<String> askGroundedTutor({
    required String courseCode,
    required String documentTitle,
    required String groundedContext,
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<String> askPortalHelpdesk({
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<Map<String, dynamic>> evaluateVivaAnswer({
    required String courseCode,
    required String question,
    required String answer,
    required String sourceContext,
    required bool allowFollowUp,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<List<QuizQuestion>> generatePracticeQuiz({
    required String topicOrTitle,
    required String courseCode,
    required String sourceText,
    required StudyLanguage language,
    String? customLanguage,
    int questionCount = 5,
  });

  Future<QuizGradeResult> gradeQuizAttempt({
    required List<QuizQuestion> questions,
    required Map<String, String> userAnswers,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<GeneratedStudyPlanResult> buildStudyPlan({
    required List<Map<String, dynamic>> exams,
    required List<Map<String, dynamic>> deadlines,
    required List<String> timetable,
    required List<Map<String, dynamic>> catalogNotes,
    required StudyLanguage language,
    String? customLanguage,
  });

  Future<List<AISearchMatch>> semanticSearch({
    required String query,
    required List<Map<String, dynamic>> catalogItems,
  });

  Future<AdminReportTriage> analyzeReportForAdmin({
    required String reason,
    required String reportDetails,
    required String resourceTitle,
    required String courseCode,
    required String textExcerpt,
  });

  Future<AdminMetadataSuggestion> auditResourceMetadataForAdmin({
    required Map<String, dynamic> resourceMeta,
    required String textExcerpt,
  });
}

class FirebaseVaultAIService implements VaultAIService {
  static final RegExp _emailPattern = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');

  List<String> get _candidateModels {
    final configured = dotenv.isInitialized ? dotenv.env['FIREBASE_AI_MODEL']?.trim() : null;
    final list = <String>[
      if (configured != null && configured.isNotEmpty) configured,
      'gemini-3.5-flash-lite',
      'gemini-2.5-flash-lite',
      'gemini-2.0-flash',
      'gemini-2.0-flash-lite',
    ];
    return list.toSet().toList();
  }

  /// Strips accidental emails or PII before sending academic context to Firebase AI.
  String _sanitizeForPrivacy(String input) {
    return input.replaceAll(_emailPattern, '[redacted-email]');
  }

  String _clip(String text, [int maxChars = 24000]) {
    final clean = _sanitizeForPrivacy(text.trim());
    if (clean.length <= maxChars) return clean;
    return '${clean.substring(0, maxChars)}\n...[truncated for brevity]';
  }

  Future<String> _generateText({
    required String systemPrompt,
    required List<Content> contents,
    bool expectJson = false,
  }) async {
    if (Firebase.apps.isEmpty) {
      const err = AIServiceException(
        'Firebase is not initialized on this platform. Run on Web (Chrome) or Android to use Firebase AI Logic.',
      );
      AppLogger.error('FirebaseVaultAIService', err.message, error: err);
      throw err;
    }

    final ai = FirebaseAI.googleAI();
    Object? lastError;

    for (final modelName in _candidateModels) {
      try {
        final model = ai.generativeModel(
          model: modelName,
          systemInstruction: Content.system(systemPrompt),
          generationConfig: expectJson
              ? GenerationConfig(responseMimeType: 'application/json')
              : null,
        );
        final response = await model.generateContent(contents);
        final text = response.text?.trim() ?? '';
        if (text.isNotEmpty) return text;
      } on FirebaseAIException catch (e, st) {
        lastError = e;
        final msg = e.message.toLowerCase();
        AppLogger.error(
          'FirebaseVaultAIService',
          'Model "$modelName" threw FirebaseAIException: ${e.message}',
          error: e,
          stackTrace: st,
        );
        if (msg.contains('429') || msg.contains('quota') || msg.contains('resource exhausted')) {
          throw const AIServiceException('AI limit reached for today. Try again after 1:00 PM.');
        }
        // Retry with fallback model if model name is not enabled/found
        if (msg.contains('not found') || msg.contains('unsupported') || msg.contains('model')) {
          continue;
        }
        if (msg.contains('app check') || msg.contains('appcheck')) {
          throw AIServiceException(
            'Firebase AI request failed: ${e.message} Register the App Check debug token from Chrome DevTools / Android logcat in Firebase Console > App Check > Apps > Manage debug tokens (or configure reCAPTCHA / Play Integrity, or check App Check enforcement for Firebase AI Logic).',
          );
        }
        throw AIServiceException(
          'Firebase AI request failed: ${e.message}. Ensure Firebase AI Logic (Gemini Developer API) is enabled in Firebase Console.',
        );
      } catch (e, st) {
        lastError = e;
        AppLogger.error(
          'FirebaseVaultAIService',
          'Model "$modelName" failed unexpectedly: $e',
          error: e,
          stackTrace: st,
        );
      }
    }

    throw AIServiceException(
      'Unable to reach Firebase AI (${lastError ?? 'no response'}). Verify Firebase AI Logic is enabled in Firebase Console.',
    );
  }

  dynamic _extractJson(String raw) {
    var text = raw.trim();
    if (text.startsWith('```')) {
      text = text.replaceFirst(RegExp(r'^```(?:json)?\s*'), '');
      text = text.replaceFirst(RegExp(r'\s*```$'), '');
    }
    try {
      return jsonDecode(text);
    } catch (_) {
      final objStart = text.indexOf('{');
      final objEnd = text.lastIndexOf('}');
      if (objStart != -1 && objEnd > objStart) {
        try {
          return jsonDecode(text.substring(objStart, objEnd + 1));
        } catch (_) {}
      }
      final arrStart = text.indexOf('[');
      final arrEnd = text.lastIndexOf(']');
      if (arrStart != -1 && arrEnd > arrStart) {
        try {
          return jsonDecode(text.substring(arrStart, arrEnd + 1));
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Future<SummaryResult> summarizePage({
    required String documentTitle,
    required String courseCode,
    required int pageNumber,
    required String pageText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final prompt = '''
Summarize Page $pageNumber of "$documentTitle" ($courseCode).
${language.promptDirective(customLanguage)}
Return valid JSON with keys:
- "summary": concise 1-2 paragraph explanation of this page
- "takeaways": array of 3-5 concise bullet strings
- "self_check_question": 1 short active-recall question based on this page

Page $pageNumber Content:
${_clip(pageText, 12000)}
''';

    final raw = await _generateText(
      systemPrompt: 'You are an academic study assistant. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map<String, dynamic>) {
      return SummaryResult.fromJson(decoded);
    }
    return SummaryResult(summary: raw, takeaways: const []);
  }

  @override
  Future<SummaryResult> summarizeDocument({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final prompt = '''
Create smart study notes for "$documentTitle" ($courseCode).
${language.promptDirective(customLanguage)}
Return valid JSON with keys:
- "summary": clear executive summary covering the core concepts
- "takeaways": array of 5-7 key takeaways/formulas/definitions
- "self_check_question": 1 synthesis question to check comprehension

Document Content:
${_clip(documentText)}
''';

    final raw = await _generateText(
      systemPrompt: 'You are an academic study note-taking assistant. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map<String, dynamic>) {
      return SummaryResult.fromJson(decoded);
    }
    return SummaryResult(summary: raw, takeaways: const []);
  }

  @override
  Future<List<FlashcardItem>> generateFlashcards({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
    int count = 8,
  }) async {
    final prompt = '''
Generate $count concise study flashcards for "$documentTitle" ($courseCode).
${language.promptDirective(customLanguage)}
Return a JSON object: {"flashcards": [{"front": "Question or term", "back": "Clear concise answer", "source_resource_id": 123, "source_resource_title": "Document Title", "source_page": 1}]}.
Use the [Resource ID: ..., Title: ..., Page N] labels in the content to set source_resource_id, source_resource_title, and source_page for every flashcard.

Content:
${_clip(documentText)}
''';

    final raw = await _generateText(
      systemPrompt: 'You create university-level flashcards. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    final list = decoded is Map ? (decoded['flashcards'] as List? ?? const <dynamic>[]) : (decoded is List ? decoded : const <dynamic>[]);
    return list.whereType<Map<String, dynamic>>().map(FlashcardItem.fromJson).where((f) => f.front.isNotEmpty).toList();
  }

  @override
  Future<MindMapNode> generateMindMap({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final prompt = '''
Build a hierarchical study mind map for "$documentTitle" ($courseCode).
${language.promptDirective(customLanguage)}
Return valid JSON with a root node object:
{"label": "Main Topic", "children": [{"label": "Branch 1", "children": [{"label": "Subtopic", "children": []}]}]}
Include 3-5 top-level branches and 2-4 subtopics each.

Content:
${_clip(documentText)}
''';

    final raw = await _generateText(
      systemPrompt: 'You organize course material into clean mind map trees. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map<String, dynamic>) {
      return MindMapNode.fromJson(decoded);
    }
    return MindMapNode(label: documentTitle);
  }

  @override
  Future<String> translateOrExplain({
    required String title,
    required String content,
    required StudyLanguage targetLanguage,
    String? customLanguage,
  }) async {
    final prompt = '''
Translate and clearly explain the following academic material ("$title") for a university student.
${targetLanguage.promptDirective(customLanguage)}
Keep technical formulas, code symbols, and domain terms accurate while making complex concepts intuitive.

Material:
${_clip(content, 16000)}
''';

    return _generateText(
      systemPrompt: 'You are a multilingual university academic translator and explainer.',
      contents: [Content.text(prompt)],
    );
  }

  @override
  Future<String> checkPrerequisites({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final prompt = '''
Identify the foundational prerequisite concepts a student should review BEFORE studying "$documentTitle" ($courseCode), and give a quick 2-line refresher for each prerequisite.
${language.promptDirective(customLanguage)}

Document Excerpt:
${_clip(documentText, 12000)}
''';

    return _generateText(
      systemPrompt: 'You help university students bridge prerequisite knowledge gaps concisely.',
      contents: [Content.text(prompt)],
    );
  }

  @override
  Future<String> analyzeExamPattern({
    required String courseCode,
    required List<Map<String, dynamic>> resourcesContext,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final contextJson = jsonEncode(resourcesContext);
    final prompt = '''
Analyze these past papers and lecture notes for course $courseCode.
Identify:
1. High-yield recurring exam topics & question styles
2. Likely exam focus areas
3. Quick prioritization tips for students
${language.promptDirective(customLanguage)}

Course Resources Context:
${_clip(contextJson, 22000)}
''';

    return _generateText(
      systemPrompt: 'You are an academic exam-pattern analyst.',
      contents: [Content.text(prompt)],
    );
  }

  @override
  Future<String> askGroundedTutor({
    required String courseCode,
    required String documentTitle,
    required String groundedContext,
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final hasContext = groundedContext.trim().isNotEmpty;
    final systemPrompt = hasContext
        ? '''
You are a smart, helpful 24/7 Course & Concept Tutor ($courseCode - $documentTitle).
Rules:
1. Ground your explanations in the provided study material/document context. If something is not covered in the material, clearly say so and offer general academic guidance.
2. Guide students clearly and step-by-step when appropriate, or directly answer their request about the uploaded/selected document (e.g., summarize, explain, solve, extract key points).
3. ${language.promptDirective(customLanguage)}
4. Never mention internal project documentation or system architecture unless the user explicitly uploaded a document about it. Never ask for or repeat personal data.

Study Material Context:
${_clip(groundedContext, 18000)}
'''
        : '''
You are a smart, helpful 24/7 AI Study Tutor.
Rules:
1. Help the student with their academic questions, concepts, problem-solving, and study tasks clearly and concisely.
2. Guide students step-by-step when they are learning a concept, or answer directly when they ask a straightforward question.
3. ${language.promptDirective(customLanguage)}
4. Do NOT mention "Student Content Hub", "QuizNotes", or any internal project documentation. Just be a helpful, friendly AI study tutor.
5. Never ask for or repeat personal data.
''';

    final contents = <Content>[
      for (final turn in history.take(16))
        turn.role == 'assistant' ? Content.model([TextPart(turn.content)]) : Content.text(_sanitizeForPrivacy(turn.content)),
      Content.text(_sanitizeForPrivacy(question)),
    ];

    return _generateText(systemPrompt: systemPrompt, contents: contents);
  }

  @override
  Future<String> askCourseQA({
    required String courseCode,
    required List<Map<String, dynamic>> chunks,
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final contextText = chunks
        .map((c) => '[${c['resource_title']} – page ${c['page']}]\n${c['text']}')
        .join('\n\n');
    final systemPrompt = '''
You are a Course Q&A Assistant for $courseCode.
Rules:
1. Answer ONLY using the provided course chunks below.
2. Cite sources inline like [Resource Title – page N].
3. If the chunks do not contain the answer, clearly say "I could not find the answer in the available course materials." Do NOT guess.
4. ${language.promptDirective(customLanguage)}

Course Chunks:
${_clip(contextText, 12000)}
''';
    final contents = <Content>[
      for (final turn in history.take(12))
        turn.role == 'assistant' ? Content.model([TextPart(turn.content)]) : Content.text(_sanitizeForPrivacy(turn.content)),
      Content.text(_sanitizeForPrivacy(question)),
    ];
    return _generateText(systemPrompt: systemPrompt, contents: contents);
  }

  @override
  Future<String> explainSnippet({
    required String snippet,
    required StudyLanguage language,
    String? customLanguage,
    String level = 'Normal',
  }) async {
    final levelGuide = switch (level) {
      'Beginner' => 'Use very simple everyday words and an everyday example for a beginner.',
      'Exam-ready' => 'Use precise academic terminology and explain how this concept is asked in exams.',
      _ => 'Use standard, clear university-level explanations.',
    };
    final systemPrompt = '''
Explain the following study excerpt clearly, with exactly ONE concrete example.
Level: $level ($levelGuide)
${language.promptDirective(customLanguage)}
''';
    return _generateText(systemPrompt: systemPrompt, contents: [Content.text(_clip(snippet, 6000))]);
  }

  @override
  Future<String> transcribeImage({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    return _generateText(
      systemPrompt: 'Transcribe all handwritten or printed text from this study note image accurately. Return only the transcribed text.',
      contents: [
        Content.multi([
          InlineDataPart(mimeType, bytes),
          const TextPart('Transcribe the text in this image.'),
        ]),
      ],
    );
  }

  @override
  Future<Map<String, dynamic>> suggestUploadMetadata({
    required String filename,
    required String extractedText,
    required List<String> existingCourses,
  }) async {
    final coursesList = existingCourses.take(40).join(', ');
    final systemPrompt = '''
You are an AI Upload Assistant for a university study vault.
Given the filename and extracted text of a document, return ONLY a valid JSON object with:
- "title": concise academic title (string)
- "course_name": best matching course from [$coursesList] if any, otherwise a clean course name (string)
- "department": one of ["Computer Science", "Artificial Intelligence", "Information Technology", "Software Engineering", "Data Science", "Cyber Security", "Mathematics", "Electrical Engineering", "General"]
- "semester": one of ["Semester 1", "Semester 2", "Semester 3", "Semester 4", "Semester 5", "Semester 6", "Semester 7", "Semester 8"]
- "resource_type": one of ["lecture_note", "past_paper", "assignment", "syllabus"]
- "pii_warnings": list of strings describing any personal information found (e.g., phone numbers, emails, CNIC/SSN, student IDs, home addresses), or [] if none.
''';
    final raw = await _generateText(
      systemPrompt: systemPrompt,
      contents: [Content.text('Filename: $filename\n\nContent:\n${_clip(extractedText, 8000)}')],
    );
    try {
      final start = raw.indexOf('{');
      final end = raw.lastIndexOf('}');
      if (start != -1 && end > start) {
        final decoded = jsonDecode(raw.substring(start, end + 1));
        if (decoded is Map<String, dynamic>) return decoded;
      }
    } catch (_) {}
    return <String, dynamic>{};
  }

  @override
  Future<String> analyzeUploadedDocument({
    required String filename,
    required String extractedText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final systemPrompt = '''
You are a smart AI Study Assistant. The student just uploaded a file named "$filename" without typing any prompt.
Your job:
1. Check if the extracted content is relevant to academic study, coursework, lectures, assignments, exams, or student learning.
2. If it is NOT relevant to their studies (e.g., personal receipt, unrelated invoice, random non-academic file), politely tell them: "This file does not appear to be relevant to your studies. Please upload study-related material (lecture notes, slides, assignments, or spreadsheets), or let me know if you still need help with something specific."
3. If it IS relevant to their studies, provide a concise ONE-LINE summary of the file's content, and then ask: "What would you like me to do with this file?"
4. ${language.promptDirective(customLanguage)}
''';
    return _generateText(
      systemPrompt: systemPrompt,
      contents: [Content.text('Uploaded file "$filename" content:\n${_clip(extractedText, 12000)}')],
    );
  }

  @override
  Future<String> askPortalHelpdesk({
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    const portalKnowledge = '''
Student Content Hub (Student Vault) Portal Guide:
- Navigation Tabs:
  1. Vault (Home): Search bar, My Downloads & Global Vault metrics, Upload Note button, Academic Department cards (Computer Science, Artificial Intelligence, IT), Recent Notes & Papers.
  2. Feed: Keyword search & AI Smart Search toggle, filter chips (All, Notes, Papers, Quizzes, Syllabus).
  3. AI Hub: 24/7 Course Tutor, Practice Quizzes & Opt-in Weak Topics, AI Study Planner, and Portal Helpdesk.
  4. Workspace: Personal Study Stats, My Downloaded Notes, Course Study Tasks, and (for approved Admins only) Admin Hub + AI Moderation & Catalog Audit.
  5. Settings: Dark/Light Mode, Notifications, Academic Affiliation, Profile details (First/Last Name, Department, Semester, Student ID), Sign Out.
- Registration & Roles:
  - Students register via 6-digit email OTP (valid 60s in UI / 120s server grace, max 5 attempts) with Department (Computer Science, Artificial Intelligence, IT) and Semester (1-8).
  - Admins request registration and remain pending until an existing approved Admin approves them in Admin Hub.
- Uploading Notes:
  - Supported formats: PDF, DOC, DOCX, PPT, PPTX, XLS, XLSX, TXT, RTF, ODT, CSV, and images (JPG, PNG, WEBP, GIF, BMP, SVG) up to 20 MB.
  - SHA-256 deduplication automatically detects duplicate files (409 Conflict) and supports version history.
- Viewing, Rating, Downloading & Reporting:
  - Tap any note to open Detail View: View File (inline PDF/image/text viewer + AI Page Summary), Open AI Study Studio, Download, Bookmark, 1-5 Star Rating, or Flag/Report (Inaccurate, Inappropriate, Copyright, Corrupt/Unreadable File, Other).
  - Owners & approved Admins can edit title/course code/description or delete resources.
''';

    final systemPrompt = '''
You are the friendly Portal Helpdesk Chatbot for Student Content Hub.
Answer routine questions strictly using the Portal Guide below. Be concise, practical, and tell users exact button/tab names.
${language.promptDirective(customLanguage)}

$portalKnowledge
''';

    final contents = <Content>[
      for (final turn in history.take(14))
        turn.role == 'assistant' ? Content.model([TextPart(turn.content)]) : Content.text(_sanitizeForPrivacy(turn.content)),
      Content.text(_sanitizeForPrivacy(question)),
    ];

    return _generateText(systemPrompt: systemPrompt, contents: contents);
  }

  @override
  Future<List<QuizQuestion>> generatePracticeQuiz({
    required String topicOrTitle,
    required String courseCode,
    required String sourceText,
    required StudyLanguage language,
    String? customLanguage,
    int questionCount = 5,
  }) async {
    final prompt = '''
Generate a $questionCount-question practice test for "$topicOrTitle" ($courseCode).
Include a mix of "mcq" (4 options) and "short" (open-ended conceptual) questions.
${language.promptDirective(customLanguage)}
Return strict JSON object:
{
  "questions": [
    {
      "id": "1",
      "type": "mcq",
      "question": "...",
      "options": ["A", "B", "C", "D"],
      "correct_answer": "exact matching option text or concise expected solution",
      "explanation": "why this is correct",
      "topic": "short topic tag",
      "source_resource_id": 123,
      "source_resource_title": "Document Title",
      "source_page": 1
    }
  ]
}
Use the [Resource ID: ..., Title: ..., Page N] labels in the source material to set source_resource_id, source_resource_title, and source_page for every question.

Source Material:
${_clip(sourceText, 18000)}
''';

    final raw = await _generateText(
      systemPrompt: 'You design university practice exams with clear grading rubrics. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    final list = decoded is Map ? (decoded['questions'] as List? ?? const <dynamic>[]) : (decoded is List ? decoded : const <dynamic>[]);
    var idx = 1;
    return list.whereType<Map<String, dynamic>>().map((q) => QuizQuestion.fromJson(q, idx++)).where((q) => q.question.isNotEmpty).toList();
  }

  @override
  Future<QuizGradeResult> gradeQuizAttempt({
    required List<QuizQuestion> questions,
    required Map<String, String> userAnswers,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final payload = questions
        .map((q) => {
              'id': q.id,
              'type': q.type,
              'question': q.question,
              'correct_answer': q.correctAnswer,
              'topic': q.topic,
              'student_solution': _sanitizeForPrivacy(userAnswers[q.id] ?? ''),
            })
        .toList();

    final prompt = '''
Evaluate the student's submitted solutions and provide encouraging, constructive instant feedback.
${language.promptDirective(customLanguage)}
Return strict JSON:
{
  "score": <number of correct or mostly-correct answers>,
  "total_questions": ${questions.length},
  "overall_feedback": "concise encouraging summary",
  "per_question": [
    {"question_id": "1", "is_correct": true, "feedback": "specific feedback on student's answer", "topic": "topic"}
  ],
  "weak_topics": [
    {"topic": "topic name from missed questions only", "feedback": "what to revise next"}
  ]
}

Questions & Student Responses:
${jsonEncode(payload)}
''';

    final raw = await _generateText(
      systemPrompt: 'You are an encouraging university exam grader. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map<String, dynamic>) {
      return QuizGradeResult.fromJson(decoded);
    }
    throw const AIServiceException('Unexpected quiz grading format.');
  }

  @override
  Future<GeneratedStudyPlanResult> buildStudyPlan({
    required List<Map<String, dynamic>> exams,
    required List<Map<String, dynamic>> deadlines,
    required List<String> timetable,
    required List<Map<String, dynamic>> catalogNotes,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final sanitizedNotes = catalogNotes
        .take(25)
        .map((n) => {
              'id': n['id'],
              'title': n['title'],
              'course_code': n['course_code'],
            })
        .toList();

    final prompt = '''
Build a practical revision study schedule around the student's exam dates, assignment deadlines, and class timetable.
${language.promptDirective(customLanguage)}
Return strict JSON:
{
  "title": "Short Plan Title",
  "ai_advice": "2-3 sentence strategic prioritization overview",
  "items": [
    {
      "scheduled_date": "YYYY-MM-DD or Day label",
      "time_slot": "e.g. 18:00 - 19:30",
      "course_code": "CS101",
      "topic": "Specific revision or assignment step",
      "task_type": "revision",
      "notes": "Quick tip",
      "resource": <optional matching resource id or null>
    }
  ]
}

Exams: ${jsonEncode(exams)}
Deadlines: ${jsonEncode(deadlines)}
Class Timetable: ${jsonEncode(timetable)}
Available Vault Resources: ${jsonEncode(sanitizedNotes)}
''';

    final raw = await _generateText(
      systemPrompt: 'You are an expert academic study planner. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map<String, dynamic>) {
      return GeneratedStudyPlanResult.fromJson(decoded);
    }
    throw const AIServiceException('Could not parse study schedule.');
  }

  @override
  Future<List<AISearchMatch>> semanticSearch({
    required String query,
    required List<Map<String, dynamic>> catalogItems,
  }) async {
    final compactCatalog = catalogItems
        .take(35)
        .map((item) => {
              'id': item['id'],
              'title': item['title'],
              'course_code': item['course_code'],
              'department': item['department'],
              'semester': item['semester'],
              'resource_type': item['resource_type'],
              'description': item['description'],
              'snippet': (item['snippet']?.toString() ?? '').substring(
                0,
                (item['snippet']?.toString() ?? '').length.clamp(0, 220),
              ),
            })
        .toList();

    final prompt = '''
Match and rank the best academic resources for the student's search query: "${_sanitizeForPrivacy(query)}".
Consider conceptual synonyms (e.g., "neural nets" matches "Deep Learning", "arrays/trees" matches "Data Structures").
Return strict JSON:
{"matches": [{"id": 1, "score": 0.95, "reason": "short 6-10 word explanation"}]}
Include only genuinely relevant resources (up to 10), sorted by descending relevance score.

Catalog:
${jsonEncode(compactCatalog)}
''';

    final raw = await _generateText(
      systemPrompt: 'You are a semantic academic search ranker. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    final list = decoded is Map ? (decoded['matches'] as List? ?? const <dynamic>[]) : const <dynamic>[];
    return list.whereType<Map<String, dynamic>>().map(AISearchMatch.fromJson).where((m) => m.resourceId > 0).toList();
  }

  @override
  Future<AdminReportTriage> analyzeReportForAdmin({
    required String reason,
    required String reportDetails,
    required String resourceTitle,
    required String courseCode,
    required String textExcerpt,
  }) async {
    final prompt = '''
Assist a platform administrator in triaging a community report on an uploaded academic resource.
Report Reason: $reason
Report Details: ${_sanitizeForPrivacy(reportDetails)}
Resource: $resourceTitle ($courseCode)
Extracted Document Excerpt:
${_clip(textExcerpt, 5000)}

Return strict JSON:
{
  "severity": "low | medium | high",
  "recommended_action": "resolve_keep | request_edit | remove_resource",
  "summary": "2-sentence objective triage assessment",
  "draft_admin_note": "professional moderation note for admin log"
}
''';

    final raw = await _generateText(
      systemPrompt: 'You assist academic platform moderators with objective content triage. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map<String, dynamic>) {
      return AdminReportTriage.fromJson(decoded);
    }
    return AdminReportTriage(severity: 'medium', recommendedAction: 'review', summary: raw, draftAdminNote: '');
  }

  @override
  Future<AdminMetadataSuggestion> auditResourceMetadataForAdmin({
    required Map<String, dynamic> resourceMeta,
    required String textExcerpt,
  }) async {
    final prompt = '''
Audit this uploaded academic resource's metadata for accuracy.
Allowed departments ONLY: ${jsonEncode(kAvailableDepartments)}
Allowed semesters ONLY: ${jsonEncode(kAvailableSemesters)}

Current Metadata: ${jsonEncode(resourceMeta)}
Document Text Excerpt:
${_clip(textExcerpt, 4000)}

Return strict JSON:
{
  "suggested_department": "one of the allowed departments above",
  "suggested_semester": "one of the allowed semesters above",
  "suggested_course_code": "uppercase course code e.g. AI301",
  "suggested_description": "concise 1-sentence catalog description if current is empty or vague",
  "suggested_tags": ["tag1", "tag2", "tag3"],
  "summary": "short note explaining any mismatch detected or confirming metadata looks good"
}
''';

    final raw = await _generateText(
      systemPrompt: 'You audit academic library catalog metadata. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map<String, dynamic>) {
      return AdminMetadataSuggestion.fromJson(decoded);
    }
    throw const AIServiceException('Could not parse metadata audit response.');
  }

  @override
  Future<Map<String, dynamic>> evaluateVivaAnswer({
    required String courseCode,
    required String question,
    required String answer,
    required String sourceContext,
    required bool allowFollowUp,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    final prompt = '''
You are conducting an oral viva exam for $courseCode.
${language.promptDirective(customLanguage)}
Question asked: $question
Student answer: $answer
Reference course material:
${_clip(sourceContext, 4000)}

Rate the answer as "strong", "partial", or "weak".
${allowFollowUp ? 'If rating is "partial" or "weak", provide ONE short follow-up question on the same point in "follow_up". Otherwise set "follow_up" to "".' : 'Set "follow_up" to "".'}
Return strict JSON:
{
  "rating": "strong" | "partial" | "weak",
  "what_was_good": "...",
  "what_was_missing": "...",
  "correct_idea": "...",
  "follow_up": ""
}
''';
    final raw = await _generateText(
      systemPrompt: 'You are a fair university viva examiner. Return strict JSON only.',
      contents: [Content.text(prompt)],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    return {
      'rating': 'partial',
      'what_was_good': 'Attempted the question.',
      'what_was_missing': 'Could not parse detailed evaluation.',
      'correct_idea': raw,
      'follow_up': '',
    };
  }

  @override
  Future<Map<String, String>> transcribeAndStructureLectureAudio({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    const prompt = '''
Transcribe this university lecture audio and generate structured study notes with headings, key points, and a short summary.
Return strict JSON:
{
  "transcript": "...",
  "notes": "# Heading\\n- Key point...\\n\\n## Summary\\n..."
}
''';
    final raw = await _generateText(
      systemPrompt: 'You transcribe academic lectures and produce structured study notes. Return strict JSON only.',
      contents: [
        Content.multi([
          InlineDataPart(mimeType, bytes),
          const TextPart(prompt),
        ]),
      ],
      expectJson: true,
    );
    final decoded = _extractJson(raw);
    if (decoded is Map) {
      return {
        'transcript': decoded['transcript']?.toString() ?? '',
        'notes': decoded['notes']?.toString() ?? '',
      };
    }
    return {'transcript': raw, 'notes': raw};
  }

  @override
  Future<String> transcribeLectureAudio({
    required Uint8List audioBytes,
    required String mimeType,
    String style = 'roman_urdu',
  }) async {
    final styleInstruction = switch (style) {
      'urdu_script' => 'Write Urdu speech in Urdu script (اردو) exactly as spoken; keep English technical terms in English.',
      'english' => 'Translate everything into clear English.',
      _ => 'Write Urdu speech in Roman Urdu; keep English technical terms in English as spoken.',
    };
    final prompt = '''
Transcribe this lecture audio into plain text ONLY. Do NOT include any summary, notes, headings, or commentary.
Include an approximate timestamp like [02:00] roughly every 2 minutes (silences were removed, so timestamps are approximate).
$styleInstruction
If a part is inaudible write [inaudible]. Do not invent content.
''';
    return _generateText(
      systemPrompt: 'You are an accurate lecture transcriber. Output plain text transcript only.',
      contents: [
        Content.multi([
          InlineDataPart(mimeType, audioBytes),
          TextPart(prompt),
        ]),
      ],
    );
  }
}

