"""Module ratings/admin.py: backend logic for Student Content Hub."""
from django.contrib import admin
from .models import Rating


@admin.register(Rating)
class RatingAdmin(admin.ModelAdmin):
    list_display = ('resource', 'user', 'score', 'created_at', 'updated_at')
    list_filter = ('score', 'created_at')
    search_fields = ('resource__title', 'user__username', 'comment')
    readonly_fields = ('created_at', 'updated_at')
    ordering = ('-created_at',)
    
    fieldsets = (
        ('Rating Details', {
            'fields': ('resource', 'user', 'score', 'comment')
        }),
        ('Timestamps', {
            'fields': ('created_at', 'updated_at'),
            'classes': ('collapse',)
        }),
    )