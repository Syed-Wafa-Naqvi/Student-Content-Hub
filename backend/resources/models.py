"""Module resources/models.py: backend logic for Student Content Hub."""
import hashlib
import os
from django.conf import settings
from django.core.exceptions import ValidationError
from django.core.validators import FileExtensionValidator
from django.db import models


def validate_file_size(file):
    max_size_mb = 20
    if file.size > max_size_mb * 1024 * 1024:
        raise ValidationError(f"File size cannot exceed {max_size_mb}MB.")


# @model Course: database model
class Course(models.Model):
    name = models.CharField(max_length=255)
    code = models.CharField(max_length=50, unique=True, help_text="e.g., CS101, MATH202")
    department = models.CharField(max_length=100, blank=True, default='')
    description = models.TextField(blank=True, default='')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        verbose_name_plural = "Courses"
        ordering = ['code']

    def __str__(self):
        return f"{self.code} - {self.name}"


CourseCategory = Course


# @model Resource: database model
class Resource(models.Model):
    RESOURCE_TYPES = (
        ('lecture_note', 'Lecture Note'),
        ('past_paper', 'Past Paper'),
        ('assignment', 'Assignment'),
        ('syllabus', 'Syllabus'),
        ('other', 'Other'),
    )

    title = models.CharField(max_length=255)
    description = models.TextField(blank=True, default='')
    course = models.ForeignKey(Course, on_delete=models.PROTECT, related_name='resources')
    course_code = models.CharField(max_length=50, blank=True, default='')
    subject_code = models.CharField(max_length=50, blank=True, default='')
    department = models.CharField(max_length=100, blank=True, default='Computer Science')
    resource_type = models.CharField(max_length=50, choices=RESOURCE_TYPES, default='lecture_note')
    semester = models.CharField(max_length=50, blank=True, default='', help_text="e.g., Semester 1 to Semester 8")
    uploader = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='uploaded_resources')

    # Global tracking metrics
    average_rating = models.DecimalField(max_digits=3, decimal_places=2, default=0.00)
    is_verified = models.BooleanField(default=False)
    verified_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='verified_resources',
    )
    verified_at = models.DateTimeField(null=True, blank=True)
    recording_permission_confirmed = models.BooleanField(default=False)
    recording_permission_confirmed_at = models.DateTimeField(null=True, blank=True)
    total_ratings = models.PositiveIntegerField(default=0)
    download_count = models.PositiveIntegerField(default=0)
    is_duplicate = models.BooleanField(default=False)
    file_hash = models.CharField(max_length=64, blank=True, default='')

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return self.title

    @property
    def downloads_count(self):
        return self.download_count

    @downloads_count.setter
    def downloads_count(self, value):
        self.download_count = value

    @property
    def ratings_count(self):
        return self.total_ratings

    @ratings_count.setter
    def ratings_count(self, value):
        self.total_ratings = value

    def save(self, *args, **kwargs):
        if self.course and not self.course_code:
            self.course_code = self.course.code
        if not self.subject_code and self.course_code:
            self.subject_code = self.course_code
        super().save(*args, **kwargs)

    @property
    def trust_badge(self):
        if self.is_verified:
            return 'verified'
        pending_count = sum(1 for r in self.reports.all() if r.status == 'pending')
        if pending_count >= 2:
            return 'disputed'
        if pending_count >= 1:
            return 'unverified'
        non_owner_ratings = [r for r in self.ratings.all() if r.user_id != self.uploader_id]
        count = len(non_owner_ratings)
        if count >= 3:
            avg = sum(r.score for r in non_owner_ratings) / count
            if avg >= 4.0:
                return 'trusted'
        return 'unverified'

    def update_average_rating(self):
        ratings = self.ratings.all()
        total = ratings.count()
        if total > 0:
            avg = sum(r.score for r in ratings) / total
            self.average_rating = round(avg, 2)
            self.total_ratings = total
        else:
            self.average_rating = 0.00
            self.total_ratings = 0
        self.save(update_fields=['average_rating', 'total_ratings'])


