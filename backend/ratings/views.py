"""Module ratings/views.py: backend logic for Student Content Hub."""
from rest_framework import viewsets, permissions, status
from rest_framework.response import Response
from django.shortcuts import get_object_or_404
from .models import Rating
from .serializers import RatingSerializer
from resources.models import Resource


class IsOwnerOrReadOnly(permissions.BasePermission):
    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        return obj.user == request.user or (request.user and request.user.is_staff)


# @endpoint API view handler
class RatingViewSet(viewsets.ModelViewSet):
    queryset = Rating.objects.all().order_by('-created_at')
    serializer_class = RatingSerializer
    permission_classes = [permissions.IsAuthenticatedOrReadOnly, IsOwnerOrReadOnly]

    def get_queryset(self):
        queryset = super().get_queryset()
        resource_id = self.request.query_params.get('resource') or self.kwargs.get('resource_id')
        if resource_id:
            queryset = queryset.filter(resource_id=resource_id)
        return queryset

    def create(self, request, *args, **kwargs):
        resource_id = request.data.get('resource') or self.kwargs.get('resource_id')
        if not resource_id:
            return Response(
                {"success": False, "message": "Resource ID is required."},
                status=status.HTTP_400_BAD_REQUEST
            )
        resource = get_object_or_404(Resource, id=resource_id)

        data = request.data.copy() if hasattr(request.data, 'copy') else dict(request.data)
        data['resource'] = resource.id
        serializer = self.get_serializer(data=data)
        serializer.is_valid(raise_exception=True)

        score = serializer.validated_data.get('score')
        comment = serializer.validated_data.get('comment', '')

        rating, created = Rating.objects.update_or_create(
            resource=resource,
            user=request.user,
            defaults={'score': score, 'comment': comment}
        )

        response_serializer = self.get_serializer(rating)
        status_code = status.HTTP_201_CREATED if created else status.HTTP_200_OK
        return Response({
            "success": True,
            "message": "Rating submitted successfully" if created else "Rating updated successfully",
            "data": response_serializer.data
        }, status=status_code)

    def list(self, request, *args, **kwargs):
        queryset = self.filter_queryset(self.get_queryset())
        serializer = self.get_serializer(queryset, many=True)
        return Response({
            "success": True,
            "message": "Ratings retrieved successfully",
            "data": serializer.data
        }, status=status.HTTP_200_OK)

    def retrieve(self, request, *args, **kwargs):
        instance = self.get_object()
        serializer = self.get_serializer(instance)
        return Response({
            "success": True,
            "message": "Rating retrieved successfully",
            "data": serializer.data
        }, status=status.HTTP_200_OK)

    def destroy(self, request, *args, **kwargs):
        instance = self.get_object()
        self.perform_destroy(instance)
        return Response({
            "success": True,
            "message": "Rating deleted successfully",
            "data": None
        }, status=status.HTTP_200_OK)