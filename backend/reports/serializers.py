"""Module reports/serializers.py: backend logic for Student Content Hub."""
from rest_framework import serializers
from .models import Report


class ReportSerializer(serializers.ModelSerializer):
    reporter_username = serializers.CharField(source='user.username', read_only=True)
    user_id = serializers.PrimaryKeyRelatedField(source='user', read_only=True)
    reporter = serializers.PrimaryKeyRelatedField(source='user', read_only=True)
    resource_title = serializers.CharField(source='resource.title', read_only=True)

    class Meta:
        model = Report
        fields = [
            'id',
            'user',
            'user_id',
            'reporter',
            'reporter_username',
            'resource',
            'resource_title',
            'reason',
            'description',
            'details',
            'status',
            'is_resolved',
            'created_at',
            'updated_at',
        ]
        read_only_fields = ['id', 'user', 'user_id', 'reporter', 'status', 'is_resolved', 'created_at', 'updated_at']

    def create(self, validated_data):
        request = self.context.get('request')
        if request and hasattr(request, 'user') and request.user.is_authenticated:
            validated_data['user'] = request.user
        return super().create(validated_data)

    def update(self, instance, validated_data):
        validated_data.pop('resource', None)
        return super().update(instance, validated_data)