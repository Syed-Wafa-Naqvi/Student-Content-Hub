from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView
from resources.views import CourseViewSet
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