"""Module ratings/models.py: backend logic for Student Content Hub."""
from django.conf import settings
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models


# @model Rating: database model
class Rating(models.Model):
    resource = models.ForeignKey(
        "resources.Resource",
        on_delete=models.CASCADE,
        related_name="ratings",
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="ratings",
    )
    score = models.PositiveSmallIntegerField(
        validators=[MinValueValidator(1), MaxValueValidator(5)]
    )
    comment = models.TextField(blank=True, default="")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["resource", "user"], name="unique_user_resource_rating"
            )
        ]
        indexes = [
            models.Index(fields=["resource", "created_at"]),
            models.Index(fields=["user", "created_at"]),
        ]

    def __str__(self):
        return f"{getattr(self.user, 'email', self.user.username)} - {self.resource.title} ({self.score}/5)"

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)
        if hasattr(self.resource, 'update_average_rating'):
            from resources.models import Resource
            fresh_res = Resource.objects.get(pk=self.resource_id)
            fresh_res.update_average_rating()
            if fresh_res.trust_badge == 'trusted':
                from resources.services import award_points
                award_points(fresh_res.uploader, fresh_res, 'trusted', 5)

    def delete(self, *args, **kwargs):
        resource = self.resource
        super().delete(*args, **kwargs)
        if hasattr(resource, 'update_average_rating'):
            resource.update_average_rating()