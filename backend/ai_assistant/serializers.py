"""Module ai_assistant/serializers.py: backend logic for Student Content Hub."""
from rest_framework import serializers
from .models import (
    AIErrorLog,
    AIStudyArtifact,
    AdminAIInsight,
    PracticeQuiz,
    QuizAttempt,
    StudyPlan,
    StudyPlanItem,
    TutorMessage,
    TutorSession,
    WeakTopic,
    VivaSession,
)


class AIStudyArtifactSerializer(serializers.ModelSerializer):
    class Meta:
        model = AIStudyArtifact
        fields = [
            'id',
            'resource',
            'course_code',
            'artifact_type',
            'language',
            'page_number',
            'title',
            'content_text',
            'content_json',
            'is_shared',
            'created_at',
            'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']


class TutorMessageSerializer(serializers.ModelSerializer):
    class Meta:
        model = TutorMessage
        fields = ['id', 'session', 'role', 'content', 'page_ref', 'sources_json', 'created_at']
        read_only_fields = ['id', 'session', 'created_at']


class TutorSessionSerializer(serializers.ModelSerializer):
    messages = TutorMessageSerializer(many=True, read_only=True)
    resource_title = serializers.CharField(source='resource.title', read_only=True, default='')

    class Meta:
        model = TutorSession
        fields = [
            'id',
            'resource',
            'resource_title',
            'course_code',
            'mode',
            'title',
            'language',
            'messages',
            'created_at',
            'updated_at',
        ]
        read_only_fields = ['id', 'messages', 'resource_title', 'created_at', 'updated_at']


class QuizAttemptSerializer(serializers.ModelSerializer):
    class Meta:
        model = QuizAttempt
        fields = ['id', 'quiz', 'answers_json', 'score', 'total_questions', 'feedback_json', 'created_at']
        read_only_fields = ['id', 'quiz', 'created_at']


class PracticeQuizSerializer(serializers.ModelSerializer):
    attempts = QuizAttemptSerializer(many=True, read_only=True)

    class Meta:
        model = PracticeQuiz
        fields = [
            'id',
            'resource',
            'course_code',
            'title',
            'language',
            'track_weak_topics',
            'questions_json',
            'attempts',
            'created_at',
        ]
        read_only_fields = ['id', 'attempts', 'created_at']


class WeakTopicSerializer(serializers.ModelSerializer):
    class Meta:
        model = WeakTopic
        fields = ['id', 'course_code', 'topic', 'miss_count', 'last_feedback', 'is_resolved', 'updated_at']
        read_only_fields = ['id', 'updated_at']


class StudyPlanItemSerializer(serializers.ModelSerializer):
    class Meta:
        model = StudyPlanItem
        fields = [
            'id',
            'plan',
            'scheduled_date',
            'time_slot',
            'course_code',
            'topic',
            'task_type',
            'notes',
            'resource',
            'is_completed',
        ]
        read_only_fields = ['id', 'plan']


class StudyPlanSerializer(serializers.ModelSerializer):
    items = StudyPlanItemSerializer(many=True, read_only=True)

    class Meta:
        model = StudyPlan
        fields = [
            'id',
            'title',
            'exam_dates_json',
            'deadlines_json',
            'timetable_json',
            'language',
            'ai_advice',
            'items',
            'created_at',
        ]
        read_only_fields = ['id', 'items', 'created_at']


class AdminAIInsightSerializer(serializers.ModelSerializer):
    class Meta:
        model = AdminAIInsight
        fields = [
            'id',
            'kind',
            'report',
            'resource',
            'severity',
            'recommended_action',
            'summary',
            'draft_admin_note',
            'suggested_department',
            'suggested_semester',
            'suggested_course_code',
            'suggested_description',
            'suggested_tags_json',
            'applied',
            'updated_at',
        ]
        read_only_fields = ['id', 'updated_at']


class AIErrorLogSerializer(serializers.ModelSerializer):
    user_role = serializers.CharField(source='user.role', read_only=True, default='')

    class Meta:
        model = AIErrorLog
        fields = [
            'id',
            'user_role',
            'context_tag',
            'platform',
            'error_message',
            'stack_trace',
            'created_at',
        ]
        read_only_fields = ['id', 'user_role', 'created_at']


class VivaSessionSerializer(serializers.ModelSerializer):
    class Meta:
        model = VivaSession
        fields = [
            'id',
            'course_code',
            'num_questions',
            'score_out_of_10',
            'questions_json',
            'turns_json',
            'summary_json',
            'created_at',
            'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']

