"""Module reports/admin.py: backend logic for Student Content Hub."""
from django.contrib import admin
from .models import Report


@admin.register(Report)
class ReportAdmin(admin.ModelAdmin):
    list_display = ('id', 'resource', 'user', 'reason', 'is_resolved', 'status', 'created_at')
    list_filter = ('is_resolved', 'status', 'reason', 'created_at')
    search_fields = ('resource__title', 'user__username', 'user__email', 'description', 'details')
    readonly_fields = ('created_at', 'updated_at')
    actions = ('mark_as_resolved',)

    @admin.action(description='Mark selected reports as resolved')
    def mark_as_resolved(self, request, queryset):
        queryset.update(is_resolved=True, status='resolved')