def resource_file_path(instance, filename):
    code = getattr(instance.resource.course, 'code', 'general')
    return f"resources/course_{code}/{filename}"


# @model ResourceVersion: database model
class ResourceVersion(models.Model):
    resource = models.ForeignKey(Resource, on_delete=models.CASCADE, related_name='versions')
    version_number = models.PositiveIntegerField(default=1)
    file = models.FileField(
        upload_to=resource_file_path,
        validators=[
            FileExtensionValidator(allowed_extensions=[
                'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'rtf', 'odt', 'csv',
                'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'svg'
            ]),
            validate_file_size
        ]
    )
    file_hash = models.CharField(max_length=64, blank=True, editable=False, db_index=True)
    file_size = models.PositiveIntegerField(editable=False, default=0)
    file_type = models.CharField(max_length=50, blank=True, default='')
    changelog = models.TextField(blank=True, default='', help_text="Description of what changed in this version")
    is_latest = models.BooleanField(default=True)

    uploaded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='resource_versions',
        null=True,
        blank=True
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-version_number']
        unique_together = ('resource', 'version_number')

    def __str__(self):
        return f"{self.resource.title} - v{self.version_number}"

    @property
    def change_log(self):
        return self.changelog

    @change_log.setter
    def change_log(self, value):
        self.changelog = value

    def save(self, *args, **kwargs):
        if self.file and not self.file_hash:
            sha256 = hashlib.sha256()
            for chunk in self.file.chunks():
                sha256.update(chunk)
            self.file_hash = sha256.hexdigest()
            self.file_size = self.file.size
            ext = os.path.splitext(self.file.name)[1].lower()
            self.file_type = ext.replace('.', '')

        if self.file_hash and not self.resource.file_hash:
            self.resource.file_hash = self.file_hash
            self.resource.save(update_fields=['file_hash'])

        if self.is_latest and self.resource_id:
            ResourceVersion.objects.filter(
                resource=self.resource,
                is_latest=True
            ).exclude(pk=self.pk).update(is_latest=False)

        super().save(*args, **kwargs)


# @model UserActivityLog: database model
class UserActivityLog(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='activity_logs',
        null=True,
        blank=True
    )
    action = models.CharField(max_length=100)
    details = models.TextField(blank=True, default='')
    ip_address = models.GenericIPAddressField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.user} - {self.action} at {self.created_at}"


# @model ResourceDownload: database model
class ResourceDownload(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='resource_downloads',
    )
    resource = models.ForeignKey(
        Resource,
        on_delete=models.CASCADE,
        related_name='user_downloads',
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('user', 'resource')

    def __str__(self):
        return f"{self.user} downloaded {self.resource}"


# @model Notification: database model
class Notification(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='notifications',
    )
    type = models.CharField(max_length=50)
    message = models.TextField()
    link_type = models.CharField(max_length=40, blank=True, default='')
    link_id = models.PositiveIntegerField(null=True, blank=True)
    is_read = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']


# @model NoteRequest: database model
class NoteRequest(models.Model):
    STATUS_CHOICES = [
        ('open', 'Open'),
        ('fulfilled', 'Fulfilled'),
        ('closed', 'Closed'),
    ]
    requester = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='note_requests',
    )
    course = models.ForeignKey(
        Course,
        on_delete=models.CASCADE,
        related_name='note_requests',
    )
    resource_type = models.CharField(max_length=50, default='lecture_note')
    description = models.TextField(blank=True, default='')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='open')
    fulfilled_resource = models.ForeignKey(
        Resource,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='fulfilled_requests',
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']


# @model NoteRequestVote: database model
class NoteRequestVote(models.Model):
    request = models.ForeignKey(
        NoteRequest,
        on_delete=models.CASCADE,
        related_name='votes',
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='note_request_votes',
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('request', 'user')


# @model PointEvent: database model
class PointEvent(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='point_events',
    )
    resource = models.ForeignKey(
        Resource,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='point_events',
    )
    reason = models.CharField(max_length=60)
    points = models.IntegerField()
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']