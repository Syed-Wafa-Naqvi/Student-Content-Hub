"""Module reports/views.py: backend logic for Student Content Hub."""
from rest_framework import generics, permissions, status, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response
from django_filters.rest_framework import DjangoFilterBackend
from .models import Report, ReportStatus
from .serializers import ReportSerializer
from core_project.permissions import IsPlatformAdmin, is_platform_admin


class IsAdminOrOwner(permissions.BasePermission):
    def has_object_permission(self, request, view, obj):
        if is_platform_admin(request.user):
            return True
        return obj.user == request.user


# @endpoint API view handler
class ReportViewSet(viewsets.ModelViewSet):
    queryset = Report.objects.all().order_by('-created_at')
    serializer_class = ReportSerializer
    permission_classes = [permissions.IsAuthenticated, IsAdminOrOwner]
    filter_backends = [DjangoFilterBackend]
    filterset_fields = ['reason', 'resource', 'status', 'is_resolved']

    def get_queryset(self):
        user = self.request.user
        if is_platform_admin(user):
            return Report.objects.all().order_by('-created_at')
        return Report.objects.filter(user=user).order_by('-created_at')

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        if serializer.is_valid():
            resource = serializer.validated_data.get('resource')
            if resource and resource.uploader == request.user:
                return Response(
                    {"success": False, "message": "You cannot report your own resource."},
                    status=status.HTTP_403_FORBIDDEN,
                )
            if resource and Report.objects.filter(
                resource=resource, user=request.user, status=ReportStatus.PENDING
            ).exists():
                return Response(
                    {"success": False, "message": "You already have a pending report for this resource."},
                    status=status.HTTP_409_CONFLICT,
                )
            self.perform_create(serializer)
            return Response(
                {
                    "success": True,
                    "message": "Report submitted successfully.",
                    "data": serializer.data
                },
                status=status.HTTP_201_CREATED
            )
        return Response(
            {
                "success": False,
                "message": "Validation failed.",
                "errors": serializer.errors
            },
            status=status.HTTP_400_BAD_REQUEST
        )

    def update(self, request, *args, **kwargs):
        instance = self.get_object()
        if instance.status != ReportStatus.PENDING:
            return Response(
                {"success": False, "message": "Cannot edit a report that is no longer pending."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        return super().update(request, *args, **kwargs)

    @action(detail=True, methods=['post'], permission_classes=[permissions.IsAuthenticated, IsPlatformAdmin])
    def resolve(self, request, pk=None):
        report = self.get_object()
        Report.objects.filter(resource=report.resource, status=ReportStatus.PENDING).update(
            status=ReportStatus.RESOLVED,
            is_resolved=True,
        )
        report.refresh_from_db()
        return Response({
            "success": True,
            "message": "Report and all pending reports for this resource marked as resolved.",
            "data": self.get_serializer(report).data
        })

    @action(detail=True, methods=['post'], permission_classes=[permissions.IsAuthenticated, IsPlatformAdmin])
    def dismiss(self, request, pk=None):
        report = self.get_object()
        report.is_resolved = True
        report.status = ReportStatus.DISMISSED
        report.save()
        return Response({
            "success": True,
            "message": "Report dismissed.",
            "data": self.get_serializer(report).data
        })

    @action(detail=True, methods=['post'], url_path='ask-owner-to-fix', permission_classes=[permissions.IsAuthenticated, IsPlatformAdmin])
    def ask_owner_to_fix(self, request, pk=None):
        from resources.services import create_notification

        report = self.get_object()
        note = (request.data.get('admin_note') or request.data.get('admin_notes') or 'Owner asked to fix reported issue.').strip()
        Report.objects.filter(resource=report.resource, status=ReportStatus.PENDING).update(
            status=ReportStatus.REVIEWED,
            is_resolved=True,
            admin_notes=note,
        )
        report.refresh_from_db()
        create_notification(
            report.resource.uploader,
            'moderation_fix',
            f"Admin requested a fix on '{report.resource.title}': {note}",
            link_type='resource',
            link_id=report.resource_id,
        )
        return Response({
            "success": True,
            "message": "Report marked as reviewed with owner fix note.",
            "data": self.get_serializer(report).data
        })


# @endpoint API view handler
class ReportListCreateView(generics.ListCreateAPIView):
    queryset = Report.objects.all().order_by('-created_at')
    serializer_class = ReportSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [DjangoFilterBackend]
    filterset_fields = ['reason', 'resource']

    def get_queryset(self):
        user = self.request.user
        if is_platform_admin(user):
            return Report.objects.all().order_by('-created_at')
        return Report.objects.filter(user=user).order_by('-created_at')

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        if serializer.is_valid():
            resource = serializer.validated_data.get('resource')
            if resource and resource.uploader == request.user:
                return Response(
                    {"success": False, "message": "You cannot report your own resource."},
                    status=status.HTTP_403_FORBIDDEN,
                )
            if resource and Report.objects.filter(
                resource=resource, user=request.user, status=ReportStatus.PENDING
            ).exists():
                return Response(
                    {"success": False, "message": "You already have a pending report for this resource."},
                    status=status.HTTP_409_CONFLICT,
                )
            self.perform_create(serializer)
            return Response(
                {
                    "success": True,
                    "message": "Report submitted successfully.",
                    "data": serializer.data
                },
                status=status.HTTP_201_CREATED
            )
        return Response(
            {
                "success": False,
                "message": "Validation failed.",
                "errors": serializer.errors
            },
            status=status.HTTP_400_BAD_REQUEST
        )


# @endpoint API view handler
class ReportDetailView(generics.RetrieveUpdateDestroyAPIView):
    queryset = Report.objects.all()
    serializer_class = ReportSerializer
    permission_classes = [permissions.IsAuthenticated, IsAdminOrOwner]

    def retrieve(self, request, *args, **kwargs):
        instance = self.get_object()
        serializer = self.get_serializer(instance)
        return Response(
            {
                "success": True,
                "message": "Report retrieved successfully.",
                "data": serializer.data
            },
            status=status.HTTP_200_OK
        )

    def update(self, request, *args, **kwargs):
        partial = kwargs.pop('partial', False)
        instance = self.get_object()
        serializer = self.get_serializer(instance, data=request.data, partial=partial)
        if serializer.is_valid():
            self.perform_update(serializer)
            return Response(
                {
                    "success": True,
                    "message": "Report updated successfully.",
                    "data": serializer.data
                },
                status=status.HTTP_200_OK
            )
        return Response(
            {
                "success": False,
                "message": "Validation failed.",
                "errors": serializer.errors
            },
            status=status.HTTP_400_BAD_REQUEST
        )

    def destroy(self, request, *args, **kwargs):
        instance = self.get_object()
        self.perform_destroy(instance)
        return Response(
            {
                "success": True,
                "message": "Report deleted successfully.",
                "data": None
            },
            status=status.HTTP_200_OK
        )