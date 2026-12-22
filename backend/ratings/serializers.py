"""Module ratings/serializers.py: backend logic for Student Content Hub."""
from rest_framework import serializers
from .models import Rating


class RatingSerializer(serializers.ModelSerializer):
    user = serializers.PrimaryKeyRelatedField(read_only=True)
    user_id = serializers.PrimaryKeyRelatedField(source='user', read_only=True)
    user_name = serializers.CharField(source='user.username', read_only=True)
    username = serializers.CharField(source='user.username', read_only=True)
    score = serializers.IntegerField(required=True)

    class Meta:
        model = Rating
        fields = [
            'id',
            'resource',
            'user',
            'user_id',
            'user_name',
            'username',
            'score',
            'comment',
            'created_at',
            'updated_at',
        ]
        read_only_fields = ['id', 'user', 'user_id', 'user_name', 'username', 'created_at', 'updated_at']

    def to_internal_value(self, data):
        # Support both 'rating' and 'score' keys from frontend
        data_copy = data.copy() if hasattr(data, 'copy') else dict(data)
        if 'rating' in data_copy and 'score' not in data_copy:
            data_copy['score'] = data_copy['rating']
        return super().to_internal_value(data_copy)

    def validate_score(self, value):
        if value is None or not (1 <= value <= 5):
            raise serializers.ValidationError(
                'Rating score must be an integer between 1 and 5.'
            )
        return value

    def create(self, validated_data):
        request = self.context.get('request')
        user = request.user if request and request.user.is_authenticated else None
        resource = validated_data.get('resource')

        rating, _ = Rating.objects.update_or_create(
            resource=resource,
            user=user,
            defaults={
                'score': validated_data.get('score'),
                'comment': validated_data.get('comment', '')
            }
        )
        return rating