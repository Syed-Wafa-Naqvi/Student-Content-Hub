"""Module ai_assistant/models.py: backend logic for Student Content Hub."""
from django.conf import settings
from django.db import models


# @model ResourceTextCache: database model
class ResourceTextCache(models.Model):
    """
    Caches anonymized extracted page-by-page text for uploaded resources
    so page summarization, grounded tutoring, and search do not re-parse files.
    """
    resource = models.OneToOneField(
        'resources.Resource',
        on_delete=models.CASCADE,
        related_name='text_cache',
    )
    file_hash = models.CharField(max_length=64, blank=True, default='', db_index=True)
    file_type = models.CharField(max_length=30, blank=True, default='')
    total_pages = models.PositiveIntegerField(default=0)
    pages_json = models.JSONField(default=list, blank=True)
    full_text = models.TextField(blank=True, default='')
    extraction_status = models.CharField(max_length=30, default='ok')
    extraction_method = models.CharField(max_length=32, default='native')
    extracted_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"TextCache({self.resource_id}, pages={self.total_pages})"


# @model AIStudyArtifact: database model
class AIStudyArtifact(models.Model):
    """
    Persists AI-generated summaries, page summaries, flashcards, mind maps,
    translations (English / Roman Urdu / Nastaliq Urdu), prerequisites, and exam patterns.
    """
    class ArtifactType(models.TextChoices):
        SUMMARY = 'summary', 'Full Document Summary'
        PAGE_SUMMARY = 'page_summary', 'Page Summary'
        FLASHCARDS = 'flashcards', 'Flashcards'
        MIND_MAP = 'mind_map', 'Mind Map'
        TRANSLATION = 'translation', 'Translation / Multilingual Explanation'
        PREREQUISITES = 'prerequisites', 'Prerequisite Gap Check'
        EXAM_PATTERN = 'exam_pattern', 'Exam Pattern Radar'

    resource = models.ForeignKey(
        'resources.Resource',
        on_delete=models.CASCADE,
        related_name='ai_artifacts',
        null=True,
        blank=True,
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='ai_artifacts',
    )
    course_code = models.CharField(max_length=50, blank=True, default='')
    artifact_type = models.CharField(max_length=30, choices=ArtifactType.choices)
    language = models.CharField(max_length=30, default='en')
    page_number = models.PositiveIntegerField(null=True, blank=True)
    title = models.CharField(max_length=255, blank=True, default='')
    content_text = models.TextField(blank=True, default='')
    content_json = models.JSONField(default=dict, blank=True)
    is_shared = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-updated_at']
        indexes = [
            models.Index(fields=['user', 'resource', 'artifact_type']),
            models.Index(fields=['course_code', 'artifact_type']),
        ]

    def __str__(self):
        return f"{self.artifact_type} ({self.language}) for user={self.user_id}"


# @model TutorSession: database model
class TutorSession(models.Model):
    """
    Private chat session for either the 24/7 Course Tutor or the Portal Helpdesk Chatbot.
    """
    class Mode(models.TextChoices):
        TUTOR = 'tutor', 'Course & Concept Tutor'
        HELPDESK = 'helpdesk', 'Portal Helpdesk'

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='tutor_sessions',
    )
    resource = models.ForeignKey(
        'resources.Resource',
        on_delete=models.SET_NULL,
        related_name='tutor_sessions',
        null=True,
        blank=True,
    )
    course_code = models.CharField(max_length=50, blank=True, default='')
    mode = models.CharField(max_length=20, choices=Mode.choices, default=Mode.TUTOR)
    title = models.CharField(max_length=255, default='Study Session')
    language = models.CharField(max_length=30, default='en')
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-updated_at']

    def __str__(self):
        return f"{self.mode} session #{self.id} (user={self.user_id})"


