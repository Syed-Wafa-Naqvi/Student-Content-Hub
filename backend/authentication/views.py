"""Module authentication/views.py: backend logic for Student Content Hub."""
import logging
import random
from django.conf import settings
from django.contrib.auth import authenticate, get_user_model
from django.core.mail import send_mail
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny, IsAuthenticated, IsAdminUser
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.exceptions import InvalidToken, TokenError
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.views import TokenObtainPairView, TokenRefreshView
from core_project.permissions import is_platform_admin

from .models import OTPVerification
from .serializers import (
    AdminRegisterSerializer,
    ChangePasswordSerializer,
    CustomTokenObtainPairSerializer,
    LoginSerializer,
    StudentRegisterInitiateSerializer,
    UpdateProfileSerializer,
    UserSerializer,
    VerifyOTPAndRegisterSerializer,
)

logger = logging.getLogger(__name__)
User = get_user_model()


def get_first_error_message(errors, default="Validation error."):
    if isinstance(errors, dict):
        for field, errs in errors.items():
            if isinstance(errs, list) and errs:
                return str(errs[0])
            elif isinstance(errs, str) and errs:
                return errs
    elif isinstance(errors, list) and errors:
        return str(errors[0])
    return default


def format_response(success=True, message="", data=None, errors=None, status_code=status.HTTP_200_OK):
    if not success and errors:
        specific_msg = get_first_error_message(errors, None)
        if specific_msg and (not message or message in (
            "Validation error in registration details.",
            "Validation error in admin registration details.",
            "Validation failed.",
            "Validation error.",
            "Invalid login credentials provided.",
        )):
            message = specific_msg

    response_payload = {
        "success": success,
        "message": message,
    }
    if data is not None:
        response_payload["data"] = data
        if isinstance(data, dict):
            for k, v in data.items():
                if k not in response_payload:
                    response_payload[k] = v
    if errors is not None:
        response_payload["errors"] = errors
    return Response(response_payload, status=status_code)


class CustomTokenObtainPairView(TokenObtainPairView):
    """
    Login view returning JWT access and refresh tokens.
    Rejects unapproved admin accounts.
    """
    serializer_class = CustomTokenObtainPairSerializer

    def post(self, request, *args, **kwargs):
        serializer = LoginSerializer(data=request.data)
        if not serializer.is_valid():
            return format_response(
                success=False,
                message="Invalid login credentials provided.",
                errors=serializer.errors,
                status_code=status.HTTP_400_BAD_REQUEST
            )

        identifier = serializer.validated_data.get("email")
        password = serializer.validated_data.get("password")

        user = authenticate(request, email=identifier, password=password)
        if user is None:
            user = authenticate(request, username=identifier, password=password)
        if user is None:
            user_by_name = User.objects.filter(models_q(identifier)).first()
            if user_by_name and user_by_name.check_password(password):
                user = user_by_name

        if user is None:
            return format_response(
                success=False,
                message="Invalid email or password.",
                errors={"non_field_errors": ["Invalid credentials."]},
                status_code=status.HTTP_401_UNAUTHORIZED
            )

        # Check if Admin account is approved
        if user.role == User.Role.ADMIN and not user.is_approved:
            return format_response(
                success=False,
                message="Your admin account is pending approval by the super administrator.",
                errors={"non_field_errors": ["Admin approval required."]},
                status_code=status.HTTP_403_FORBIDDEN
            )

        if not user.is_active:
            return format_response(
                success=False,
                message="This user account is inactive or disabled.",
                errors={"non_field_errors": ["Account is disabled."]},
                status_code=status.HTTP_403_FORBIDDEN
            )

        refresh = RefreshToken.for_user(user)
        user_serializer = UserSerializer(user)

        data = {
            "refresh": str(refresh),
            "access": str(refresh.access_token),
            "user": user_serializer.data,
        }

        return format_response(
            success=True,
            message="Login successful.",
            data=data,
            status_code=status.HTTP_200_OK
        )


def models_q(identifier):
    from django.db.models import Q
    return Q(email__iexact=identifier) | Q(username__iexact=identifier)


class CustomTokenRefreshView(TokenRefreshView):
    def post(self, request, *args, **kwargs):
        try:
            response = super().post(request, *args, **kwargs)
        except (TokenError, InvalidToken) as exc:
            return format_response(
                success=False,
                message="Token refresh failed or token is expired/invalid.",
                errors={"detail": str(exc)},
                status_code=status.HTTP_401_UNAUTHORIZED,
            )
        if response.status_code == status.HTTP_200_OK:
            return format_response(
                success=True,
                message="Token refreshed successfully.",
                data=response.data,
                status_code=status.HTTP_200_OK
            )
        return format_response(
            success=False,
            message="Token refresh failed or token is expired/invalid.",
            errors=response.data,
            status_code=response.status_code
        )


