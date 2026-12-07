from django.urls import path
from .views import (
    PracticeQuizDetailView,
    PracticeQuizListCreateView,
    ResourceArtifactListCreateView,
    StudyPlanListCreateView,
    TutorSessionDetailView,
    TutorSessionListCreateView,
    WeakTopicListView,
    admin_apply_catalog_audit_view,
    admin_catalog_audit_context_view,
    admin_error_logs_view,
    admin_moderation_context_view,
    admin_save_catalog_audit_view,
    admin_save_report_insight_view,
    admin_weak_topics_report_view,
    ai_report_error_log_view,
    ai_search_context_view,
    course_past_papers_context_view,
    course_retrieve_view,
    extract_upload_view,
    quiz_submit_attempt_view,
    resource_content_view,
    resource_ocr_text_view,
    save_course_exam_pattern_view,
    study_plan_delete_view,
    study_plan_item_toggle_view,
    tutor_session_add_message_view,
    weak_topic_detail_view,
)

urlpatterns = [
    path('resources/<int:pk>/content/', resource_content_view, name='ai-resource-content'),
    path('resources/<int:pk>/ocr-text/', resource_ocr_text_view, name='ai-resource-ocr-text'),
    path('resources/<int:pk>/artifacts/', ResourceArtifactListCreateView.as_view(), name='ai-resource-artifacts'),
    path('courses/<str:course_code>/past-papers-context/', course_past_papers_context_view, name='ai-course-past-papers'),
    path('courses/<str:course_code>/retrieve/', course_retrieve_view, name='ai-course-retrieve'),
    path('courses/<str:course_code>/exam-pattern/', save_course_exam_pattern_view, name='ai-course-exam-pattern'),
    path('search-context/', ai_search_context_view, name='ai-search-context'),
    path('extract-upload/', extract_upload_view, name='ai-extract-upload'),

    path('tutor/sessions/', TutorSessionListCreateView.as_view(), name='ai-tutor-sessions'),
    path('tutor/sessions/<int:pk>/', TutorSessionDetailView.as_view(), name='ai-tutor-session-detail'),
    path('tutor/sessions/<int:pk>/messages/', tutor_session_add_message_view, name='ai-tutor-session-messages'),

    path('quizzes/', PracticeQuizListCreateView.as_view(), name='ai-quizzes'),
    path('quizzes/<int:pk>/', PracticeQuizDetailView.as_view(), name='ai-quiz-detail'),
    path('quizzes/<int:pk>/submit/', quiz_submit_attempt_view, name='ai-quiz-submit'),

    path('weak-topics/', WeakTopicListView.as_view(), name='ai-weak-topics'),
    path('weak-topics/<int:pk>/', weak_topic_detail_view, name='ai-weak-topic-detail'),

    path('study-plans/', StudyPlanListCreateView.as_view(), name='ai-study-plans'),
    path('study-plans/<int:pk>/', study_plan_delete_view, name='ai-study-plan-delete'),
    path('study-plan-items/<int:pk>/', study_plan_item_toggle_view, name='ai-study-plan-item-toggle'),

    path('admin/moderation-context/', admin_moderation_context_view, name='ai-admin-moderation-context'),
    path('admin/reports/<int:report_id>/insight/', admin_save_report_insight_view, name='ai-admin-report-insight'),
    path('admin/catalog-audit/', admin_catalog_audit_context_view, name='ai-admin-catalog-audit'),
    path('admin/resources/<int:resource_id>/audit/', admin_save_catalog_audit_view, name='ai-admin-resource-audit'),
    path('admin/resources/<int:resource_id>/apply-audit/', admin_apply_catalog_audit_view, name='ai-admin-resource-apply-audit'),

    path('logs/error/', ai_report_error_log_view, name='ai-error-log-report'),
    path('admin/error-logs/', admin_error_logs_view, name='ai-admin-error-logs'),
    path('admin/weak-topics/', admin_weak_topics_report_view, name='ai-admin-weak-topics'),
]

