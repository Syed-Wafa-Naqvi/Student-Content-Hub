"""Module reports/tests.py: backend logic for Student Content Hub."""
from django.test import TestCase
from django.contrib.auth import get_user_model
from rest_framework.test import APIClient
from rest_framework import status
from resources.models import Course, Resource
from reports.models import Report, ReportReason, ReportStatus

User = get_user_model()


class ReportTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.student = User.objects.create_user(
            username='reporter_student',
            email='reporter@university.edu',
            password='Password123!',
            role='student'
        )
        self.admin = User.objects.create_superuser(
            username='admin_moderator',
            email='moderator@university.edu',
            password='AdminPassword123!',
            role='admin',
            is_staff=True,
            is_approved=True
        )
        self.course = Course.objects.create(code='CS101', name='Computer Science 101')
        self.resource = Resource.objects.create(
            title='Sample Resource to Report',
            course=self.course,
            course_code='CS101',
            uploader=self.admin
        )

    def test_01_submit_report_success(self):
        self.client.force_authenticate(user=self.student)
        res = self.client.post('/api/reports/', {
            'resource': self.resource.id,
            'reason': ReportReason.INACCURATE,
            'description': 'Formula on page 4 is inverted.',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED)
        self.assertTrue(res.data['success'])

        # Verify created in DB
        rep = Report.objects.filter(resource=self.resource, user=self.student).first()
        self.assertIsNotNone(rep)
        self.assertEqual(rep.status, ReportStatus.PENDING)
        self.assertEqual(rep.reason, ReportReason.INACCURATE)

    def test_02_student_sees_only_own_reports(self):
        # Create reports by student and admin
        Report.objects.create(resource=self.resource, user=self.student, reason=ReportReason.SPAM)
        Report.objects.create(resource=self.resource, user=self.admin, reason=ReportReason.COPYRIGHT)

        self.client.force_authenticate(user=self.student)
        res = self.client.get('/api/reports/')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        # Student should only see 1 report
        results = res.data.get('results', res.data)
        self.assertEqual(len(results), 1)

    def test_03_admin_sees_all_reports_and_can_resolve(self):
        rep = Report.objects.create(
            resource=self.resource,
            user=self.student,
            reason=ReportReason.INACCURATE,
            status=ReportStatus.PENDING
        )

        self.client.force_authenticate(user=self.admin)
        res = self.client.get('/api/reports/')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        results = res.data.get('results', res.data)
        self.assertTrue(any(r['id'] == rep.id for r in results))

        # Admin resolves report
        resolve_res = self.client.post(f'/api/reports/{rep.id}/resolve/')
        self.assertEqual(resolve_res.status_code, status.HTTP_200_OK)
        rep.refresh_from_db()
        self.assertEqual(rep.status, ReportStatus.RESOLVED)
        self.assertTrue(rep.is_resolved)

    def test_04_admin_stats_and_reports_endpoints(self):
        # Create a pending report
        Report.objects.create(resource=self.resource, user=self.student, reason=ReportReason.OTHER)

        self.client.force_authenticate(user=self.admin)
        
        # Test /api/admin/stats/
        stats_res = self.client.get('/api/admin/stats/')
        self.assertEqual(stats_res.status_code, status.HTTP_200_OK)
        self.assertIn('total_users', stats_res.data)
        self.assertIn('total_resources', stats_res.data)
        self.assertIn('pending_reports', stats_res.data)
        self.assertTrue(stats_res.data['pending_reports'] >= 1)

        # Test /api/admin/reports/
        admin_reports_res = self.client.get('/api/admin/reports/')
        self.assertEqual(admin_reports_res.status_code, status.HTTP_200_OK)
        self.assertTrue(admin_reports_res.data['count'] >= 1)

        # Test /api/admin/reports/{id}/resolve/
        pending_rep = Report.objects.filter(status=ReportStatus.PENDING).first()
        admin_resolve_res = self.client.post(f'/api/admin/reports/{pending_rep.id}/resolve/')
        self.assertEqual(admin_resolve_res.status_code, status.HTTP_200_OK)
        pending_rep.refresh_from_db()
        self.assertTrue(pending_rep.is_resolved)

    def test_05_broken_file_report_reason_supported(self):
        self.client.force_authenticate(user=self.student)
        res = self.client.post('/api/reports/', {
            'resource': self.resource.id,
            'reason': ReportReason.BROKEN_FILE,
            'description': 'PDF fails to open.',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED)
        self.assertTrue(res.data['success'])
        self.assertEqual(res.data['data']['reason'], 'broken_file')