# -------------------------------------------------------------
# Student OTP Registration Flow
# -------------------------------------------------------------
# @endpoint API view handler
@api_view(["POST"])
@permission_classes([AllowAny])
def send_otp_view(request):
    """
    Step 1 of Student Registration:
    Validates student information and emails a 6-digit OTP code.
    """
    serializer = StudentRegisterInitiateSerializer(data=request.data)
    if not serializer.is_valid():
        return format_response(
            success=False,
            message="Validation error in registration details.",
            errors=serializer.errors,
            status_code=status.HTTP_400_BAD_REQUEST
        )

    email = serializer.validated_data["email"].strip().lower()
    first_name = serializer.validated_data["first_name"].strip()

    # Generate 6-digit OTP
    otp_code = f"{random.randint(100000, 999999)}"

    # Invalidate previous unverified OTPs for this email
    OTPVerification.objects.filter(email=email, is_verified=False).delete()
    OTPVerification.objects.create(email=email, otp=otp_code)

    # Send Email via SMTP
    subject = "Verification Code - Student Notes Vault"
    message = (
        f"Hello {first_name},\n\n"
        f"Your 6-digit verification code is: {otp_code}\n\n"
        f"This code will expire in 1 minute. Please enter it in the app to complete your registration.\n\n"
        f"If you did not request this, please ignore this email.\n\n"
        f"Best regards,\nStudent Notes Vault Team"
    )

    email_sent = False
    try:
        send_mail(
            subject,
            message,
            settings.DEFAULT_FROM_EMAIL,
            [email],
            fail_silently=False,
        )
        email_sent = True
        logger.info(f"Verification OTP sent to {email}")
    except Exception as e:
        logger.warning(f"SMTP error sending OTP to {email}: {e}. OTP for testing: {otp_code}")

    data = {
        "email": email,
        "email_sent": email_sent,
    }
    if settings.DEBUG:
        data["dev_otp"] = otp_code

    return format_response(
        success=True,
        message=f"Verification code sent to {email}.",
        data=data,
        status_code=status.HTTP_200_OK
    )


# @endpoint API view handler
@api_view(["POST"])
@permission_classes([AllowAny])
def verify_otp_and_register_view(request):
    """
    Step 2 of Student Registration:
    Verifies the 6-digit OTP and creates the Student account.
    Validates strictly with VerifyOTPAndRegisterSerializer.
    """
    serializer = VerifyOTPAndRegisterSerializer(data=request.data)
    if not serializer.is_valid():
        return format_response(
            success=False,
            message="Validation error in registration details.",
            errors=serializer.errors,
            status_code=status.HTTP_400_BAD_REQUEST
        )

    validated = serializer.validated_data
    email = validated["email"].strip().lower()
    otp_str = validated["otp"].strip()
    first_name = validated["first_name"].strip()
    last_name = validated["last_name"].strip()
    department = validated.get("department", "Computer Science").strip()
    semester = validated.get("semester", "Semester 1").strip()
    student_id = validated["student_id"].strip()
    password = validated["password"]

    # Unconditional OTP Verification & Brute-force protection
    otp_record = OTPVerification.objects.filter(email=email, is_verified=False).order_by("-created_at").first()

    if not otp_record:
        return format_response(
            success=False,
            message="No active verification code found for this email. Please request a new code.",
            errors={"otp": ["Code not found or already verified."]},
            status_code=status.HTTP_400_BAD_REQUEST
        )

    if otp_record.is_expired():
        return format_response(
            success=False,
            message="Verification code has expired. Please request a new code.",
            errors={"otp": ["Code expired."]},
            status_code=status.HTTP_400_BAD_REQUEST
        )

    if otp_record.attempts >= 5:
        otp_record.delete()
        return format_response(
            success=False,
            message="Too many incorrect attempts. This verification code has been invalidated. Please request a new one.",
            errors={"otp": ["Maximum attempts exceeded."]},
            status_code=status.HTTP_400_BAD_REQUEST
        )

    if otp_record.otp != otp_str:
        otp_record.attempts += 1
        otp_record.save(update_fields=["attempts"])
        remaining = 5 - otp_record.attempts
        return format_response(
            success=False,
            message=f"Incorrect verification code. {remaining} attempt(s) remaining.",
            errors={"otp": ["Incorrect code."]},
            status_code=status.HTTP_400_BAD_REQUEST
        )

    # Mark OTP as verified
    otp_record.is_verified = True
    otp_record.save()

    # Generate a unique username automatically from email
    base_username = email.split('@')[0]
    username = base_username
    counter = 1
    while User.objects.filter(username=username).exists():
        username = f"{base_username}{counter}"
        counter += 1

    # Create active Student User
    user = User.objects.create_user(
        username=username,
        email=email,
        password=password,
        first_name=first_name,
        last_name=last_name,
        department=department,
        semester=semester,
        student_id=student_id,
        university_id=student_id,
        role=User.Role.STUDENT,
        is_active=True,
        is_approved=True,
    )

    refresh = RefreshToken.for_user(user)
    user_serializer = UserSerializer(user)

    data = {
        "refresh": str(refresh),
        "access": str(refresh.access_token),
        "tokens": {
            "access": str(refresh.access_token),
            "refresh": str(refresh),
        },
        "user": user_serializer.data,
    }

    return format_response(
        success=True,
        message="Student account verified and registered successfully!",
        data=data,
        status_code=status.HTTP_201_CREATED
    )


