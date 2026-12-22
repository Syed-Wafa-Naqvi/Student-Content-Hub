"""Module reports/models.py: backend logic for Student Content Hub."""
from django.conf import settings
from django.db import models


class ReportReason(models.TextChoices):
    INACCURATE = 'inaccurate', 'Inaccurate Content'
    INAPPROPRIATE = 'inappropriate', 'Inappropriate Content'
    COPYRIGHT = 'copyright', 'Copyright Violation'
    SPAM = 'spam', 'Spam or Misleading'
    BROKEN_FILE = 'broken_file', 'Corrupt or Unreadable File'
    SIMILARITY = 'similarity', 'Possible Plagiarism'
    OTHER = 'other', 'Other'


class ReportStatus(models.TextChoices):
    PENDING = 'pending', 'Pending'
    REVIEWED = 'reviewed', 'Reviewed'
    RESOLVED = 'resolved', 'Resolved'
    DISMISSED = 'dismissed', 'Dismissed'


# @model Report: database model
class Report(models.Model):
    resource = models.ForeignKey(
        'resources.Resource',
        on_delete=models.CASCADE,
        related_name='reports'
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='resource_reports'
    )
    reason = models.CharField(
        max_length=50,
        choices=ReportReason.choices,
        default=ReportReason.INACCURATE
    )
    description = models.TextField(blank=True, default='')
    details = models.TextField(blank=True, default='')
    status = models.CharField(
        max_length=20,
        choices=ReportStatus.choices,
        default=ReportStatus.PENDING
    )
    is_resolved = models.BooleanField(default=False)
    admin_notes = models.TextField(blank=True, default='')
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    @property
    def reporter(self):
        return self.user

    @reporter.setter
    def reporter(self, value):
        self.user = value

    def save(self, *args, **kwargs):
        if not self.description and self.details:
            self.description = self.details
        elif not self.details and self.description:
            self.details = self.description

        if self.is_resolved and self.status == ReportStatus.PENDING:
            self.status = ReportStatus.RESOLVED
        elif self.status == ReportStatus.RESOLVED:
            self.is_resolved = True

        super().save(*args, **kwargs)

    class Meta:
        verbose_name = 'Resource Report'
        verbose_name_plural = 'Resource Reports'
        ordering = ['-created_at']

    def __str__(self):
        return f"Report [{self.get_reason_display()}] on {self.resource.title} by {self.user.email}"


ResourceReport = Report