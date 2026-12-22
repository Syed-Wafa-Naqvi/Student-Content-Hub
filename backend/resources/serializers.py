"""Module resources/serializers.py: backend logic for Student Content Hub."""
import hashlib
import os
from django.core.files.uploadedfile import UploadedFile
from rest_framework import serializers
from .models import Course, Resource, ResourceVersion
from ratings.serializers import RatingSerializer
from reports.serializers import ReportSerializer


class CourseSerializer(serializers.ModelSerializer):
    class Meta:
        model = Course
        fields = ['id', 'name', 'code', 'department', 'description', 'created_at']
        read_only_fields = ['id', 'created_at']


class ResourceVersionSerializer(serializers.ModelSerializer):
    file_size_mb = serializers.SerializerMethodField()
    file_url = serializers.SerializerMethodField()
    resource_id = serializers.PrimaryKeyRelatedField(source='resource', read_only=True)
    change_log = serializers.CharField(source='changelog', read_only=True)

    class Meta:
        model = ResourceVersion
        fields = [
            'id',
            'resource',
            'resource_id',
            'version_number',
            'file',
            'file_url',
            'file_hash',
            'file_size',
            'file_size_mb',
            'file_type',
            'changelog',
            'change_log',
            'is_latest',
            'uploaded_by',
            'created_at',
        ]
        read_only_fields = [
            'id',
            'resource',
            'resource_id',
            'version_number',
            'file_url',
            'file_hash',
            'file_size',
            'file_size_mb',
            'file_type',
            'is_latest',
            'uploaded_by',
            'created_at',
        ]

    def get_file_size_mb(self, obj) -> float:
        if obj.file_size:
            return round(obj.file_size / (1024 * 1024), 2)
        return 0.0

    def get_file_url(self, obj) -> str:
        if obj.file:
            request = self.context.get('request')
            if request:
                return request.build_absolute_uri(obj.file.url)
            return obj.file.url
        return ""


class ResourceSerializer(serializers.ModelSerializer):
    course_name = serializers.CharField(source='course.name', read_only=True)
    course_code = serializers.CharField(required=False, allow_blank=False, max_length=50)
    uploader_name = serializers.CharField(source='uploader.username', read_only=True)
    uploader_id = serializers.PrimaryKeyRelatedField(source='uploader', read_only=True)
    uploader = serializers.PrimaryKeyRelatedField(read_only=True)
    versions = ResourceVersionSerializer(many=True, read_only=True)
    latest_version = serializers.SerializerMethodField()
    average_rating = serializers.FloatField(read_only=True)
    verified_by_name = serializers.CharField(source='verified_by.username', read_only=True, default='')
    ratings_count = serializers.IntegerField(read_only=True)
    file = serializers.SerializerMethodField()
    file_url = serializers.SerializerMethodField()

    class Meta:
        model = Resource
        fields = [
            'id',
            'title',
            'description',
            'resource_type',
            'course',
            'course_name',
            'course_code',
            'subject_code',
            'department',
            'semester',
            'uploader',
            'uploader_id',
            'uploader_name',
            'file_hash',
            'file',
            'file_url',
            'average_rating',
            'is_verified',
            'verified_by_name',
            'verified_at',
            'trust_badge',
            'ratings_count',
            'total_ratings',
            'download_count',
            'downloads_count',
            'versions',
            'latest_version',
            'created_at',
            'updated_at',
        ]
        read_only_fields = [
            'id',
            'course_name',
            'uploader',
            'uploader_id',
            'uploader_name',
            'file_hash',
            'file',
            'file_url',
            'average_rating',
            'is_verified',
            'verified_by_name',
            'verified_at',
            'trust_badge',
            'ratings_count',
            'total_ratings',
            'download_count',
            'downloads_count',
            'versions',
            'latest_version',
            'created_at',
            'updated_at',
        ]

    def update(self, instance, validated_data):
        raw_course_code = validated_data.pop('course_code', None)
        new_course = validated_data.get('course')

        if raw_course_code is not None:
            normalized_code = raw_course_code.strip().upper()
            if normalized_code:
                course_obj = Course.objects.filter(code__iexact=normalized_code).first()
                if not course_obj:
                    course_obj = Course.objects.create(
                        code=normalized_code,
                        name=f"Course {normalized_code}",
                        department=validated_data.get('department', instance.department or ''),
                    )
                validated_data['course'] = course_obj
                validated_data['course_code'] = course_obj.code
                validated_data['subject_code'] = course_obj.code
        elif new_course is not None:
            validated_data['course_code'] = new_course.code
            validated_data['subject_code'] = new_course.code

        return super().update(instance, validated_data)

    def to_representation(self, instance):
        ret = super().to_representation(instance)
        if instance.course_id and instance.course:
            ret['course_code'] = instance.course.code
        return ret

    def _get_latest_version_obj(self, obj):
        if not hasattr(obj, '_cached_latest_version'):
            if hasattr(obj, '_prefetched_objects_cache') and 'versions' in obj._prefetched_objects_cache:
                versions = list(obj.versions.all())
                obj._cached_latest_version = max(versions, key=lambda v: v.version_number) if versions else None
            else:
                obj._cached_latest_version = obj.versions.order_by('-version_number').first()
        return obj._cached_latest_version

    def get_file(self, obj):
        latest = self._get_latest_version_obj(obj)
        return latest.file.url if (latest and latest.file) else None

    def get_file_url(self, obj):
        latest = self._get_latest_version_obj(obj)
        if latest and latest.file:
            request = self.context.get('request')
            if request:
                return request.build_absolute_uri(latest.file.url)
            return latest.file.url
        return None

    def get_latest_version(self, obj):
        latest = self._get_latest_version_obj(obj)
        if latest:
            return ResourceVersionSerializer(latest, context=self.context).data
        return None


