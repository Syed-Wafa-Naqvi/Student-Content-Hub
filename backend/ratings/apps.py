"""Module ratings/apps.py: backend logic for Student Content Hub."""
from __future__ import annotations

import logging
from django.apps import AppConfig

logger = logging.getLogger(__name__)

class RatingsConfig(AppConfig):
    """App configuration for the ratings module."""

    name = 'ratings'
    verbose_name = "Ratings"
    default_auto_field = "django.db.models.BigAutoField"

    def ready(self) -> None:
        """Import signal handlers and perform start‑up tasks."""
        try:
            import ratings.signals  # noqa: F401
            logger.debug("Ratings signal handlers imported successfully.")
        except Exception as exc:  # pragma: no cover
            logger.error("Failed to import ratings signals: %s", exc, exc_info=True)