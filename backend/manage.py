"""Module manage.py: backend logic for Student Content Hub."""
#!/usr/bin/env python
"""Django's command-line utility for administrative tasks."""
import os
import sys


def _ensure_project_venv():
    """Re-exec with backend/env/bin/python if invoked directly via system python."""
    if sys.prefix != sys.base_prefix or os.environ.get('_MANAGE_VENV_REEXEC') == '1':
        return
    base_dir = os.path.dirname(os.path.abspath(__file__))
    candidates = [
        os.path.join(base_dir, 'env', 'bin', 'python'),
        os.path.join(base_dir, 'env', 'Scripts', 'python.exe'),
    ]
    for candidate in candidates:
        if os.path.isfile(candidate):
            os.environ['_MANAGE_VENV_REEXEC'] = '1'
            os.execv(candidate, [candidate, *sys.argv])


def main():
    """Run administrative tasks."""
    _ensure_project_venv()
    os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'core_project.settings')
    try:
        from django.core.management import execute_from_command_line
    except ImportError as exc:
        raise ImportError(
            "Couldn't import Django. Are you sure it's installed and "
            "available on your PYTHONPATH environment variable? Did you "
            "forget to activate a virtual environment?"
        ) from exc
    execute_from_command_line(sys.argv)


if __name__ == '__main__':
    main()