# Backwards compatibility
RegisterView = verify_otp_and_register_view
register_view = verify_otp_and_register_view


# -------------------------------------------------------------
# Admin Registration & Approval Flow
# -------------------------------------------------------------
# @endpoint API view handler
@api_view(["POST"])
@permission_classes([AllowAny])
def register_admin_view(request):
    """
    Registers an Admin in pending state (is_active=False, is_approved=False).
    Sends an approval email notification to super admin (37249@iqraisb.edu.pk).
    """
    serializer = AdminRegisterSerializer(data=request.data)
    if not serializer.is_valid():
        return format_response(
            success=False,
            message="Validation error in admin registration details.",
            errors=serializer.errors,
            status_code=status.HTTP_400_BAD_REQUEST
        )

    first_name = serializer.validated_data["first_name"].strip()
    last_name = serializer.validated_data["last_name"].strip()
    email = serializer.validated_data["email"].strip().lower()
    password = serializer.validated_data["password"]

    base_username = f"admin_{email.split('@')[0]}"
    username = base_username
    counter = 1
    while User.objects.filter(username=username).exists():
        username = f"{base_username}{counter}"
        counter += 1

    user = User.objects.create_user(
        username=username,
        email=email,
        password=password,
        first_name=first_name,
        last_name=last_name,
        role=User.Role.ADMIN,
        is_active=False,
        is_approved=False,
    )

    # Notify Super Admin via SMTP
    admin_notification_email = getattr(settings, 'ADMIN_NOTIFICATION_EMAIL', '37249@iqraisb.edu.pk')
    subject = "New Admin Registration Request - Action Required"
    message = (
        f"Hello Super Administrator,\n\n"
        f"A new user has requested Admin privileges on the Student Vault Portal:\n\n"
        f"Name: {first_name} {last_name}\n"
        f"Email: {email}\n"
        f"Username: {username}\n\n"
        f"Please log in to the Admin Hub to review and approve or reject this request.\n\n"
        f"Student Vault Portal"
    )

    try:
        send_mail(
            subject,
            message,
            settings.DEFAULT_FROM_EMAIL,
            [admin_notification_email],
            fail_silently=False,
        )
        logger.info(f"Admin request notification sent to {admin_notification_email}")
    except Exception as e:
        logger.warning(f"Failed to send admin notification email: {e}")

    return format_response(
        success=True,
        message="Your admin account request has been submitted. You will be able to log in once an existing super admin approves your account.",
        data={"id": user.id, "email": email, "username": username, "status": "pending_approval"},
        status_code=status.HTTP_201_CREATED
    )


# -------------------------------------------------------------
# Admin Management of Pending Requests
# -------------------------------------------------------------
# @endpoint API view handler
@api_view(["GET"])
@permission_classes([IsAuthenticated])
def list_pending_admins_view(request):
    """
    Only approved admins can view pending admin requests.
    """
    if not is_platform_admin(request.user):
        return format_response(
            success=False,
            message="Only administrators can view admin registration requests.",
            status_code=status.HTTP_403_FORBIDDEN
        )

    pending_admins = User.objects.filter(role=User.Role.ADMIN, is_approved=False).order_by("-date_joined")
    serializer = UserSerializer(pending_admins, many=True)

    return format_response(
        success=True,
        message="Pending admin requests retrieved successfully.",
        data=serializer.data,
        status_code=status.HTTP_200_OK
    )


