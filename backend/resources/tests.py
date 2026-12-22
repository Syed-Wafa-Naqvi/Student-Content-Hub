"""Module resources/tests.py: backend logic for Student Content Hub."""
from django.test import TestCase
from django.core.files.uploadedfile import SimpleUploadedFile
from django.contrib.auth import get_user_model
from rest_framework.test import APIClient
from rest_framework import status
from resources.models import Course, Resource, ResourceVersion

User = get_user_model()


class ResourceTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(
            username='prof_test',
            email='prof@university.edu',
            password='password123',
            role='student',
            department='Computer Science',
            semester='Semester 1'
        )
        self.admin = User.objects.create_user(
            username='admin_test',
            email='admin_test@university.edu',
            password='password123',
            role='admin',
            is_approved=True,
            is_staff=True,
            department='Computer Science',
            semester='Semester 1'
        )
        self.client.force_authenticate(user=self.user)

        self.cs_course = Course.objects.create(code='CS101', name='Computer Science 101', department='Computer Science')
        self.ai_course = Course.objects.create(code='AI201', name='AI & Neural Nets', department='Artificial Intelligence')
        self.it_course = Course.objects.create(code='IT301', name='Cloud Architecture', department='IT')

        self.r_cs = Resource.objects.create(
            title='CS Intro Notes',
            course=self.cs_course,
            course_code='CS101',
            department='Computer Science',
            semester='Semester 1',
            uploader=self.user
        )
        self.r_ai = Resource.objects.create(
            title='AI Guide',
            course=self.ai_course,
            course_code='AI201',
            department='Artificial Intelligence',
            semester='Semester 3',
            uploader=self.user
        )
        self.r_it = Resource.objects.create(
            title='IT Cloud Systems',
            course=self.it_course,
            course_code='IT301',
            department='IT',
            semester='Semester 5',
            uploader=self.user
        )

    def test_01_department_filtering(self):
        res_cs = self.client.get('/api/resources/?department=Computer Science')
        self.assertEqual(res_cs.status_code, status.HTTP_200_OK)
        results_cs = res_cs.data.get('results', res_cs.data)
        self.assertTrue(any(r['title'] == 'CS Intro Notes' for r in results_cs))

        res_ai = self.client.get('/api/resources/?department=Artificial Intelligence')
        self.assertEqual(res_ai.status_code, status.HTTP_200_OK)
        results_ai = res_ai.data.get('results', res_ai.data)
        self.assertTrue(any(r['title'] == 'AI Guide' for r in results_ai))

        res_it = self.client.get('/api/resources/?department=IT')
        self.assertEqual(res_it.status_code, status.HTTP_200_OK)
        results_it = res_it.data.get('results', res_it.data)
        self.assertTrue(any(r['title'] == 'IT Cloud Systems' for r in results_it))

    def test_02_semester_and_search_filtering(self):
        # Filter by semester
        res_sem = self.client.get('/api/resources/?semester=Semester 3')
        self.assertEqual(res_sem.status_code, status.HTTP_200_OK)
        results_sem = res_sem.data.get('results', res_sem.data)
        self.assertTrue(any(r['title'] == 'AI Guide' for r in results_sem))

        # Search query
        res_search = self.client.get('/api/resources/?search=Neural')
        self.assertEqual(res_search.status_code, status.HTTP_200_OK)

    def test_03_upload_resource_with_department_and_semester(self):
        dummy_file = SimpleUploadedFile("sample_notes.pdf", b"%PDF-1.4 unique content 1", content_type="application/pdf")
        payload = {
            'title': 'Operating Systems Midterm Review',
            'course_code': 'CS301',
            'department': 'Computer Science',
            'semester': 'Semester 4',
            'resource_type': 'lecture_note',
            'file': dummy_file
        }
        res = self.client.post('/api/resources/', payload, format='multipart')
        self.assertIn(res.status_code, [status.HTTP_201_CREATED, status.HTTP_200_OK])
        created = Resource.objects.filter(title='Operating Systems Midterm Review').first()
        self.assertIsNotNone(created)
        self.assertEqual(created.department, 'Computer Science')
        self.assertEqual(created.semester, 'Semester 4')

    def test_04_upload_multiple_document_and_image_types(self):
        # 1. DOCX
        docx_file = SimpleUploadedFile("assignment.docx", b"PK fake docx binary data", content_type="application/vnd.openxmlformats-officedocument.wordprocessingml.document")
        res_docx = self.client.post('/api/resources/', {
            'title': 'AI Assignment 1 Docx',
            'course_code': 'AI201',
            'department': 'Artificial Intelligence',
            'semester': 'Semester 2',
            'resource_type': 'assignment',
            'file': docx_file,
        }, format='multipart')
        self.assertIn(res_docx.status_code, [status.HTTP_201_CREATED, status.HTTP_200_OK])

        # 2. PPTX
        pptx_file = SimpleUploadedFile("slides.pptx", b"PK fake pptx binary data", content_type="application/vnd.openxmlformats-officedocument.presentationml.presentation")
        res_pptx = self.client.post('/api/resources/', {
            'title': 'IT Cloud Architecture Slides',
            'course_code': 'IT301',
            'department': 'IT',
            'semester': 'Semester 3',
            'resource_type': 'lecture_note',
            'file': pptx_file,
        }, format='multipart')
        self.assertIn(res_pptx.status_code, [status.HTTP_201_CREATED, status.HTTP_200_OK])

        # 3. Image (PNG)
        png_file = SimpleUploadedFile("diagram.png", b"\x89PNG\r\n\x1a\n fake png data", content_type="image/png")
        res_png = self.client.post('/api/resources/', {
            'title': 'Database ER Diagram',
            'course_code': 'CS202',
            'department': 'Computer Science',
            'semester': 'Semester 2',
            'resource_type': 'lecture_note',
            'file': png_file,
        }, format='multipart')
        self.assertIn(res_png.status_code, [status.HTTP_201_CREATED, status.HTTP_200_OK])

    def test_05_sha256_deduplication_detection(self):
        identical_content = b"%PDF-1.4 Identical binary content for duplicate check 12345"
        file1 = SimpleUploadedFile("first_upload.pdf", identical_content, content_type="application/pdf")
        res1 = self.client.post('/api/resources/', {
            'title': 'Original Notes',
            'course_code': 'CS101',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'file': file1,
        }, format='multipart')
        self.assertIn(res1.status_code, [status.HTTP_201_CREATED, status.HTTP_200_OK])

        # Upload exact same file again without force_upload -> Should return 409 Conflict
        file2 = SimpleUploadedFile("duplicate_upload.pdf", identical_content, content_type="application/pdf")
        res2 = self.client.post('/api/resources/', {
            'title': 'Duplicate Notes Attempt',
            'course_code': 'CS101',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'file': file2,
        }, format='multipart')
        self.assertEqual(res2.status_code, status.HTTP_409_CONFLICT)
        self.assertFalse(res2.data['success'])
        self.assertIn("Duplicate", res2.data['message'])

    def test_06_courses_endpoint(self):
        res = self.client.get('/api/courses/')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertTrue(len(res.data) >= 3)

        # Student cannot create or delete courses (Admin only)
        student_post_res = self.client.post('/api/courses/', {
            'code': 'MATH101',
            'name': 'Linear Algebra',
            'department': 'Computer Science'
        }, format='json')
        self.assertEqual(student_post_res.status_code, status.HTTP_403_FORBIDDEN)

        # Admin can create courses
        self.client.force_authenticate(user=self.admin)
        admin_post_res = self.client.post('/api/courses/', {
            'code': 'MATH101',
            'name': 'Linear Algebra',
            'department': 'Computer Science'
        }, format='json')
        self.assertEqual(admin_post_res.status_code, status.HTTP_201_CREATED)
        self.assertTrue(Course.objects.filter(code='MATH101').exists())

    def test_07_resource_ownership_protection(self):
        # Create another student
        other_user = User.objects.create_user(
            username='other_student',
            email='other@university.edu',
            password='password123',
            role='student'
        )
        self.client.force_authenticate(user=other_user)

        # 1. other_user cannot overwrite self.r_cs with parent_resource_id
        file_obj = SimpleUploadedFile("override.pdf", b"new content", content_type="application/pdf")
        overwrite_res = self.client.post('/api/resources/', {
            'title': 'Hacked Title',
            'course': 'CS101',
            'course_code': 'CS101',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'parent_resource_id': self.r_cs.id,
            'file': file_obj,
        }, format='multipart')
        self.assertEqual(overwrite_res.status_code, status.HTTP_403_FORBIDDEN)

        # 2. other_user cannot post version to self.r_cs
        file_obj2 = SimpleUploadedFile("new_version.pdf", b"another version", content_type="application/pdf")
        version_res = self.client.post(f'/api/resources/{self.r_cs.id}/versions/', {
            'file': file_obj2,
            'changelog': 'Illegal version update'
        }, format='multipart')
        self.assertEqual(version_res.status_code, status.HTTP_403_FORBIDDEN)

        # 3. ResourceVersionViewSet is ReadOnly (DELETE is not allowed 405)
        del_res = self.client.delete(f'/api/resources/versions/1/')
        self.assertEqual(del_res.status_code, status.HTTP_405_METHOD_NOT_ALLOWED)

    def test_08_course_and_department_filtering_and_course_code_patch(self):
        # Create resource stored with 'Information Technology'
        it_legacy = Resource.objects.create(
            title='Legacy IT Resource',
            course=self.it_course,
            course_code='IT301',
            department='Information Technology',
            semester='Semester 6',
            uploader=self.user,
        )

        # Filter by course code string
        res_code = self.client.get('/api/resources/?course=CS101')
        self.assertEqual(res_code.status_code, status.HTTP_200_OK)
        self.assertTrue(any(r['title'] == 'CS Intro Notes' for r in res_code.data['results']))

        # Filter by integer course ID
        res_id = self.client.get(f'/api/resources/?course={self.ai_course.id}')
        self.assertEqual(res_id.status_code, status.HTTP_200_OK)
        self.assertTrue(any(r['title'] == 'AI Guide' for r in res_id.data['results']))

        # Filter by department=IT should match both 'IT' and 'Information Technology'
        res_it = self.client.get('/api/resources/?department=IT')
        self.assertEqual(res_it.status_code, status.HTTP_200_OK)
        titles = [r['title'] for r in res_it.data['results']]
        self.assertIn('IT Cloud Systems', titles)
        self.assertIn('Legacy IT Resource', titles)

        # Owner can update course_code via PATCH
        patch_res = self.client.patch(f'/api/resources/{it_legacy.id}/', {
            'title': 'Updated IT Resource',
            'course_code': 'CS101',
        }, format='json')
        self.assertEqual(patch_res.status_code, status.HTTP_200_OK)
        it_legacy.refresh_from_db()
        self.assertEqual(it_legacy.title, 'Updated IT Resource')
        self.assertEqual(it_legacy.course_code, 'CS101')
        self.assertEqual(it_legacy.course_id, self.cs_course.id)

    def test_09_non_owner_can_get_versions_and_invalid_report_rejected(self):
        other_user = User.objects.create_user(
            username='viewer_student',
            email='viewer@university.edu',
            password='password123',
            role='student',
        )
        self.client.force_authenticate(user=other_user)

        # GET version history should succeed for non-owners
        ver_get = self.client.get(f'/api/resources/{self.r_cs.id}/versions/')
        self.assertEqual(ver_get.status_code, status.HTTP_200_OK)

        # Invalid report reason should be rejected with 400
        bad_report = self.client.post(f'/api/resources/{self.r_cs.id}/reports/', {
            'reason': 'not_a_valid_reason',
            'description': 'Test',
        }, format='json')
        self.assertEqual(bad_report.status_code, status.HTTP_400_BAD_REQUEST)

    def test_10_download_unique_self_rating_blocked_and_admin_force_upload(self):
        ResourceVersion.objects.create(
            resource=self.r_cs,
            version_number=1,
            file=SimpleUploadedFile('cs101.pdf', b'%PDF-1.4\ndl test', content_type='application/pdf'),
            uploaded_by=self.r_cs.uploader,
        )
        # 1. Anonymous download -> 401
        self.client.force_authenticate(user=None)
        anon_dl = self.client.get(f'/api/resources/{self.r_cs.id}/download/')
        self.assertEqual(anon_dl.status_code, status.HTTP_401_UNAUTHORIZED)

        # 2. Authenticated download counts once per user
        self.client.force_authenticate(user=self.user)
        res1 = self.client.get(f'/api/resources/{self.r_cs.id}/download/')
        self.assertEqual(res1.status_code, status.HTTP_200_OK)
        res2 = self.client.get(f'/api/resources/{self.r_cs.id}/download/')
        self.assertEqual(res2.status_code, status.HTTP_200_OK)
        self.r_cs.refresh_from_db()
        self.assertEqual(self.r_cs.download_count, 1)

        # 3. Owner cannot rate their own resource
        self.client.force_authenticate(user=self.r_cs.uploader)
        self_rate = self.client.post(f'/api/resources/{self.r_cs.id}/ratings/', {'score': 5}, format='json')
        self.assertEqual(self_rate.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(self_rate.data.get('detail'), 'You cannot rate your own resource.')

        # 4. Admin can force_upload a duplicate file
        self.client.force_authenticate(user=self.admin)
        dup_file = SimpleUploadedFile('dup.pdf', b'%PDF-1.4\nforce test', content_type='application/pdf')
        first_up = self.client.post('/api/resources/', {
            'title': 'First Copy',
            'course_code': 'CS101',
            'file': dup_file,
        }, format='multipart')
        self.assertEqual(first_up.status_code, status.HTTP_201_CREATED)

        dup_file2 = SimpleUploadedFile('dup2.pdf', b'%PDF-1.4\nforce test', content_type='application/pdf')
        forced_up = self.client.post('/api/resources/', {
            'title': 'Forced Copy',
            'course_code': 'CS101',
            'file': dup_file2,
            'force_upload': 'true',
        }, format='multipart')
        self.assertEqual(forced_up.status_code, status.HTTP_201_CREATED)

        # 5. Upload by course name matches existing course
        by_name_file = SimpleUploadedFile('byname.pdf', b'%PDF-1.4\nby name', content_type='application/pdf')
        by_name_res = self.client.post('/api/resources/', {
            'title': 'By Course Name',
            'course_code': self.cs_course.name,
            'file': by_name_file,
        }, format='multipart')
        self.assertEqual(by_name_res.status_code, status.HTTP_201_CREATED)
        self.assertEqual(by_name_res.data['course_code'], self.cs_course.code)

        # 6. Upload with new course_name creates course with that name and generated short code
        new_name_file = SimpleUploadedFile('newname.pdf', b'%PDF-1.4\nnew name', content_type='application/pdf')
        new_name_res = self.client.post('/api/resources/', {
            'title': 'New Course By Name',
            'course_name': 'Quantum Computing',
            'file': new_name_file,
        }, format='multipart')
        self.assertEqual(new_name_res.status_code, status.HTTP_201_CREATED)
        created_course = Course.objects.get(code=new_name_res.data['course_code'])
        self.assertEqual(created_course.name, 'Quantum Computing')

        # 7. Short/no-letter course names like "x", "12345", and "cs 201!!" are rejected with 400
        for bad_input in ('x', '12345', 'cs 201!!'):
            f = SimpleUploadedFile(f'{bad_input}.pdf', f'%PDF-1.4\n{bad_input}'.encode(), content_type='application/pdf')
            r = self.client.post('/api/resources/', {
                'title': f'Title {bad_input}',
                'course_code': bad_input,
                'file': f,
            }, format='multipart')
            self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)

    def test_11_trust_badge_rules_and_admin_verify_permission(self):
        from ratings.models import Rating
        from reports.models import Report

        # Initially unverified
        self.assertEqual(self.r_cs.trust_badge, 'unverified')

        # Owner's own rating is ignored for Trusted badge
        Rating.objects.create(resource=self.r_cs, user=self.r_cs.uploader, score=5)
        self.assertEqual(self.r_cs.trust_badge, 'unverified')

        # 3 non-owner ratings >= 4.0 -> Trusted
        for idx in range(3):
            u = User.objects.create_user(username=f'rater_{idx}', email=f'r{idx}@u.edu', password='pw', role='student')
            Rating.objects.create(resource=self.r_cs, user=u, score=5)
        self.assertEqual(self.r_cs.trust_badge, 'trusted')

        # 1 pending report -> Unverified (cannot be Trusted); 2+ pending reports -> Disputed
        rep_user = User.objects.create_user(username='rep_u', email='repu@u.edu', password='pw', role='student')
        Report.objects.create(resource=self.r_cs, user=rep_user, reason='inaccurate', status='pending')
        self.assertEqual(self.r_cs.trust_badge, 'unverified')
        rep_user2 = User.objects.create_user(username='rep_u2', email='repu2@u.edu', password='pw', role='student')
        Report.objects.create(resource=self.r_cs, user=rep_user2, reason='spam', status='pending')
        self.assertEqual(self.r_cs.trust_badge, 'disputed')

        # Student cannot verify -> 403
        self.client.force_authenticate(user=self.user)
        forbidden = self.client.post(f'/api/resources/{self.r_cs.id}/verify/', {'is_verified': True}, format='json')
        self.assertEqual(forbidden.status_code, status.HTTP_403_FORBIDDEN)

        # Admin can verify -> Verified (overrides disputed) and unverify
        self.client.force_authenticate(user=self.admin)
        ok = self.client.post(f'/api/resources/{self.r_cs.id}/verify/', {'is_verified': True}, format='json')
        self.assertEqual(ok.status_code, status.HTTP_200_OK)
        self.assertEqual(ok.data['trust_badge'], 'verified')

        # Filter by trust_badge=verified
        filtered = self.client.get('/api/resources/?trust_badge=verified')
        self.assertEqual(filtered.status_code, status.HTTP_200_OK)
        results = filtered.data['results'] if isinstance(filtered.data, dict) else filtered.data
        self.assertTrue(any(item['id'] == self.r_cs.id for item in results))

    def test_12_notifications_note_requests_and_points_leaderboard(self):
        from resources.models import Notification

        # 1. Note request: create, duplicate returns existing, double vote -> 409, other user cannot close -> 403
        self.client.force_authenticate(user=self.user)
        nr1 = self.client.post('/api/note-requests/', {
            'course_code': 'CS101',
            'resource_type': 'past_paper',
            'description': 'Need 2024 midterm',
        }, format='json')
        self.assertEqual(nr1.status_code, status.HTTP_201_CREATED)
        req_id = nr1.data['request']['id']

        dup_nr = self.client.post('/api/note-requests/', {
            'course_code': 'CS101',
            'resource_type': 'past_paper',
            'description': 'Duplicate',
        }, format='json')
        self.assertEqual(dup_nr.status_code, status.HTTP_200_OK)
        self.assertTrue(dup_nr.data['already_exists'])

        other = User.objects.create_user(username='voter_u', email='voter@u.edu', password='pw', role='student')
        self.client.force_authenticate(user=other)
        v1 = self.client.post(f'/api/note-requests/{req_id}/vote/')
        self.assertEqual(v1.status_code, status.HTTP_200_OK)
        v2 = self.client.post(f'/api/note-requests/{req_id}/vote/')
        self.assertEqual(v2.status_code, status.HTTP_409_CONFLICT)
        self.assertEqual(self.client.post(f'/api/note-requests/{req_id}/close/').status_code, status.HTTP_403_FORBIDDEN)

        # 2. Uploading matching resource fulfills request, awards +10 +5 points, and notifies requester & voter
        uploader = User.objects.create_user(username='hero_u', email='hero@u.edu', password='pw', role='student', department='Computer Science')
        self.client.force_authenticate(user=uploader)
        up = self.client.post('/api/resources/', {
            'title': 'CS101 2024 Midterm',
            'course_code': 'CS101',
            'resource_type': 'past_paper',
            'file': SimpleUploadedFile('mid.pdf', b'%PDF-1.4\nmidterm', content_type='application/pdf'),
        }, format='multipart')
        self.assertEqual(up.status_code, status.HTTP_201_CREATED)
        res_id = up.data['id']

        # Requester & voter received notifications
        self.assertTrue(Notification.objects.filter(user=self.user, type='note_request_fulfilled').exists())
        self.assertTrue(Notification.objects.filter(user=other, type='note_request_fulfilled').exists())

        # 3. Admin verifies -> +15 points & notification
        self.client.force_authenticate(user=self.admin)
        self.client.post(f'/api/resources/{res_id}/verify/', {'is_verified': True}, format='json')
        self.assertTrue(Notification.objects.filter(user=uploader, type='resource_verified').exists())

        # 4. Points & leaderboard
        self.client.force_authenticate(user=uploader)
        pts = self.client.get('/api/points/me/')
        self.assertEqual(pts.status_code, status.HTTP_200_OK)
        self.assertEqual(pts.data['total_points'], 30)  # 10 upload + 5 fulfill + 15 verified

        lb = self.client.get('/api/points/leaderboard/?department=Computer Science')
        self.assertEqual(lb.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(len(lb.data['leaders']), 1)

    def test_13_bugfix_round_validations_notifications_and_feed_queries(self):
        from .models import Notification, PointEvent
        from ratings.models import Rating

        self.client.force_authenticate(user=self.user)
        # 1. Invalid resource_type & short course name rejected
        bad_type = self.client.post('/api/note-requests/', {
            'course_code': 'CS101',
            'resource_type': 'notes',
            'description': 'bad type',
        }, format='json')
        self.assertEqual(bad_type.status_code, status.HTTP_400_BAD_REQUEST)

        bad_course = self.client.post('/api/note-requests/', {
            'course_code': 'X',
            'resource_type': 'lecture_note',
            'description': 'junk course',
        }, format='json')
        self.assertEqual(bad_course.status_code, status.HTTP_400_BAD_REQUEST)

        # 2. Self-vote returns 403
        created = self.client.post('/api/note-requests/', {
            'course_code': 'CS101',
            'resource_type': 'lecture_note',
            'description': 'valid request',
        }, format='json')
        self.assertEqual(created.status_code, status.HTTP_201_CREATED)
        req_id = created.data['request']['id']
        self_vote = self.client.post(f'/api/note-requests/{req_id}/vote/')
        self.assertEqual(self_vote.status_code, status.HTTP_403_FORBIDDEN)

        # 3. Re-verifying does not send a second notification
        course_obj, _ = Course.objects.get_or_create(code='CS101', defaults={'name': 'Intro to CS'})
        res = Resource.objects.create(
            title='Bugfix Test Note',
            course=course_obj,
            course_code='CS101',
            uploader=self.user,
            resource_type='lecture_note',
        )
        self.client.force_authenticate(user=self.admin)
        self.client.post(f'/api/resources/{res.id}/verify/', {'is_verified': True}, format='json')
        self.client.post(f'/api/resources/{res.id}/verify/', {'is_verified': True}, format='json')
        self.assertEqual(
            Notification.objects.filter(user=self.user, type='resource_verified', link_id=res.id).count(),
            1,
        )

        # 4. Rating a resource to trusted awards +5 trusted points
        res.is_verified = False
        res.save(update_fields=['is_verified'])
        for i in range(3):
            rater = User.objects.create_user(username=f'rater_{i}', email=f'r{i}@u.edu', password='pw')
            Rating.objects.create(resource=res, user=rater, score=5)
        self.assertEqual(
            PointEvent.objects.filter(user=self.user, resource=res, reason='trusted').count(),
            1,
        )

    def test_14_audio_notes_upload_saves_permission_and_text_cache(self):
        from django.core.files.uploadedfile import SimpleUploadedFile
        from ai_assistant.models import ResourceTextCache

        self.client.force_authenticate(user=self.user)
        f = SimpleUploadedFile('lecture_notes.txt', b'# Lecture 1\nBinary search', content_type='text/plain')
        resp = self.client.post('/api/resources/', {
            'title': 'Audio Lecture 1',
            'course_code': 'CS101',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'resource_type': 'lecture_note',
            'file': f,
            'recording_permission_confirmed': 'true',
            'notes_text': '# Lecture 1\nBinary search',
        }, format='multipart')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        res_id = resp.data['id']
        res = Resource.objects.get(pk=res_id)
        self.assertTrue(res.recording_permission_confirmed)
        self.assertIsNotNone(res.recording_permission_confirmed_at)
        cache = ResourceTextCache.objects.get(resource=res)
        self.assertEqual(cache.extraction_method, 'audio_notes')
        self.assertIn('Binary search', cache.full_text)

    def test_15_similarity_flag_creates_pending_report(self):
        from django.core.files.uploadedfile import SimpleUploadedFile
        from ai_assistant.models import ResourceTextCache
        from reports.models import Report

        course_obj, _ = Course.objects.get_or_create(code='CS101', defaults={'name': 'Intro to CS'})
        existing = Resource.objects.create(
            title='Original Lecture',
            course=course_obj,
            course_code='CS101',
            uploader=self.admin,
            resource_type='lecture_note',
        )
        base_text = ' '.join([f'concept{i}' for i in range(40)])
        ResourceTextCache.objects.create(
            resource=existing,
            extraction_status='ok',
            pages_json=[{'page': 1, 'text': base_text}],
            full_text=base_text,
        )

        self.client.force_authenticate(user=self.user)
        near_copy = base_text.replace('concept10', 'edited10')
        f_copy = SimpleUploadedFile('near_copy.txt', near_copy.encode('utf-8'), content_type='text/plain')
        resp_copy = self.client.post('/api/resources/', {
            'title': 'Near Copy Note',
            'course_code': 'CS101',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'resource_type': 'lecture_note',
            'file': f_copy,
        }, format='multipart')
        self.assertEqual(resp_copy.status_code, status.HTTP_201_CREATED)
        copy_id = resp_copy.data['id']
        self.assertTrue(Report.objects.filter(resource_id=copy_id, reason='similarity', status='pending').exists())

        f_uniq = SimpleUploadedFile('unique.txt', b'completely unrelated alpha beta gamma delta epsilon', content_type='text/plain')
        resp_uniq = self.client.post('/api/resources/', {
            'title': 'Unique Note',
            'course_code': 'CS101',
            'department': 'Computer Science',
            'semester': 'Semester 1',
            'resource_type': 'lecture_note',
            'file': f_uniq,
        }, format='multipart')
        self.assertEqual(resp_uniq.status_code, status.HTTP_201_CREATED)
        uniq_id = resp_uniq.data['id']
        self.assertFalse(Report.objects.filter(resource_id=uniq_id, reason='similarity').exists())
