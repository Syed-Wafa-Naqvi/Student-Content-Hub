"""
Root URL routing for Student Content Hub backend.
Maps /api/auth/, /api/resources/, /api/ratings/, /api/reports/, /api/ai/,
plus /api/notifications/, /api/note-requests/, and /api/points/.
"""
from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView
from resources.views import CourseViewSet
from resources.extra_views import (
    mark_all_notifications_read_view,
    mark_notification_read_view,
    my_notifications_view,
    my_points_view,
    note_request_close_view,
    note_request_reopen_view,
    note_request_vote_view,
    note_requests_list_create_view,
    points_leaderboard_view,
    unread_notifications_count_view,
)
from .views import AdminStatsView, AdminReportsView, AdminReportResolveView

course_list = CourseViewSet.as_view({'get': 'list', 'post': 'create'})
course_detail = CourseViewSet.as_view({
    'get': 'retrieve',
    'put': 'update',
    'patch': 'partial_update',
    'delete': 'destroy'
})

api_patterns = [
    # Core Feature App Endpoints
    path('auth/', include('authentication.urls')),
    path('resources/', include('resources.urls')),
    path('ratings/', include('ratings.urls')),
    path('reports/', include('reports.urls')),
    path('ai/', include('ai_assistant.urls')),
    path('courses/', course_list, name='course-list'),
    path('courses/<int:pk>/', course_detail, name='course-detail'),

    # Admin Dashboard Endpoints for Flutter
    path('admin/stats/', AdminStatsView.as_view(), name='admin-stats'),
    path('admin/reports/', AdminReportsView.as_view(), name='admin-reports'),
    path('admin/reports/<int:pk>/resolve/', AdminReportResolveView.as_view(), name='admin-report-resolve'),

    # Notifications
    path('notifications/', my_notifications_view, name='my-notifications'),
    path('notifications/unread-count/', unread_notifications_count_view, name='notifications-unread-count'),
    path('notifications/read-all/', mark_all_notifications_read_view, name='notifications-read-all'),
    path('notifications/<int:pk>/read/', mark_notification_read_view, name='notification-read'),

    # Note Requests
    path('note-requests/', note_requests_list_create_view, name='note-requests'),
    path('note-requests/<int:pk>/vote/', note_request_vote_view, name='note-request-vote'),
    path('note-requests/<int:pk>/close/', note_request_close_view, name='note-request-close'),
    path('note-requests/<int:pk>/reopen/', note_request_reopen_view, name='note-request-reopen'),

    # Contributor Points & Leaderboard
    path('points/me/', my_points_view, name='my-points'),
    path('points/leaderboard/', points_leaderboard_view, name='points-leaderboard'),
]

urlpatterns = [
    path('admin/', admin.site.urls),

    # API Documentation (drf-spectacular)
    path('api/schema/', SpectacularAPIView.as_view(), name='schema'),
    path('api/docs/', SpectacularSwaggerView.as_view(url_name='schema'), name='swagger-ui'),

    # Mount API under both /api/ and /api/v1/ for client compatibility
    path('api/', include(api_patterns)),
    path('api/v1/', include(api_patterns)),
]

# Serve media files in development mode
if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
    urlpatterns += static(settings.STATIC_URL, document_root=settings.STATIC_ROOT)