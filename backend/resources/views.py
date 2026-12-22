"""Module resources/views.py: backend logic for Student Content Hub."""
import hashlib
import logging
import os
import re
from django.db import transaction
from django.db.models import F, ProtectedError, Q
from django.http import Http404
from django.shortcuts import get_object_or_404
from django_filters.rest_framework import DjangoFilterBackend
from rest_framework import filters, generics, permissions, status, viewsets
from rest_framework.decorators import action
from rest_framework.parsers import FormParser, MultiPartParser, JSONParser
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Course, NoteRequest, Resource, ResourceDownload, ResourceVersion
from .services import award_points, create_notification
from .serializers import (
    CourseSerializer,
    ResourceSerializer,
    ResourceVersionSerializer,
    UploadResourceSerializer,
    ResourceVersionUploadSerializer,
)
from ratings.models import Rating
from ratings.serializers import RatingSerializer
from reports.models import Report
from reports.serializers import ReportSerializer
from core_project.permissions import IsAdminOrReadOnly, is_platform_admin

logger = logging.getLogger(__name__)


def calculate_file_hash(file_obj):
    sha256 = hashlib.sha256()
    if hasattr(file_obj, 'seek'):
        file_obj.seek(0)
    for chunk in file_obj.chunks():
        sha256.update(chunk)
    if hasattr(file_obj, 'seek'):
        file_obj.seek(0)
    return sha256.hexdigest()


class IsOwnerOrAdmin(permissions.BasePermission):
    def has_object_permission(self, request, view, obj):
        if is_platform_admin(request.user):
            return True
        if hasattr(obj, "uploader"):
            return obj.uploader == request.user
        if hasattr(obj, "resource"):
            return obj.resource.uploader == request.user
        return False


# @endpoint API view handler
class CourseViewSet(viewsets.ModelViewSet):
    queryset = Course.objects.all().order_by('code')
    serializer_class = CourseSerializer
    permission_classes = [IsAdminOrReadOnly]
    filter_backends = [filters.SearchFilter]
    search_fields = ['name', 'code', 'department']

    def destroy(self, request, *args, **kwargs):
        try:
            return super().destroy(request, *args, **kwargs)
        except ProtectedError:
            return Response(
                {"detail": "Cannot delete this course because it still has resources."},
                status=status.HTTP_409_CONFLICT,
            )


