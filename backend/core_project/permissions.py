"""Module core_project/permissions.py: backend logic for Student Content Hub."""
from rest_framework import permissions


def is_platform_admin(user) -> bool:
    """
    Returns True if user is an active, approved platform administrator or superuser.
    """
    return bool(
        user
        and user.is_authenticated
        and user.is_active
        and (user.is_superuser or (getattr(user, 'role', '') == 'admin' and getattr(user, 'is_approved', False)))
    )


class IsPlatformAdmin(permissions.BasePermission):
    """
    Allows access only to active platform administrators or superusers.
    Students and unapproved accounts are denied.
    """
    def has_permission(self, request, view):
        return is_platform_admin(request.user)

    def has_object_permission(self, request, view, obj):
        return self.has_permission(request, view)


class IsAdminOrReadOnly(permissions.BasePermission):
    """
    Allows read-only access (GET, HEAD, OPTIONS) to anyone,
    but write/delete access only to active platform admins.
    """
    def has_permission(self, request, view):
        if request.method in permissions.SAFE_METHODS:
            return True
        return is_platform_admin(request.user)

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        return is_platform_admin(request.user)
