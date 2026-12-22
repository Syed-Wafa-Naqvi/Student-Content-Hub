"""Module resources/apps.py: backend logic for Student Content Hub."""
from django.apps import AppConfig


class ResourcesConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'resources'
    verbose_name = 'Academic Resources'

    def ready(self):
        import resources.signals  # noqa