# @endpoint API view handler
class ResourceViewSet(viewsets.ModelViewSet):
    queryset = (
        Resource.objects.all()
        .select_related('course', 'uploader')
        .prefetch_related('versions')
        .order_by("-created_at")
    )
    serializer_class = ResourceSerializer
    permission_classes = [permissions.IsAuthenticatedOrReadOnly]
    filter_backends = [
        DjangoFilterBackend,
        filters.SearchFilter,
        filters.OrderingFilter,
    ]
    filterset_fields = ["semester", "resource_type", "uploader"]
    search_fields = ["title", "description", "course_code", "course__code", "course__name", "department"]
    ordering_fields = ["created_at", "download_count", "average_rating"]
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    def get_permissions(self):
        if self.action in ['update', 'partial_update', 'destroy']:
            return [permissions.IsAuthenticated(), IsOwnerOrAdmin()]
        if self.action == 'versions' and self.request.method == 'POST':
            return [permissions.IsAuthenticated(), IsOwnerOrAdmin()]
        return super().get_permissions()

    def get_queryset(self):
        qs = super().get_queryset().prefetch_related('reports', 'ratings')
        course_param = self.request.query_params.get('course')
        if course_param:
            course_clean = course_param.strip()
            course_q = Q(course_code__iexact=course_clean) | Q(course__code__iexact=course_clean)
            if course_clean.isdigit():
                course_q |= Q(course_id=int(course_clean))
            qs = qs.filter(course_q)
        dept_param = self.request.query_params.get('department')
        if dept_param:
            dept_clean = dept_param.strip()
            if dept_clean.lower() in ['it', 'information technology']:
                qs = qs.filter(Q(department__iexact='IT') | Q(department__iexact='Information Technology'))
            else:
                qs = qs.filter(department__iexact=dept_clean)
        trust_badge = self.request.query_params.get('trust_badge')
        if trust_badge:
            badge_lower = trust_badge.strip().lower()
            matching_ids = [r.id for r in qs if r.trust_badge == badge_lower]
            qs = qs.filter(id__in=matching_ids)
        ordering = self.request.query_params.get('ordering')
        if ordering in ('trust_badge', '-trust_badge'):
            rank = {'verified': 0, 'trusted': 1, 'unverified': 2, 'disputed': 3}
            reverse = ordering.startswith('-')
            ordered_ids = [r.id for r in sorted(qs, key=lambda r: rank.get(r.trust_badge, 4), reverse=reverse)]
            from django.db.models import Case, When
            if ordered_ids:
                preserved = Case(*[When(pk=pk, then=pos) for pos, pk in enumerate(ordered_ids)])
                qs = qs.order_by(preserved)
        return qs

    def create(self, request, *args, **kwargs):
        upload_serializer = UploadResourceSerializer(data=request.data)
        if not upload_serializer.is_valid():
            return Response(
                {
                    "success": False,
                    "message": "Validation failed.",
                    "errors": upload_serializer.errors,
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        validated_data = upload_serializer.validated_data
        file_obj = validated_data["file"]
        file_hash = calculate_file_hash(file_obj)
        raw_force = request.data.get("force_upload", False)
        requested_force = bool(validated_data.get("force_upload", False)) or (
            isinstance(raw_force, str) and raw_force.strip().lower() == "true"
        )
        force_upload = requested_force and is_platform_admin(request.user)

        existing_version = ResourceVersion.objects.filter(file_hash=file_hash).first()
        if existing_version and not force_upload:
            return Response(
                {
                    "success": False,
                    "message": "Duplicate file detected.",
                    "errors": {
                        "file": ["This exact file has already been uploaded."]
                    },
                    "existing_resource": existing_version.resource.id,
                    "duplicate_resource_id": existing_version.resource.id,
                },
                status=status.HTTP_409_CONFLICT,
            )

        # Find or create Course (by code or course_name)
        raw_course = (validated_data.get("course_code") or validated_data.get("course") or "").strip()
        course_name = (validated_data.get("course_name") or "").strip()
        normalized_code = re.sub(r'[\s\-]+', '', raw_course).upper() if raw_course else ""

        course_obj = None
        if normalized_code:
            course_obj = Course.objects.filter(
                Q(code__iexact=normalized_code) | Q(name__iexact=raw_course)
            ).first()
        if not course_obj and course_name:
            course_obj = Course.objects.filter(name__iexact=course_name).first()

        if not course_obj:
            is_real_code = bool(normalized_code and re.match(r'^[A-Z]{2,6}\d{2,4}[A-Z]?$', normalized_code))
            effective_name = course_name or (raw_course if raw_course and not is_real_code else "")
            if effective_name:
                if sum(1 for ch in effective_name if ch.isalpha()) < 3:
                    return Response(
                        {
                            "success": False,
                            "message": "Course name must contain at least 3 letters.",
                            "errors": {"course_name": ["Course name must contain at least 3 letters."]},
                        },
                        status=status.HTTP_400_BAD_REQUEST,
                    )
                words = [w for w in re.split(r'\s+', effective_name) if w and w[0].isalnum()]
                initials = ''.join(w[0].upper() for w in words[:3]) or 'CRS'
                if len(initials) == 1:
                    initials = (words[0][:2].upper() if len(words[0]) >= 2 else f"{initials}C")
                num = 101
                candidate = f"{initials}{num}"
                while Course.objects.filter(code__iexact=candidate).exists():
                    num += 1
                    candidate = f"{initials}{num}"
                course_obj = Course.objects.create(code=candidate, name=effective_name)
            else:
                code_to_use = normalized_code or "GEN101"
                course_obj = Course.objects.create(code=code_to_use, name=f"Course {code_to_use}")

        parent_resource_id = validated_data.get("parent_resource_id")
        changelog = validated_data.get("changelog") or validated_data.get("change_log") or "Initial upload"

        try:
            with transaction.atomic():
                if parent_resource_id:
                    resource = get_object_or_404(Resource, id=parent_resource_id)
                    if not IsOwnerOrAdmin().has_object_permission(request, self, resource):
                        self.permission_denied(request, message="You do not have permission to modify this resource.")
                    for field in ("title", "description", "department", "semester", "resource_type"):
                        if field in request.data:
                            setattr(resource, field, validated_data[field])
                    if "course_code" in request.data or "course" in request.data:
                        resource.course = course_obj
                        resource.course_code = course_obj.code
                    resource.save()
                else:
                    resource = Resource.objects.create(
                        title=validated_data["title"],
                        description=validated_data.get("description", ""),
                        course=course_obj,
                        course_code=course_obj.code,
                        subject_code=course_obj.code,
                        department=validated_data.get("department", "Computer Science"),
                        semester=validated_data.get("semester", "Semester 1"),
                        resource_type=validated_data.get("resource_type", "lecture_note"),
                        uploader=request.user,
                        file_hash=file_hash,
                    )

                latest_v = resource.versions.order_by("-version_number").first()
                next_v = (latest_v.version_number + 1) if latest_v else 1

                ext = os.path.splitext(file_obj.name)[1].lower().replace('.', '')
                ResourceVersion.objects.create(
                    resource=resource,
                    file=file_obj,
                    version_number=next_v,
                    changelog=changelog,
                    file_hash=file_hash,
                    file_size=file_obj.size,
                    file_type=ext,
                    uploaded_by=request.user,
                    is_latest=True,
                )

            serializer = ResourceSerializer(resource, context={"request": request})
            if not parent_resource_id:
                perm = request.data.get('recording_permission_confirmed')
                if perm is True or (isinstance(perm, str) and perm.strip().lower() == 'true'):
                    from django.utils import timezone
                    resource.recording_permission_confirmed = True
                    resource.recording_permission_confirmed_at = timezone.now()
                    resource.save(update_fields=['recording_permission_confirmed', 'recording_permission_confirmed_at'])
                notes_text = (request.data.get('notes_text') or '').strip()
                if notes_text:
                    from ai_assistant.models import ResourceTextCache
                    method = (request.data.get('extraction_method') or 'audio_notes').strip()
                    if method not in {'audio_notes', 'video_transcript'}:
                        method = 'audio_notes'
                    if method == 'video_transcript' and len(notes_text) > 3000:
                        pages = []
                        for idx, start in enumerate(range(0, len(notes_text), 3000), start=1):
                            pages.append({'page': idx, 'text': notes_text[start:start + 3000]})
                    else:
                        pages = [{'page': 1, 'text': notes_text}]
                    cache = ResourceTextCache.objects.update_or_create(
                        resource=resource,
                        defaults={
                            'extraction_status': 'ok',
                            'extraction_method': method,
                            'total_pages': len(pages),
                            'pages_json': pages,
                            'full_text': notes_text,
                        },
                    )[0]
                else:
                    from ai_assistant.extractor import extract_resource_content
                    cache = extract_resource_content(resource)
                if cache and (cache.full_text or '').strip():
                    from ai_assistant.views import compute_text_similarity
                    from reports.models import Report
                    sim = compute_text_similarity(cache.full_text, exclude_resource_id=resource.id)
                    if sim.get('flagged_for_review'):
                        match_desc = ', '.join(
                            f"{m.get('similarity_percent')}% similar to {m.get('resource_title')}"
                            for m in (sim.get('matches') or [])[:3]
                        )
                        Report.objects.create(
                            resource=resource,
                            user=request.user,
                            reason='similarity',
                            details=f"Flagged for similarity ({sim.get('similarity_percent')}%): {match_desc}",
                        )
                award_points(request.user, resource, 'upload', 10)
                matching_reqs = NoteRequest.objects.filter(
                    course=course_obj,
                    resource_type=resource.resource_type,
                    status='open',
                ).prefetch_related('votes__user')
                for nr in matching_reqs:
                    nr.status = 'fulfilled'
                    nr.fulfilled_resource = resource
                    nr.save(update_fields=['status', 'fulfilled_resource'])
                    award_points(request.user, resource, 'fulfill_request', 5)
                    notified_ids = set()
                    if nr.requester_id != request.user.id:
                        create_notification(
                            nr.requester,
                            'note_request_fulfilled',
                            f"Your note request for {course_obj.code} was fulfilled by '{resource.title}'.",
                            link_type='resource',
                            link_id=resource.id,
                        )
                        notified_ids.add(nr.requester_id)
                    for vote in nr.votes.all():
                        if vote.user_id not in notified_ids and vote.user_id != request.user.id:
                            create_notification(
                                vote.user,
                                'note_request_fulfilled',
                                f"A note request you voted on ({course_obj.code}) was fulfilled by '{resource.title}'.",
                                link_type='resource',
                                link_id=resource.id,
                            )
                            notified_ids.add(vote.user_id)
            return Response(serializer.data, status=status.HTTP_201_CREATED)

        except Http404:
            raise
        except permissions.exceptions.PermissionDenied:
            raise
        except Exception as e:
            logger.exception("Error processing resource upload: %s", e)
            return Response(
                {
                    "success": False,
                    "message": "An error occurred during upload. Please try again.",
                    "errors": {"detail": ["File upload could not be completed."]},
                },
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )

    def destroy(self, request, *args, **kwargs):
        instance = self.get_object()
        if is_platform_admin(request.user) and instance.uploader != request.user:
            award_points(instance.uploader, None, 'moderation_removal', -20, unique_per_resource=False)
        return super().destroy(request, *args, **kwargs)

    @action(detail=True, methods=['get', 'post'], url_path='versions')
    def versions(self, request, pk=None):
        resource = self.get_object()
        if request.method == 'GET':
            versions_qs = resource.versions.all().order_by('-version_number')
            serializer = ResourceVersionSerializer(versions_qs, many=True, context={'request': request})
            return Response(serializer.data)

        # POST new version: ensure only owner or admin can upload versions to this resource
        if not IsOwnerOrAdmin().has_object_permission(request, self, resource):
            self.permission_denied(request, message="You do not have permission to add versions to this resource.")

        upload_serializer = ResourceVersionUploadSerializer(data=request.data)
        if not upload_serializer.is_valid():
            return Response(upload_serializer.errors, status=status.HTTP_400_BAD_REQUEST)

        file_obj = upload_serializer.validated_data['file']
        changelog = (
            upload_serializer.validated_data.get('changelog') or
            upload_serializer.validated_data.get('change_log') or
            'Version update'
        )
        file_hash = calculate_file_hash(file_obj)
        existing_version = ResourceVersion.objects.filter(file_hash=file_hash).first()
        if existing_version:
            return Response(
                {
                    "success": False,
                    "message": "Duplicate file detected.",
                    "errors": {"file": ["This exact file has already been uploaded."]},
                    "existing_resource": existing_version.resource.id,
                    "duplicate_resource_id": existing_version.resource.id,
                },
                status=status.HTTP_409_CONFLICT,
            )

        latest_v = resource.versions.order_by("-version_number").first()
        next_v = (latest_v.version_number + 1) if latest_v else 1
        ext = os.path.splitext(file_obj.name)[1].lower().replace('.', '')

        new_version = ResourceVersion.objects.create(
            resource=resource,
            file=file_obj,
            version_number=next_v,
            changelog=changelog,
            file_hash=file_hash,
            file_size=file_obj.size,
            file_type=ext,
            uploaded_by=request.user if request.user.is_authenticated else None,
            is_latest=True,
        )

        res_serializer = ResourceSerializer(resource, context={'request': request})
        return Response(res_serializer.data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=['get', 'post'], url_path='ratings')
    def ratings(self, request, pk=None):
        resource = self.get_object()
        if request.method == 'GET':
            ratings_qs = resource.ratings.all().order_by('-created_at')
            serializer = RatingSerializer(ratings_qs, many=True, context={'request': request})
            return Response(serializer.data)

        if not request.user.is_authenticated:
            return Response({"detail": "Authentication required"}, status=status.HTTP_401_UNAUTHORIZED)

        if resource.uploader == request.user:
            return Response({"detail": "You cannot rate your own resource."}, status=status.HTTP_403_FORBIDDEN)

        data = request.data.copy() if hasattr(request.data, 'copy') else dict(request.data)
        data['resource'] = resource.id
        serializer = RatingSerializer(data=data, context={'request': request})
        serializer.is_valid(raise_exception=True)

        score = serializer.validated_data.get('score')
        comment = serializer.validated_data.get('comment', '')

        rating, created = Rating.objects.update_or_create(
            resource=resource,
            user=request.user,
            defaults={'score': score, 'comment': comment}
        )
        # Rating.save() automatically recalculates resource.update_average_rating()
        if resource.trust_badge == 'trusted':
            award_points(resource.uploader, resource, 'trusted', 5)
        out_serializer = RatingSerializer(rating, context={'request': request})
        return Response(out_serializer.data, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)

    @action(detail=True, methods=['get', 'post'], url_path='rate')
    def rate(self, request, pk=None):
        return self.ratings(request, pk=pk)

    @action(detail=True, methods=['post'], url_path='reports')
    def reports(self, request, pk=None):
        resource = self.get_object()
        if not request.user.is_authenticated:
            return Response({"detail": "Authentication required"}, status=status.HTTP_401_UNAUTHORIZED)

        if resource.uploader == request.user:
            return Response(
                {"success": False, "message": "You cannot report your own resource."},
                status=status.HTTP_403_FORBIDDEN,
            )
        if Report.objects.filter(resource=resource, user=request.user, status='pending').exists():
            return Response(
                {"success": False, "message": "You already have a pending report for this resource."},
                status=status.HTTP_409_CONFLICT,
            )

        data = request.data.copy() if hasattr(request.data, 'copy') else dict(request.data)
        data['resource'] = resource.id
        if 'reason' not in data or not data.get('reason'):
            data['reason'] = 'other'
        serializer = ReportSerializer(data=data, context={'request': request})
        if not serializer.is_valid():
            return Response(
                {
                    "success": False,
                    "message": "Validation failed.",
                    "errors": serializer.errors,
                },
                status=status.HTTP_400_BAD_REQUEST,
            )
        serializer.save(user=request.user)
        return Response({
            "success": True,
            "message": "Report submitted successfully.",
            "data": serializer.data
        }, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=['get'], url_path='download')
    def download(self, request, pk=None):
        if not request.user.is_authenticated:
            return Response({"detail": "Authentication required"}, status=status.HTTP_401_UNAUTHORIZED)
        resource = self.get_object()
        latest = resource.versions.order_by('-version_number').first()
        if not latest or not latest.file:
            return Response({"detail": "No file found for this resource."}, status=status.HTTP_404_NOT_FOUND)

        _, created = ResourceDownload.objects.get_or_create(user=request.user, resource=resource)
        if created:
            Resource.objects.filter(pk=resource.pk).update(download_count=F('download_count') + 1)
            resource.refresh_from_db(fields=['download_count'])
            if request.user != resource.uploader:
                award_points(resource.uploader, resource, 'download', 2, unique_per_resource=False, max_per_resource=20)

        file_url = request.build_absolute_uri(latest.file.url)
        return Response({
            "success": True,
            "message": "Download link generated successfully.",
            "data": {"download_url": file_url, "file_name": latest.file.name}
        })

    @action(detail=True, methods=['post'], url_path='verify')
    def verify(self, request, pk=None):
        if not request.user.is_authenticated or not is_platform_admin(request.user):
            return Response({"detail": "Only approved admins can verify resources."}, status=status.HTTP_403_FORBIDDEN)
        resource = self.get_object()
        was_verified = resource.is_verified
        if 'is_verified' in request.data:
            val = request.data.get('is_verified')
            resource.is_verified = val is True or (isinstance(val, str) and val.strip().lower() == 'true')
        else:
            resource.is_verified = not resource.is_verified
        if resource.is_verified:
            from django.utils import timezone
            resource.verified_by = request.user
            resource.verified_at = timezone.now()
        else:
            resource.verified_by = None
            resource.verified_at = None
        resource.save(update_fields=['is_verified', 'verified_by', 'verified_at'])
        if resource.is_verified:
            from .models import Notification
            if not was_verified and not Notification.objects.filter(
                user=resource.uploader, type='resource_verified', link_id=resource.id
            ).exists():
                create_notification(
                    resource.uploader,
                    'resource_verified',
                    f"Your resource '{resource.title}' was verified by an admin.",
                    link_type='resource',
                    link_id=resource.id,
                )
            award_points(resource.uploader, resource, 'verified', 15)
        return Response({
            "success": True,
            "is_verified": resource.is_verified,
            "verified_by_name": resource.verified_by.username if resource.verified_by else '',
            "verified_at": resource.verified_at.isoformat() if resource.verified_at else None,
            "trust_badge": resource.trust_badge,
        })


# @endpoint API view handler
class ResourceVersionViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = ResourceVersion.objects.all().order_by("-created_at")
    serializer_class = ResourceVersionSerializer
    permission_classes = [permissions.IsAuthenticatedOrReadOnly]


# Standalone class views for compatibility with existing imports
ResourceListView = ResourceViewSet
ResourceDetailView = ResourceViewSet
ResourceVersionListView = ResourceVersionViewSet


# @endpoint API view handler
class ResourceDownloadView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk, *args, **kwargs):
        version = get_object_or_404(ResourceVersion, pk=pk)
        resource = version.resource
        _, created = ResourceDownload.objects.get_or_create(user=request.user, resource=resource)
        if created:
            Resource.objects.filter(pk=resource.pk).update(download_count=F('download_count') + 1)
            resource.refresh_from_db(fields=['download_count'])
            if request.user != resource.uploader:
                award_points(resource.uploader, resource, 'download', 2, unique_per_resource=False, max_per_resource=20)

        file_url = request.build_absolute_uri(version.file.url)
        return Response({
            "success": True,
            "message": "Download link generated successfully.",
            "data": {"download_url": file_url, "file_name": version.file.name},
        })


# @endpoint API view handler
class RatingCreateUpdateView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, resource_id, *args, **kwargs):
        resource = get_object_or_404(Resource, pk=resource_id)
        data = request.data.copy() if hasattr(request.data, 'copy') else dict(request.data)
        data['resource'] = resource.id
        serializer = RatingSerializer(data=data, context={'request': request})
        serializer.is_valid(raise_exception=True)

        score = serializer.validated_data["score"]
        comment = serializer.validated_data.get("comment", "")

        rating, created = Rating.objects.update_or_create(
            resource=resource,
            user=request.user,
            defaults={"score": score, "comment": comment},
        )
        output_serializer = RatingSerializer(rating, context={'request': request})
        return Response(output_serializer.data, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)


# @endpoint API view handler
class ReportCreateView(generics.CreateAPIView):
    queryset = Report.objects.all()
    serializer_class = ReportSerializer
    permission_classes = [permissions.IsAuthenticated]

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        serializer.save(user=request.user)
        return Response(
            {
                "success": True,
                "message": "Report submitted successfully. Admin will review it.",
                "data": serializer.data,
            },
            status=status.HTTP_201_CREATED,
        )