# @endpoint API view handler
@api_view(["POST"])
@permission_classes([IsAuthenticated])
def approve_admin_view(request, pk):
    """
    Approves or rejects a pending admin account.
    """
    if not is_platform_admin(request.user):
        return format_response(
            success=False,
            message="Only administrators can approve admin registration requests.",
            status_code=status.HTTP_403_FORBIDDEN
        )

    target_user = User.objects.filter(pk=pk, role=User.Role.ADMIN).first()
    if not target_user:
        return format_response(
            success=False,
            message="Admin user request not found.",
            status_code=status.HTTP_404_NOT_FOUND
        )

    action = request.data.get("action", "approve")

    if action == "approve":
        target_user.is_approved = True
        target_user.is_active = True
        target_user.save()

        try:
            from resources.services import create_notification
            create_notification(
                target_user,
                'admin_approved',
                'Your admin account request has been approved.',
            )
        except Exception:
            pass

        # Send confirmation email to approved admin
        subject = "Admin Account Approved - Student Vault Portal"
        message = (
            f"Hello {target_user.first_name},\n\n"
            f"Your admin account request for Student Vault Portal has been approved by the super administrator.\n\n"
            f"You can now sign in using your email ({target_user.email}) and password.\n\n"
            f"Best regards,\nStudent Vault Portal Team"
        )
        try:
            send_mail(
                subject,
                message,
                settings.DEFAULT_FROM_EMAIL,
                [target_user.email],
                fail_silently=True,
            )
        except Exception:
            pass

        return format_response(
            success=True,
            message=f"Admin account for {target_user.email} has been approved successfully.",
            data=UserSerializer(target_user).data,
            status_code=status.HTTP_200_OK
        )

    elif action == "reject":
        if target_user.is_approved or target_user.is_superuser:
            return format_response(
                success=False,
                message="Cannot reject an already-approved administrator or superuser.",
                status_code=status.HTTP_400_BAD_REQUEST
            )
        user_email = target_user.email
        target_user.delete()
        return format_response(
            success=True,
            message=f"Admin request for {user_email} was rejected and removed.",
            status_code=status.HTTP_200_OK
        )

    return format_response(
        success=False,
        message="Invalid action. Use 'approve' or 'reject'.",
        status_code=status.HTTP_400_BAD_REQUEST
    )


# -------------------------------------------------------------
# User Profile View (View & Edit)
# -------------------------------------------------------------
# @endpoint API view handler
class UserProfileView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request, *args, **kwargs):
        serializer = UserSerializer(request.user)
        return format_response(
            success=True,
            message="User profile fetched successfully.",
            data=serializer.data,
            status_code=status.HTTP_200_OK
        )

    def put(self, request, *args, **kwargs):
        return self.patch(request, *args, **kwargs)

    def patch(self, request, *args, **kwargs):
        serializer = UpdateProfileSerializer(request.user, data=request.data, partial=True)
        if serializer.is_valid():
            user = serializer.save()
            return format_response(
                success=True,
                message="Profile updated successfully.",
                data=UserSerializer(user).data,
                status_code=status.HTTP_200_OK
            )
        return format_response(
            success=False,
            message="Failed to update profile.",
            errors=serializer.errors,
            status_code=status.HTTP_400_BAD_REQUEST
        )


# @endpoint API view handler
@api_view(["POST"])
@permission_classes([IsAuthenticated])
def logout_view(request):
    try:
        refresh_token = request.data.get("refresh")
        if not refresh_token:
            return format_response(
                success=False,
                message="Refresh token is required for logout.",
                errors={"refresh": ["This field is required."]},
                status_code=status.HTTP_400_BAD_REQUEST
            )

        token = RefreshToken(refresh_token)
        token.blacklist()

        return format_response(
            success=True,
            message="Successfully logged out.",
            status_code=status.HTTP_200_OK
        )
    except Exception as e:
        return format_response(
            success=False,
            message="Invalid or expired token.",
            errors={"detail": str(e)},
            status_code=status.HTTP_400_BAD_REQUEST
        )


# @endpoint API view handler
class LogoutView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request, *args, **kwargs):
        return logout_view(request._request if hasattr(request, '_request') else request)