ResourceListSerializer = ResourceSerializer
ResourceDetailSerializer = ResourceSerializer


class UploadResourceSerializer(serializers.Serializer):
    title = serializers.CharField(max_length=255)
    description = serializers.CharField(required=False, allow_blank=True, default='')
    course_code = serializers.CharField(required=False, allow_blank=True)
    course_name = serializers.CharField(required=False, allow_blank=True, default='')
    course = serializers.CharField(required=False, allow_blank=True)
    subject_code = serializers.CharField(required=False, allow_blank=True, default='')
    department = serializers.ChoiceField(
        choices=[
            'Computer Science',
            'Artificial Intelligence',
            'Information Technology',
            'IT',
            'CS',
            'AI',
            'SE',
            'BBA',
            'IR',
            'International Relations',
            'Software Engineering',
            'Data Science',
            'Cyber Security',
            'Mathematics',
            'Electrical Engineering',
            'General',
        ],
        required=False,
        default='Computer Science',
    )
    semester = serializers.ChoiceField(
        choices=[f'Semester {i}' for i in range(1, 9)],
        required=False,
        default='Semester 1',
    )
    resource_type = serializers.ChoiceField(
        choices=['lecture_note', 'past_paper', 'quiz', 'syllabus', 'assignment', 'other'],
        required=False,
        default='lecture_note',
    )
    file = serializers.FileField(required=True)
    changelog = serializers.CharField(required=False, allow_blank=True, default='Initial upload')
    change_log = serializers.CharField(required=False, allow_blank=True, default='')
    parent_resource_id = serializers.IntegerField(required=False, allow_null=True)
    force_upload = serializers.BooleanField(required=False, default=False)

    def validate_file(self, value: UploadedFile) -> UploadedFile:
        max_size = 20 * 1024 * 1024
        if value.size > max_size:
            raise serializers.ValidationError("File size exceeds the 20MB limit.")

        allowed_extensions = [
            '.pdf', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.txt', '.rtf', '.odt', '.csv',
            '.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.svg'
        ]
        ext = os.path.splitext(value.name)[1].lower()
        if ext not in allowed_extensions:
            raise serializers.ValidationError(
                f"Unsupported file type '{ext}'. Allowed types: PDF, DOC, DOCX, PPT, PPTX, XLS, XLSX, TXT, and images (JPG, PNG, WEBP, GIF)."
            )

        return value


ResourceUploadSerializer = UploadResourceSerializer


class ResourceVersionUploadSerializer(serializers.Serializer):
    file = serializers.FileField(required=True)
    changelog = serializers.CharField(required=False, allow_blank=True, default='Version update')
    change_log = serializers.CharField(required=False, allow_blank=True, default='')

    def validate_file(self, value: UploadedFile) -> UploadedFile:
        max_size = 20 * 1024 * 1024
        if value.size > max_size:
            raise serializers.ValidationError("File size exceeds the 20MB limit.")

        allowed_extensions = [
            '.pdf', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.txt', '.rtf', '.odt', '.csv',
            '.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.svg'
        ]
        ext = os.path.splitext(value.name)[1].lower()
        if ext not in allowed_extensions:
            raise serializers.ValidationError(
                f"Unsupported file type '{ext}'. Allowed types: PDF, DOC, DOCX, PPT, PPTX, XLS, XLSX, TXT, and images (JPG, PNG, WEBP, GIF)."
            )

        return value