"""Module core_project/asgi.py: backend logic for Student Content Hub."""
import os
from django.core.asgi import get_asgi_application

# Ensure the correct settings module is used
# In production this should be set through an environment variable
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "core_project.settings")

# The ASGI application (for Django, ASGI 3)
application = get_asgi_application()