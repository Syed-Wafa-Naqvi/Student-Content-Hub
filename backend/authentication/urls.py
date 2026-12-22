"""Module authentication/urls.py: backend logic for Student Content Hub."""
from django.urls import path
from rest_framework_simplejwt.views import TokenVerifyView

from .views import (
    CustomTokenObtainPairView,
    CustomTokenRefreshView,
    RegisterView,
    LogoutView,
    UserProfileView,
    ChangePasswordView,
    send_otp_view,
    verify_otp_and_register_view,
    register_admin_view,
    list_pending_admins_view,
    approve_admin_view,
    forgot_password_view,
    reset_password_view,
)

urlpatterns = [
    # Login & Token Endpoints
    path("login/", CustomTokenObtainPairView.as_view(), name="login"),
    path("token/", CustomTokenObtainPairView.as_view(), name="token_obtain_pair"),
    path("token/refresh/", CustomTokenRefreshView.as_view(), name="token_refresh"),
    path("token/verify/", TokenVerifyView.as_view(), name="token_verify"),

    # Student OTP Registration Flow
    path("send-otp/", send_otp_view, name="send_otp"),
    path("verify-otp-register/", verify_otp_and_register_view, name="verify_otp_register"),
    path("forgot-password/", forgot_password_view, name="forgot_password"),
    path("reset-password/", reset_password_view, name="reset_password"),

    # Admin Registration & Super Admin Approval
    path("register-admin/", register_admin_view, name="register_admin"),
    path("pending-admins/", list_pending_admins_view, name="list_pending_admins"),
    path("approve-admin/<int:pk>/", approve_admin_view, name="approve_admin"),

    # Backwards compatibility register & Logout
    path("register/", verify_otp_and_register_view, name="register"),
    path("logout/", LogoutView.as_view(), name="logout"),

    # User Profile & Password
    path("profile/", UserProfileView.as_view(), name="profile"),
    path("change-password/", ChangePasswordView.as_view(), name="change_password"),
]