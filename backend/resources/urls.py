"""Module resources/urls.py: backend logic for Student Content Hub."""
from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import (
    CourseViewSet,
    ResourceViewSet,
    ResourceVersionViewSet,
)

router = DefaultRouter()
router.register(r'courses', CourseViewSet, basename='course')
router.register(r'versions', ResourceVersionViewSet, basename='resourceversion')
router.register(r'', ResourceViewSet, basename='resource')

urlpatterns = [
    path('', include(router.urls)),
]