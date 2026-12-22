"""Module authentication/tests.py: backend logic for Student Content Hub."""
from django.test import TestCase, override_settings
from django.contrib.auth import get_user_model
from rest_framework.test import APIClient
from rest_framework import status
from authentication.models import OTPVerification

User = get_user_model()


class AuthenticationTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.admin = User.objects.create_superuser(
            username='admin',
            email='admin@example.com',
            password='admin1234',
            first_name='Admin',
            last_name='User',
            role='admin',
            department='Computer Science',
            semester='Semester 1',
            is_approved=True,
            is_staff=True,
        )

    def test_01_admin_login_success(self):
        res = self.client.post('/api/auth/login/', {
            'email': 'admin@example.com',
            'password': 'admin1234'
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertIn('access', res.data.get('data', {}))
        self.assertEqual(res.data['data']['user']['role'], 'admin')

    def test_02_login_invalid_credentials(self):
        res = self.client.post('/api/auth/login/', {
            'email': 'admin@example.com',
            'password': 'wrongpassword'
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_401_UNAUTHORIZED)
        self.assertFalse(res.data['success'])

    @override_settings(DEBUG=True)
    def test_03_student_send_otp_flow(self):
        res = self.client.post('/api/auth/send-otp/', {
            'first_name': 'New',
            'last_name': 'Student',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'student_id': 'STU12345',
            'email': 'newstudent@university.edu',
            'password': 'SecurePassword123'
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertTrue(res.data['success'])
        dev_otp = res.data.get('dev_otp') or res.data.get('data', {}).get('dev_otp')
        self.assertIsNotNone(dev_otp)
        
        # Verify OTP record in database
        otp_rec = OTPVerification.objects.filter(email='newstudent@university.edu').first()
        self.assertIsNotNone(otp_rec)
        self.assertEqual(otp_rec.otp, dev_otp)

    @override_settings(DEBUG=False)
    def test_03b_student_send_otp_no_dev_otp_in_production(self):
        res = self.client.post('/api/auth/send-otp/', {
            'first_name': 'Prod',
            'last_name': 'Student',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'student_id': 'PROD123',
            'email': 'prodstudent@university.edu',
            'password': 'SecurePassword123'
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        dev_otp = res.data.get('dev_otp') or res.data.get('data', {}).get('dev_otp')
        self.assertIsNone(dev_otp)

    def test_04_student_verify_otp_and_register_success(self):
        # 1. Send OTP
        otp_res = self.client.post('/api/auth/send-otp/', {
            'first_name': 'Jane',
            'last_name': 'Doe',
            'department': 'Artificial Intelligence',
            'semester': 'Semester 3',
            'student_id': 'AI9988',
            'email': 'student1@university.edu',
            'password': 'SecurePassword123'
        }, format='json')
        self.assertEqual(otp_res.status_code, status.HTTP_200_OK)
        otp_rec = OTPVerification.objects.filter(email='student1@university.edu').first()
        self.assertIsNotNone(otp_rec)
        otp = otp_rec.otp

        # 2. Register with OTP
        reg_res = self.client.post('/api/auth/verify-otp-register/', {
            'email': 'student1@university.edu',
            'otp': otp,
            'password': 'SecurePassword123',
            'student_id': 'AI9988',
            'first_name': 'Jane',
            'last_name': 'Doe',
            'department': 'Artificial Intelligence',
            'semester': 'Semester 3'
        }, format='json')
        self.assertEqual(reg_res.status_code, status.HTTP_201_CREATED)
        self.assertTrue(reg_res.data['success'])
        
        # Check user created with correct details
        user = User.objects.get(email='student1@university.edu')
        self.assertEqual(user.role, 'student')
        self.assertEqual(user.department, 'Artificial Intelligence')
        self.assertEqual(user.semester, 'Semester 3')

    def test_04b_skip_otp_or_weak_password_rejected(self):
        # Attempt to register without OTP
        no_otp_res = self.client.post('/api/auth/verify-otp-register/', {
            'email': 'hacker@university.edu',
            'password': '1',
            'student_id': 'HACK1',
            'first_name': 'Bad',
            'last_name': 'Actor',
            'department': 'Computer Science'
        }, format='json')
        self.assertEqual(no_otp_res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertFalse(User.objects.filter(email='hacker@university.edu').exists())

    def test_05_student_verify_otp_invalid_code(self):
        # Send OTP
        self.client.post('/api/auth/send-otp/', {
            'first_name': 'Bad',
            'last_name': 'Otp',
            'department': 'Computer Science',
            'student_id': 'BAD111',
            'email': 'bad_otp@university.edu',
            'password': 'SecurePassword123'
        }, format='json')

        # Attempt with wrong OTP
        reg_res = self.client.post('/api/auth/verify-otp-register/', {
            'email': 'bad_otp@university.edu',
            'otp': '000000',
            'password': 'SecurePassword123',
            'password_confirm': 'SecurePassword123',
            'first_name': 'Fake',
            'last_name': 'User',
            'department': 'Computer Science',
            'semester': 'Semester 1'
        }, format='json')
        self.assertEqual(reg_res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertFalse(reg_res.data['success'])

    def test_06_admin_registration_and_approval_flow(self):
        # 1. Admin registers
        reg_res = self.client.post('/api/auth/register-admin/', {
            'first_name': 'Sub',
            'last_name': 'Admin',
            'email': 'subadmin@example.com',
            'password': 'AdminPassword123!',
        }, format='json')
        self.assertEqual(reg_res.status_code, status.HTTP_201_CREATED)
        
        pending_admin = User.objects.get(email='subadmin@example.com')
        self.assertEqual(pending_admin.role, 'admin')
        self.assertFalse(pending_admin.is_approved)

        # 2. Pending admin tries to log in -> blocked with 403
        login_res = self.client.post('/api/auth/login/', {
            'email': 'subadmin@example.com',
            'password': 'AdminPassword123!'
        }, format='json')
        self.assertEqual(login_res.status_code, status.HTTP_403_FORBIDDEN)

        # 3. Super admin lists pending admins
        self.client.force_authenticate(user=self.admin)
        list_res = self.client.get('/api/auth/pending-admins/')
        self.assertEqual(list_res.status_code, status.HTTP_200_OK)
        self.assertTrue(any(a['email'] == 'subadmin@example.com' for a in list_res.data['data']))

        # 4. Super admin approves the admin
        approve_res = self.client.post(f'/api/auth/approve-admin/{pending_admin.id}/', {
            'action': 'approve'
        }, format='json')
        self.assertEqual(approve_res.status_code, status.HTTP_200_OK)

        # 5. Now approved admin logs in successfully
        self.client.logout()
        login_success = self.client.post('/api/auth/login/', {
            'email': 'subadmin@example.com',
            'password': 'AdminPassword123!'
        }, format='json')
        self.assertEqual(login_success.status_code, status.HTTP_200_OK)
        self.assertTrue(login_success.data['success'])

    def test_07_admin_rejection_flow(self):
        # Register second admin
        self.client.post('/api/auth/register-admin/', {
            'first_name': 'Reject',
            'last_name': 'Admin',
            'email': 'rejectadmin@example.com',
            'password': 'AdminPassword123!',
        }, format='json')
        target_admin = User.objects.get(email='rejectadmin@example.com')

        # Super admin rejects
        self.client.force_authenticate(user=self.admin)
        rej_res = self.client.post(f'/api/auth/approve-admin/{target_admin.id}/', {
            'action': 'reject'
        }, format='json')
        self.assertEqual(rej_res.status_code, status.HTTP_200_OK)
        self.assertFalse(User.objects.filter(email='rejectadmin@example.com').exists())

    def test_08_profile_get_and_update(self):
        user = User.objects.create_user(
            username='profile_user',
            email='profile@university.edu',
            password='password123',
            first_name='Original',
            last_name='Name',
            department='Computer Science',
            semester='Semester 1'
        )
        self.client.force_authenticate(user=user)

        # GET Profile
        get_res = self.client.get('/api/auth/profile/')
        self.assertEqual(get_res.status_code, status.HTTP_200_OK)
        self.assertEqual(get_res.data['data']['email'], 'profile@university.edu')

        # PUT/PATCH Profile (Update department & semester)
        patch_res = self.client.patch('/api/auth/profile/', {
            'department': 'IT',
            'semester': 'Semester 5',
            'first_name': 'UpdatedFirst'
        }, format='json')
        self.assertEqual(patch_res.status_code, status.HTTP_200_OK)
        user.refresh_from_db()
        self.assertEqual(user.department, 'IT')
        self.assertEqual(user.semester, 'Semester 5')
        self.assertEqual(user.first_name, 'UpdatedFirst')

    def test_09_change_password(self):
        user = User.objects.create_user(
            username='pwd_user',
            email='pwd@university.edu',
            password='OldPassword123!'
        )
        self.client.force_authenticate(user=user)

        # Try with wrong old password
        bad_res = self.client.post('/api/auth/change-password/', {
            'old_password': 'WrongOldPassword',
            'new_password': 'NewPassword123!',
            'confirm_password': 'NewPassword123!'
        }, format='json')
        self.assertEqual(bad_res.status_code, status.HTTP_400_BAD_REQUEST)

        # Try with correct old password
        good_res = self.client.post('/api/auth/change-password/', {
            'old_password': 'OldPassword123!',
            'new_password': 'NewPassword123!',
            'confirm_password': 'NewPassword123!'
        }, format='json')
        self.assertEqual(good_res.status_code, status.HTTP_200_OK)
        user.refresh_from_db()
        self.assertTrue(user.check_password('NewPassword123!'))

    def test_10_invalid_refresh_token_and_admin_guard(self):
        # Invalid refresh token returns formatted 401
        refresh_res = self.client.post('/api/auth/token/refresh/', {'refresh': 'invalid-token'}, format='json')
        self.assertEqual(refresh_res.status_code, status.HTTP_401_UNAUTHORIZED)
        self.assertFalse(refresh_res.data['success'])

        # Unapproved admin cannot list or approve pending admins even if forced
        unapproved = User.objects.create_user(
            username='unapproved_admin',
            email='unapproved@example.com',
            password='AdminPassword123!',
            role='admin',
            is_approved=False,
            is_active=True,
        )
        self.client.force_authenticate(user=unapproved)
        self.assertEqual(self.client.get('/api/auth/pending-admins/').status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(
            self.client.post(f'/api/auth/approve-admin/{self.admin.id}/', {'action': 'reject'}, format='json').status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Approved admin cannot reject/delete an already-approved admin/superuser
        self.client.force_authenticate(user=self.admin)
        self.assertEqual(
            self.client.post(f'/api/auth/approve-admin/{self.admin.id}/', {'action': 'reject'}, format='json').status_code,
            status.HTTP_400_BAD_REQUEST,
        )
        self.assertTrue(User.objects.filter(pk=self.admin.id).exists())
