from rest_framework import permissions


class IsPlatformAdmin(permissions.BasePermission):
    """
    Allows access only to active platform administrators or superusers.
    Students and unapproved accounts are denied.
    """
    def has_permission(self, request, view):
        u = request.user
        return bool(
            u and u.is_authenticated and u.is_active and
            (u.is_superuser or (getattr(u, 'role', '') == 'admin' and getattr(u, 'is_approved', False)))
        )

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
        u = request.user
        return bool(
            u and u.is_authenticated and u.is_active and
            (u.is_superuser or (getattr(u, 'role', '') == 'admin' and getattr(u, 'is_approved', False)))
        )

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        u = request.user
        return bool(
            u and u.is_authenticated and u.is_active and
            (u.is_superuser or (getattr(u, 'role', '') == 'admin' and getattr(u, 'is_approved', False)))
        )
