"""Module authentication/serializers.py: backend logic for Student Content Hub."""
import re
from django.contrib.auth import get_user_model
from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer

User = get_user_model()


class UserSerializer(serializers.ModelSerializer):
    """
    Serializer for the User model exposing profile details.
    """
    created_at = serializers.DateTimeField(source='date_joined', read_only=True)

    class Meta:
        model = User
        fields = (
            'id',
            'username',
            'email',
            'first_name',
            'last_name',
            'department',
            'semester',
            'student_id',
            'university_id',
            'role',
            'is_approved',
            'is_superuser',
            'is_active',
            'created_at',
            'date_joined',
        )
        read_only_fields = ('id', 'is_active', 'is_approved', 'created_at', 'date_joined')


class UpdateProfileSerializer(serializers.ModelSerializer):
    """
    Allows a student or admin to update their own profile info.
    """
    class Meta:
        model = User
        fields = ('first_name', 'last_name', 'department', 'semester', 'student_id', 'university_id')

    def update(self, instance, validated_data):
        instance.first_name = validated_data.get('first_name', instance.first_name)
        instance.last_name = validated_data.get('last_name', instance.last_name)
        instance.department = validated_data.get('department', instance.department)
        instance.semester = validated_data.get('semester', instance.semester)
        student_id = validated_data.get('student_id', instance.student_id)
        instance.student_id = student_id
        instance.university_id = validated_data.get('university_id', student_id)
        instance.save()
        return instance


class StudentRegisterInitiateSerializer(serializers.Serializer):
    """
    Validates student info before sending OTP.
    Student registers with First Name, Last Name, Department, Student ID, Email, Password.
    No username required from student.
    """
    first_name = serializers.CharField(max_length=50, required=True)
    last_name = serializers.CharField(max_length=50, required=True)
    department = serializers.CharField(max_length=100, required=True)
    semester = serializers.CharField(max_length=50, required=False, default='Semester 1')
    student_id = serializers.CharField(max_length=50, required=True)
    email = serializers.EmailField(required=True)
    password = serializers.CharField(write_only=True, required=True, min_length=8)

    def validate_email(self, value):
        normalized = value.strip().lower()
        if User.objects.filter(email__iexact=normalized).exists():
            raise serializers.ValidationError("An account with this email already exists.")
        return normalized

    def validate_password(self, value):
        if len(value) < 8:
            raise serializers.ValidationError("Password must be at least 8 characters long.")
        if not re.search(r'[A-Za-z]', value) or not re.search(r'[0-9]', value):
            raise serializers.ValidationError("Password must contain both letters and numbers.")
        return value


class VerifyOTPAndRegisterSerializer(serializers.Serializer):
    """
    Validates OTP and creates student user account.
    """
    email = serializers.EmailField(required=True)
    otp = serializers.CharField(max_length=6, required=False)
    otp_code = serializers.CharField(max_length=6, required=False)
    first_name = serializers.CharField(max_length=50, required=True)
    last_name = serializers.CharField(max_length=50, required=True)
    department = serializers.CharField(max_length=100, required=True)
    semester = serializers.CharField(max_length=50, required=False, default='Semester 1')
    student_id = serializers.CharField(max_length=50, required=True)
    password = serializers.CharField(write_only=True, required=True, min_length=8)

    def validate_email(self, value):
        normalized = value.strip().lower()
        if User.objects.filter(email__iexact=normalized).exists():
            raise serializers.ValidationError("An account with this email already exists.")
        return normalized

    def validate_password(self, value):
        if len(value) < 8:
            raise serializers.ValidationError("Password must be at least 8 characters long.")
        if not re.search(r'[A-Za-z]', value) or not re.search(r'[0-9]', value):
            raise serializers.ValidationError("Password must contain both letters and numbers.")
        return value

    def validate(self, attrs):
        code = attrs.get('otp') or attrs.get('otp_code')
        if not code or not str(code).strip():
            raise serializers.ValidationError({"otp": ["OTP verification code is required."]})
        attrs['otp'] = str(code).strip()
        return attrs


class AdminRegisterSerializer(serializers.Serializer):
    """
    Admin registration request.
    Takes First name, Last name, Email, Password.
    Created with is_active=False and is_approved=False until approved by super admin.
    """
    first_name = serializers.CharField(max_length=50, required=True)
    last_name = serializers.CharField(max_length=50, required=True)
    email = serializers.EmailField(required=True)
    password = serializers.CharField(write_only=True, required=True, min_length=8)

    def validate_email(self, value):
        normalized = value.strip().lower()
        if User.objects.filter(email__iexact=normalized).exists():
            raise serializers.ValidationError("An account with this email already exists.")
        return normalized

    def validate_password(self, value):
        if len(value) < 8:
            raise serializers.ValidationError("Password must be at least 8 characters long.")
        if not re.search(r'[A-Za-z]', value) or not re.search(r'[0-9]', value):
            raise serializers.ValidationError("Password must contain both letters and numbers.")
        return value


class CustomTokenObtainPairSerializer(TokenObtainPairSerializer):
    """
    Custom JWT token obtain serializer to include custom user claims.
    """
    @classmethod
    def get_token(cls, user):
        token = super().get_token(user)
        token['username'] = user.username
        token['email'] = user.email
        token['role'] = getattr(user, 'role', 'student')
        token['is_approved'] = getattr(user, 'is_approved', True)
        return token

    def validate(self, attrs):
        data = super().validate(attrs)
        data['user'] = UserSerializer(self.user).data
        return data


class LogoutSerializer(serializers.Serializer):
    refresh = serializers.CharField(required=True)


class ChangePasswordSerializer(serializers.Serializer):
    old_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True)

    def validate_old_password(self, value):
        user = self.context["request"].user
        if not user.check_password(value):
            raise serializers.ValidationError("Old password is incorrect.")
        return value

    def validate_new_password(self, value):
        from django.contrib.auth.password_validation import validate_password
        validate_password(value, self.context["request"].user)
        return value


class LoginSerializer(serializers.Serializer):
    username = serializers.CharField(required=False, allow_blank=True, default='')
    email = serializers.CharField(required=False, allow_blank=True, default='')
    password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        identifier = attrs.get('username') or attrs.get('email')
        if not identifier:
            raise serializers.ValidationError({"email": "Username or email is required."})
        attrs['email'] = identifier
        attrs['username'] = identifier
        return attrs


# Backwards compatibility
RegisterSerializer = StudentRegisterInitiateSerializer
