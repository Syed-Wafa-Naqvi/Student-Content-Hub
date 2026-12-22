"""Module resources/services.py: backend logic for Student Content Hub."""
from django.db.models import Sum
from .models import Notification, PointEvent


def create_notification(user, type_name: str, message: str, link_type: str = '', link_id=None):
    if not user:
        return None
    return Notification.objects.create(
        user=user,
        type=type_name,
        message=message,
        link_type=link_type,
        link_id=link_id,
    )


def award_points(user, resource, reason: str, points: int, unique_per_resource: bool = True, max_per_resource: int | None = None):
    if not user:
        return None
    if unique_per_resource and resource is not None:
        if PointEvent.objects.filter(user=user, resource=resource, reason=reason).exists():
            return None
    if max_per_resource is not None and resource is not None:
        current_total = (
            PointEvent.objects.filter(user=user, resource=resource, reason=reason)
            .aggregate(total=Sum('points'))['total']
            or 0
        )
        if current_total >= max_per_resource:
            return None
        points = min(points, max_per_resource - current_total)
        if points <= 0:
            return None
    return PointEvent.objects.create(
        user=user,
        resource=resource,
        reason=reason,
        points=points,
    )