# @endpoint API view handler
@api_view(["POST"])
@permission_classes([IsAuthenticated])
def change_password_view(request):
    serializer = ChangePasswordSerializer(data=request.data, context={"request": request})
    if serializer.is_valid():
        user = request.user
        user.set_password(serializer.validated_data["new_password"])
        user.save()
        return format_response(
            success=True,
            message="Password updated successfully.",
            status_code=status.HTTP_200_OK
        )

    return format_response(
        success=False,
        message="Password update validation failed.",
        errors=serializer.errors,
        status_code=status.HTTP_400_BAD_REQUEST
    )


# @endpoint API view handler
class ChangePasswordView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request, *args, **kwargs):
        return change_password_view(request._request if hasattr(request, '_request') else request)


# @endpoint API view handler
@api_view(["POST"])
@permission_classes([AllowAny])
def forgot_password_view(request):
    """Send a password-reset OTP to an existing user's email."""
    email = (request.data.get("email") or "").strip().lower()
    if not email:
        return format_response(success=False, message="Email is required.", status_code=status.HTTP_400_BAD_REQUEST)

    generic_msg = "If that email is registered, a password reset code has been sent."
    user = User.objects.filter(email__iexact=email).first()
    if not user:
        return format_response(success=True, message=generic_msg, status_code=status.HTTP_200_OK)

    import random
    otp_code = f"{random.randint(100000, 999999)}"
    OTPVerification.objects.filter(email=email, is_verified=False).delete()
    OTPVerification.objects.create(email=email, otp=otp_code)

    subject = "Password Reset Code - Student Notes Vault"
    message = (
        f"Hello {user.first_name or user.username},\n\n"
        f"Your 6-digit password reset code is: {otp_code}\n\n"
        f"This code will expire in 1 minute.\n\n"
        f"If you did not request this, please ignore this email.\n\n"
        f"Best regards,\nStudent Notes Vault Team"
    )
    try:
        send_mail(
            subject,
            message,
            settings.DEFAULT_FROM_EMAIL,
            [email],
            fail_silently=False,
        )
        logger.info("Password reset OTP sent to %s", email)
    except Exception as e:
        logger.warning("SMTP error sending password reset OTP to %s: %s", email, e)

    payload = {"success": True, "message": generic_msg}
    if settings.DEBUG:
        payload["debug_otp"] = otp_code
    return Response(payload, status=status.HTTP_200_OK)


# @endpoint API view handler
@api_view(["POST"])
@permission_classes([AllowAny])
def reset_password_view(request):
    """Verify OTP, validate new password, reset it, and blacklist outstanding refresh tokens."""
    from django.contrib.auth.password_validation import validate_password
    from django.core.exceptions import ValidationError as DjangoValidationError
    from rest_framework_simplejwt.token_blacklist.models import BlacklistedToken, OutstandingToken

    email = (request.data.get("email") or "").strip().lower()
    otp = (request.data.get("otp") or "").strip()
    new_password = request.data.get("new_password") or ""

    if not email or not otp or not new_password:
        return format_response(
            success=False,
            message="Email, OTP, and new password are required.",
            status_code=status.HTTP_400_BAD_REQUEST,
        )

    user = User.objects.filter(email__iexact=email).first()
    otp_record = OTPVerification.objects.filter(email=email, is_verified=False).order_by("-created_at").first()
    if not user or not otp_record:
        return format_response(success=False, message="Invalid or expired OTP.", status_code=status.HTTP_400_BAD_REQUEST)

    if otp_record.is_expired():
        return format_response(success=False, message="Invalid or expired OTP.", status_code=status.HTTP_400_BAD_REQUEST)

    if otp_record.attempts >= 5:
        return format_response(
            success=False,
            message="Too many incorrect attempts. Please request a new code.",
            status_code=status.HTTP_400_BAD_REQUEST,
        )

    if otp_record.otp != otp:
        otp_record.attempts += 1
        otp_record.save(update_fields=["attempts"])
        return format_response(success=False, message="Invalid or expired OTP.", status_code=status.HTTP_400_BAD_REQUEST)

    try:
        validate_password(new_password, user)
    except DjangoValidationError as e:
        return format_response(
            success=False,
            message="Password validation failed.",
            errors={"new_password": list(e.messages)},
            status_code=status.HTTP_400_BAD_REQUEST,
        )

    user.set_password(new_password)
    user.save()
    otp_record.is_verified = True
    otp_record.save(update_fields=["is_verified"])

    for token in OutstandingToken.objects.filter(user=user):
        BlacklistedToken.objects.get_or_create(token=token)

    return format_response(success=True, message="Password has been reset successfully.", status_code=status.HTTP_200_OK)