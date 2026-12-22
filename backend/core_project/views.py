"""Module core_project/views.py: backend logic for Student Content Hub."""
from django.contrib.auth import get_user_model
from rest_framework import permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView
from resources.models import Course, Resource
from reports.models import Report, ReportStatus
from reports.serializers import ReportSerializer
from core_project.permissions import IsPlatformAdmin

User = get_user_model()


# @endpoint API view handler
class AdminStatsView(APIView):
    permission_classes = [permissions.IsAuthenticated, IsPlatformAdmin]

    def get(self, request, *args, **kwargs):
        total_users = User.objects.count()
        total_resources = Resource.objects.count()
        pending_reports = Report.objects.filter(status=ReportStatus.PENDING).count()
        total_categories = Course.objects.count()

        return Response({
            "total_users": total_users,
            "total_resources": total_resources,
            "pending_reports": pending_reports,
            "total_categories": total_categories,
        }, status=status.HTTP_200_OK)


# @endpoint API view handler
class AdminReportsView(APIView):
    permission_classes = [permissions.IsAuthenticated, IsPlatformAdmin]

    def get(self, request, *args, **kwargs):
        reports = Report.objects.filter(status=ReportStatus.PENDING).order_by('-created_at')
        serializer = ReportSerializer(reports, many=True, context={'request': request})
        return Response({
            "results": serializer.data,
            "data": serializer.data,
            "count": reports.count(),
        }, status=status.HTTP_200_OK)


# @endpoint API view handler
class AdminReportResolveView(APIView):
    permission_classes = [permissions.IsAuthenticated, IsPlatformAdmin]

    def post(self, request, pk, *args, **kwargs):
        try:
            report = Report.objects.get(pk=pk)
            Report.objects.filter(resource=report.resource, status=ReportStatus.PENDING).update(
                status=ReportStatus.RESOLVED,
                is_resolved=True,
            )
            report.refresh_from_db()
            return Response({
                "success": True,
                "message": "Report and all pending reports for this resource marked as resolved.",
                "data": ReportSerializer(report).data
            }, status=status.HTTP_200_OK)
        except Report.DoesNotExist:
            return Response({"detail": "Report not found."}, status=status.HTTP_404_NOT_FOUND)
