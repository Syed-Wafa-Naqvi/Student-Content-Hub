"""Module core_project/wsgi.py: backend logic for Student Content Hub."""
import os
from django.core.wsgi import get_wsgi_application

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'core_project.settings')

application = get_wsgi_application()