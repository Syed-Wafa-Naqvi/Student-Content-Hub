"""Module resources/admin.py: backend logic for Student Content Hub."""
from django.contrib import admin
from django.utils.html import format_html
from .models import (
    Course,
    Resource,
    ResourceVersion,
    UserActivityLog
)


@admin.register(Course)
class CourseAdmin(admin.ModelAdmin):
    list_display = ('name', 'code', 'department', 'created_at')
    search_fields = ('name', 'code', 'department', 'description')
    list_filter = ('created_at',)
    ordering = ('code',)


class ResourceVersionInline(admin.TabularInline):
    model = ResourceVersion
    extra = 0
    readonly_fields = ('file_hash', 'file_size', 'version_number', 'created_at', 'download_link')
    can_delete = False

    def download_link(self, obj):
        if obj.file:
            return format_html('<a href="{}" target="_blank">Download File</a>', obj.file.url)
        return "No File"
    download_link.short_description = "File"


@admin.register(Resource)
class ResourceAdmin(admin.ModelAdmin):
    list_display = (
        'title', 
        'course', 
        'resource_type', 
        'uploader', 
        'semester', 
        'average_rating', 
        'is_duplicate', 
        'created_at'
    )
    list_filter = (
        'resource_type', 
        'semester', 
        'is_duplicate', 
        'course', 
        'created_at'
    )
    search_fields = ('title', 'description', 'uploader__username', 'uploader__email')
    readonly_fields = ('file_hash', 'average_rating', 'created_at', 'updated_at')
    inlines = [ResourceVersionInline]
    
    actions = ['mark_as_verified', 'clear_duplicate_flag']

    def mark_as_verified(self, request, queryset):
        updated = queryset.update(is_duplicate=False)
        self.message_user(request, f"{updated} resources successfully marked as verified/non-duplicate.")
    mark_as_verified.short_description = "Mark selected resources as verified (not duplicate)"

    def clear_duplicate_flag(self, request, queryset):
        updated = queryset.update(is_duplicate=False)
        self.message_user(request, f"Cleared duplicate flag for {updated} resources.")
    clear_duplicate_flag.short_description = "Clear duplicate warning"


@admin.register(ResourceVersion)
class ResourceVersionAdmin(admin.ModelAdmin):
    list_display = ('resource', 'version_number', 'file_size_mb', 'is_latest', 'created_at')
    list_filter = ('is_latest', 'created_at')
    search_fields = ('resource__title', 'changelog', 'file_hash')
    readonly_fields = ('file_hash', 'file_size', 'created_at')

    def file_size_mb(self, obj):
        if obj.file_size:
            return f"{obj.file_size / (1024 * 1024):.2f} MB"
        return "0 MB"
    file_size_mb.short_description = "Size"


@admin.register(UserActivityLog)
class UserActivityLogAdmin(admin.ModelAdmin):
    list_display = ('user', 'action', 'ip_address', 'created_at')
    list_filter = ('action', 'created_at')
    search_fields = ('user__username', 'action', 'ip_address', 'details')
    readonly_fields = ('user', 'action', 'details', 'ip_address', 'created_at')

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False