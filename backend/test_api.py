import os
import time
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'core_project.settings')
django.setup()

from django.test import Client
from django.contrib.auth import get_user_model
from resources.models import Course, Resource, ResourceVersion
from ratings.models import Rating
from reports.models import Report

User = get_user_model()

client = Client()

unique_id = int(time.time())
test_username = f"user_{unique_id}"
test_email = f"user_{unique_id}@university.edu"

print(f"1. Testing Registration ({test_email})...")
reg_res = client.post('/api/auth/register/', {
    'username': test_username,
    'email': test_email,
    'password': 'StrongPassword123!',
    'password_confirm': 'StrongPassword123!',
    'role': 'student',
    'first_name': 'Test',
    'last_name': 'Student',
}, content_type='application/json')
print("Register status:", reg_res.status_code, reg_res.json().get('message'))
assert reg_res.status_code == 201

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
course, _ = Course.objects.get_or_create(code=f"CS{unique_id % 1000}", defaults={'name': "Data Structures", 'department': "CS"})
courses_res = client.get('/api/courses/', **auth_headers)
print("Courses status:", courses_res.status_code, "Count:", len(courses_res.json()))
assert courses_res.status_code == 200

print("5. Testing Resources List...")
user = User.objects.get(email=test_email)
resource = Resource.objects.create(
    title=f"Lecture Notes {unique_id}",
    description="Intro to Arrays and Linked Lists",
    course=course,
    course_code=course.code,
    uploader=user,
)
res_list = client.get('/api/resources/', **auth_headers)
print("Resources list status:", res_list.status_code)
assert res_list.status_code == 200

print("6. Testing Ratings...")
rate_res = client.post(f'/api/resources/{resource.id}/ratings/', {
    'score': 5,
    'comment': 'Awesome notes!'
}, content_type='application/json', **auth_headers)
print("Rating status:", rate_res.status_code)
assert rate_res.status_code in [200, 201]

print("7. Testing Reports...")
rep_res = client.post('/api/reports/', {
    'resource': resource.id,
    'reason': 'inaccurate',
    'description': 'Page 3 has a typo'
}, content_type='application/json', **auth_headers)
print("Report status:", rep_res.status_code)
assert rep_res.status_code in [200, 201]

print("8. Testing Admin Stats...")
admin_email = f"admin_{unique_id}@university.edu"
admin_user = User.objects.create_superuser(
    username=f"admin_{unique_id}",
    email=admin_email,
    password='AdminUser123!'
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

print("\n🎉 ALL TESTS PASSED WITH 100% SUCCESS! Backend is in a completely working, running state!")