# @model TutorMessage: database model
class TutorMessage(models.Model):
    """
    Individual message in a private TutorSession.
    """
    class SenderRole(models.TextChoices):
        USER = 'user', 'User'
        ASSISTANT = 'assistant', 'Assistant'

    session = models.ForeignKey(
        TutorSession,
        on_delete=models.CASCADE,
        related_name='messages',
    )
    role = models.CharField(max_length=20, choices=SenderRole.choices)
    content = models.TextField()
    page_ref = models.PositiveIntegerField(null=True, blank=True)
    sources_json = models.JSONField(default=list, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['created_at', 'id']

    def __str__(self):
        return f"Msg({self.role}) in session #{self.session_id}"


# @model PracticeQuiz: database model
class PracticeQuiz(models.Model):
    """
    Custom AI-generated practice test stored privately per user.
    Weak topic tracking occurs only when track_weak_topics is explicitly True.
    """
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='practice_quizzes',
    )
    resource = models.ForeignKey(
        'resources.Resource',
        on_delete=models.SET_NULL,
        related_name='practice_quizzes',
        null=True,
        blank=True,
    )
    course_code = models.CharField(max_length=50, blank=True, default='')
    title = models.CharField(max_length=255)
    language = models.CharField(max_length=30, default='en')
    track_weak_topics = models.BooleanField(default=False)
    questions_json = models.JSONField(default=list)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"Quiz #{self.id}: {self.title}"


# @model QuizAttempt: database model
class QuizAttempt(models.Model):
    """
    Stores a student's answers, score, and instant AI feedback for a PracticeQuiz.
    """
    quiz = models.ForeignKey(
        PracticeQuiz,
        on_delete=models.CASCADE,
        related_name='attempts',
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='quiz_attempts',
    )
    answers_json = models.JSONField(default=dict)
    score = models.FloatField(default=0.0)
    total_questions = models.PositiveIntegerField(default=0)
    feedback_json = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']


# @model WeakTopic: database model
class WeakTopic(models.Model):
    """
    Opt-in weak topic tracker per student (only created when student asks to track weak topics).
    """
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='weak_topics',
    )
    course_code = models.CharField(max_length=50, blank=True, default='')
    topic = models.CharField(max_length=200)
    miss_count = models.PositiveIntegerField(default=1)
    last_feedback = models.TextField(blank=True, default='')
    is_resolved = models.BooleanField(default=False)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['is_resolved', '-miss_count', '-updated_at']
        unique_together = ('user', 'course_code', 'topic')

    def __str__(self):
        return f"{self.topic} ({self.course_code}) x{self.miss_count}"


# @model StudyPlan: database model
class StudyPlan(models.Model):
    """
    AI-generated personalized revision plan built around exams, deadlines, and timetable.
    """
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='study_plans',
    )
    title = models.CharField(max_length=255)
    exam_dates_json = models.JSONField(default=list, blank=True)
    deadlines_json = models.JSONField(default=list, blank=True)
    timetable_json = models.JSONField(default=list, blank=True)
    language = models.CharField(max_length=30, default='en')
    ai_advice = models.TextField(blank=True, default='')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']


# @model StudyPlanItem: database model
class StudyPlanItem(models.Model):
    """
    Individual revision block inside a StudyPlan.
    """
    plan = models.ForeignKey(
        StudyPlan,
        on_delete=models.CASCADE,
        related_name='items',
    )
    scheduled_date = models.CharField(max_length=50, blank=True, default='')
    time_slot = models.CharField(max_length=80, blank=True, default='')
    course_code = models.CharField(max_length=50, blank=True, default='')
    topic = models.CharField(max_length=255)
    task_type = models.CharField(max_length=30, default='revision')
    notes = models.TextField(blank=True, default='')
    resource = models.ForeignKey(
        'resources.Resource',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
    )
    is_completed = models.BooleanField(default=False)

    class Meta:
        ordering = ['id']


