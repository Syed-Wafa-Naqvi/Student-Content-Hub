"""Module authentication/models.py: backend logic for Student Content Hub."""
from django.contrib.auth.models import AbstractUser
from django.db import models
from django.utils.translation import gettext_lazy as _
from django.utils import timezone
from datetime import timedelta


class User(AbstractUser):
    """
    Custom User model extending Django's AbstractUser to support
    role-based access control (Student vs Admin) and additional fields.
    """
    class Role(models.TextChoices):
        STUDENT = 'student', _('Student')
        ADMIN = 'admin', _('Admin')

    email = models.EmailField(_('email address'), unique=True)
    role = models.CharField(
        max_length=20,
        choices=Role.choices,
        default=Role.STUDENT,
        help_text=_('Designates the user role within the platform for permissions.')
    )
    university_id = models.CharField(
        max_length=50,
        blank=True,
        default='',
        help_text=_('Institutional identification number for students.')
    )
    student_id = models.CharField(
        max_length=50,
        blank=True,
        default='',
        help_text=_('Student ID number.')
    )
    department = models.CharField(
        max_length=100,
        blank=True,
        default='Computer Science',
        help_text=_('Academic department (e.g. Computer Science, Artificial Intelligence, Information Technology).')
    )
    semester = models.CharField(
        max_length=50,
        blank=True,
        default='Semester 1',
        help_text=_('Current semester of the student (Semester 1 to Semester 8).')
    )
    is_approved = models.BooleanField(
        default=True,
        help_text=_('Designates whether this user has been approved by a super admin. Admins require manual approval.')
    )

    # Use email as the primary login identifier instead of username
    USERNAME_FIELD = 'email'
    REQUIRED_FIELDS = ['username', 'first_name', 'last_name']

    def __str__(self):
        return f"{self.email} ({self.get_role_display()})"

    @property
    def is_student(self):
        return self.role == self.Role.STUDENT

    @property
    def is_admin_role(self):
        return (self.role == self.Role.ADMIN or self.is_superuser or self.is_staff) and self.is_approved


# @model OTPVerification: database model
class OTPVerification(models.Model):
    """
    Stores 6-digit one-time passcodes generated for student email verification.
    Valid for 60 seconds (1 minute).
    """
    email = models.EmailField(db_index=True)
    otp = models.CharField(max_length=6)
    attempts = models.PositiveSmallIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)
    is_verified = models.BooleanField(default=False)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"OTP for {self.email}: {self.otp} (Verified: {self.is_verified})"

    def is_expired(self, expiry_seconds=120):
        # 60s timer in UI; 120s server grace window
        return timezone.now() > self.created_at + timedelta(seconds=expiry_seconds)