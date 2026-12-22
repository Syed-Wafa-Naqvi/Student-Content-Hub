"""Module ai_assistant/admin.py: backend logic for Student Content Hub."""
from django.contrib import admin
from .models import (
    AIErrorLog,
    AIStudyArtifact,
    AdminAIInsight,
    PracticeQuiz,
    QuizAttempt,
    ResourceTextCache,
    StudyPlan,
    StudyPlanItem,
    TutorMessage,
    TutorSession,
    WeakTopic,
)

admin.site.register(ResourceTextCache)
admin.site.register(AIStudyArtifact)
admin.site.register(TutorSession)
admin.site.register(TutorMessage)
admin.site.register(PracticeQuiz)
admin.site.register(QuizAttempt)
admin.site.register(WeakTopic)
admin.site.register(StudyPlan)
admin.site.register(StudyPlanItem)
admin.site.register(AdminAIInsight)
admin.site.register(AIErrorLog)