# @model AdminAIInsight: database model
class AdminAIInsight(models.Model):
    """
    Admin-only AI insights for report triage and catalog metadata audits.
    """
    class InsightKind(models.TextChoices):
        REPORT_TRIAGE = 'report_triage', 'Report Triage'
        CATALOG_AUDIT = 'catalog_audit', 'Catalog Metadata Audit'

    kind = models.CharField(max_length=30, choices=InsightKind.choices)
    report = models.OneToOneField(
        'reports.Report',
        on_delete=models.CASCADE,
        related_name='ai_insight',
        null=True,
        blank=True,
    )
    resource = models.OneToOneField(
        'resources.Resource',
        on_delete=models.CASCADE,
        related_name='admin_ai_insight',
        null=True,
        blank=True,
    )
    severity = models.CharField(max_length=20, blank=True, default='medium')
    recommended_action = models.CharField(max_length=50, blank=True, default='')
    summary = models.TextField(blank=True, default='')
    draft_admin_note = models.TextField(blank=True, default='')
    suggested_department = models.CharField(max_length=100, blank=True, default='')
    suggested_semester = models.CharField(max_length=50, blank=True, default='')
    suggested_course_code = models.CharField(max_length=50, blank=True, default='')
    suggested_description = models.TextField(blank=True, default='')
    suggested_tags_json = models.JSONField(default=list, blank=True)
    applied = models.BooleanField(default=False)
    analyzed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
    )
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-updated_at']


# @model AIErrorLog: database model
class AIErrorLog(models.Model):
    """
    Stores sanitized client/server AI error diagnostics so admins can inspect failures
    while keeping student-facing UI messages generic and safe.
    """
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='ai_error_logs',
    )
    context_tag = models.CharField(max_length=100, default='VaultAI')
    platform = models.CharField(max_length=40, blank=True, default='')
    error_message = models.TextField()
    stack_trace = models.TextField(blank=True, default='')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"[{self.context_tag}] ({self.platform or 'unknown'}) {self.error_message[:60]}"


# @model VivaSession: database model
class VivaSession(models.Model):
    """Private viva simulator session per user."""
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='viva_sessions',
    )
    course_code = models.CharField(max_length=32)
    num_questions = models.PositiveIntegerField(default=5)
    score_out_of_10 = models.FloatField(default=0.0)
    questions_json = models.JSONField(default=list, blank=True)
    turns_json = models.JSONField(default=list, blank=True)
    summary_json = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-updated_at']

    def __str__(self):
        return f"Viva {self.course_code} ({self.user_id}) - {self.score_out_of_10}/10"


# @model VideoTranscript: database model
class VideoTranscript(models.Model):
    """Stores lecture video -> audio -> transcript jobs and quota records."""
    class TranscriptStyle(models.TextChoices):
        URDU_SCRIPT = 'urdu_script', 'Urdu Script'
        ROMAN_URDU = 'roman_urdu', 'Roman Urdu'
        ENGLISH = 'english', 'English'

    class Status(models.TextChoices):
        PENDING = 'pending', 'Pending'
        DONE = 'done', 'Done'
        FAILED = 'failed', 'Failed'

    class Engine(models.TextChoices):
        GEMINI = 'gemini', 'Gemini'
        WHISPER = 'whisper', 'Whisper'

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='video_transcripts',
    )
    file_sha256 = models.CharField(max_length=64, db_index=True)
    original_filename = models.CharField(max_length=255)
    duration_seconds = models.FloatField(default=0.0)
    trimmed_duration_seconds = models.FloatField(default=0.0)
    transcript_style = models.CharField(
        max_length=20,
        choices=TranscriptStyle.choices,
        default=TranscriptStyle.ENGLISH,
    )
    transcript_text = models.TextField(blank=True, default='')
    status = models.CharField(
        max_length=16,
        choices=Status.choices,
        default=Status.PENDING,
    )
    engine = models.CharField(
        max_length=16,
        choices=Engine.choices,
        default=Engine.GEMINI,
    )
    created_at = models.DateTimeField(auto_now_add=True)
    completed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"VideoTranscript {self.original_filename} ({self.status})"

