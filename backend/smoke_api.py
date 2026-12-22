"""Module smoke_api.py: backend logic for Student Content Hub."""
import os
import time
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'core_project.settings')
django.setup()

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import Client
from django.test.utils import setup_test_environment, setup_databases, teardown_databases
from django.contrib.auth import get_user_model
from authentication.models import OTPVerification
from resources.models import Course, Resource

User = get_user_model()

setup_test_environment()
_old_db_config = setup_databases(verbosity=0, interactive=False)

try:
    client = Client()

    unique_id = int(time.time())
    test_email = f"user_{unique_id}@university.edu"

    print(f"1. Testing Student OTP & Registration ({test_email})...")
    otp_res = client.post('/api/auth/send-otp/', {
        'email': test_email,
        'password': 'StrongPassword123!',
        'first_name': 'Test',
        'last_name': 'Student',
        'department': 'Computer Science',
        'semester': 'Semester 1',
        'student_id': f'STU{unique_id % 10000}',
    }, content_type='application/json')
    assert otp_res.status_code == 200, otp_res.content
    otp_rec = OTPVerification.objects.filter(email=test_email, is_verified=False).order_by('-created_at').first()
    assert otp_rec is not None

    reg_res = client.post('/api/auth/verify-otp-register/', {
        'email': test_email,
        'otp': otp_rec.otp,
        'password': 'StrongPassword123!',
        'first_name': 'Test',
        'last_name': 'Student',
        'department': 'Computer Science',
        'semester': 'Semester 1',
        'student_id': f'STU{unique_id % 10000}',
    }, content_type='application/json')
    print("Register status:", reg_res.status_code, reg_res.json().get('message'))
    assert reg_res.status_code == 201, reg_res.content

    print(f"2. Testing Login ({test_email})...")
    login_res = client.post('/api/auth/login/', {
        'email': test_email,
        'password': 'StrongPassword123!',
    }, content_type='application/json')
    login_data = login_res.json()
    print("Login status:", login_res.status_code, login_data.get('message'))
    assert login_res.status_code == 200
    access_token = login_data.get('access') or login_data.get('data', {}).get('access')
    assert access_token is not None

    auth_headers = {'HTTP_AUTHORIZATION': f'Bearer {access_token}'}

    print("3. Testing Profile...")
    profile_res = client.get('/api/auth/profile/', **auth_headers)
    print("Profile status:", profile_res.status_code, profile_res.json().get('data', {}).get('email'))
    assert profile_res.status_code == 200

    print("4. Testing Courses...")
    course, _ = Course.objects.get_or_create(
        code=f"CS{unique_id % 1000}",
        defaults={'name': "Data Structures", 'department': "Computer Science"},
    )
    courses_res = client.get('/api/courses/', **auth_headers)
    print("Courses status:", courses_res.status_code, "Count:", len(courses_res.json()))
    assert courses_res.status_code == 200

    print("5. Testing Resources List & Upload...")
    user = User.objects.get(email=test_email)
    resource = Resource.objects.create(
        title=f"Lecture Notes {unique_id}",
        description="Intro to Arrays and Linked Lists",
        course=course,
        course_code=course.code,
        department="Computer Science",
        uploader=user,
    )
    res_list = client.get(f'/api/resources/?course={course.code}', **auth_headers)
    print("Resources list status:", res_list.status_code)
    assert res_list.status_code == 200
    assert res_list.json()['count'] >= 1

    print("6. Testing Ratings...")
    rate_res = client.post(f'/api/resources/{resource.id}/ratings/', {
        'score': 5,
        'comment': 'Awesome notes!'
    }, content_type='application/json', **auth_headers)
    print("Rating status:", rate_res.status_code)
    assert rate_res.status_code in [200, 201]

    print("7. Testing Reports (including broken_file)...")
    rep_res = client.post('/api/reports/', {
        'resource': resource.id,
        'reason': 'broken_file',
        'description': 'File appears unreadable'
    }, content_type='application/json', **auth_headers)
    print("Report status:", rep_res.status_code)
    assert rep_res.status_code in [200, 201]

    print("8. Testing Admin Stats & Reports...")
    admin_email = f"admin_{unique_id}@university.edu"
    User.objects.create_superuser(
        username=f"admin_{unique_id}",
        email=admin_email,
        password='AdminUser123!',
        role='admin',
        is_approved=True,
    )
    admin_login = client.post('/api/auth/login/', {
        'email': admin_email,
        'password': 'AdminUser123!',
    }, content_type='application/json')
    admin_token = admin_login.json().get('access') or admin_login.json().get('data', {}).get('access')
    admin_headers = {'HTTP_AUTHORIZATION': f'Bearer {admin_token}'}

    stats_res = client.get('/api/admin/stats/', **admin_headers)
    print("Admin stats:", stats_res.status_code, stats_res.json())
    assert stats_res.status_code == 200

    admin_reps = client.get('/api/admin/reports/', **admin_headers)
    print("Admin reports:", admin_reps.status_code, len(admin_reps.json().get('results', [])))
    assert admin_reps.status_code == 200

    print("\nALL SMOKE API CHECKS PASSED SUCCESSFULLY!")
finally:
    teardown_databases(_old_db_config, verbosity=0)
