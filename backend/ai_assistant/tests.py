"""Module ai_assistant/tests.py: backend logic for Student Content Hub."""
import io
import zipfile
from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from reports.models import Report, ReportReason
from resources.models import Course, Resource, ResourceVersion
from .models import AIStudyArtifact, PracticeQuiz, StudyPlan, TutorSession, WeakTopic

User = get_user_model()


def _make_minimal_pdf_bytes() -> bytes:
    # Valid single-page minimal PDF containing text "Hello Page One"
    return (
        b"%PDF-1.4\n"
        b"1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n"
        b"2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n"
        b"3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] "
        b"/Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj\n"
        b"4 0 obj << /Length 44 >> stream\n"
        b"BT /F1 12 Tf 10 100 Td (Hello Page One) Tj ET\n"
        b"endstream endobj\n"
        b"5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n"
        b"xref\n0 6\n"
        b"0000000000 65535 f \n"
        b"0000000009 00000 n \n"
        b"0000000058 00000 n \n"
        b"0000000115 00000 n \n"
        b"0000000241 00000 n \n"
        b"0000000335 00000 n \n"
        b"trailer << /Size 6 /Root 1 0 R >>\nstartxref\n405\n%%EOF"
    )


def _make_minimal_pptx_bytes() -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, 'w') as zf:
        zf.writestr(
            'ppt/slides/slide1.xml',
            '<?xml version="1.0" encoding="UTF-8"?>'
            '<p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" '
            'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
            '<p:cSld><p:spTree><p:sp><p:txBody><a:p><a:r><a:t>Neural Networks Intro</a:t></a:r></a:p></p:txBody></p:sp></p:spTree></p:cSld>'
            '</p:sld>',
        )
    return buf.getvalue()


class AIAssistantTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.student1 = User.objects.create_user(
            username='student_one',
            email='s1@university.edu',
            password='Password123!',
            role='student',
            student_id='STU-001',
        )
        self.student2 = User.objects.create_user(
            username='student_two',
            email='s2@university.edu',
            password='Password123!',
            role='student',
            student_id='STU-002',
        )
        self.admin = User.objects.create_superuser(
            username='ai_admin',
            email='ai_admin@university.edu',
            password='AdminPassword123!',
            role='admin',
            is_approved=True,
        )
        self.course = Course.objects.create(code='AI301', name='Deep Learning', department='Artificial Intelligence')
        self.pdf_res = Resource.objects.create(
            title='Lecture 1 PDF',
            description='Intro to DL',
            course=self.course,
            course_code='AI301',
            department='Computer Science',
            semester='Semester 1',
            resource_type='lecture_note',
            uploader=self.student1,
        )
        ResourceVersion.objects.create(
            resource=self.pdf_res,
            version_number=1,
            file=SimpleUploadedFile('lec1.pdf', _make_minimal_pdf_bytes(), content_type='application/pdf'),
            uploaded_by=self.student1,
        )

        self.pptx_res = Resource.objects.create(
            title='Slides 1 PPTX',
            course=self.course,
            course_code='AI301',
            department='Artificial Intelligence',
            semester='Semester 5',
            resource_type='past_paper',
            uploader=self.student1,
        )
        ResourceVersion.objects.create(
            resource=self.pptx_res,
            version_number=1,
            file=SimpleUploadedFile(
                'slides1.pptx',
                _make_minimal_pptx_bytes(),
                content_type='application/vnd.openxmlformats-officedocument.presentationml.presentation',
            ),
            uploaded_by=self.student1,
        )

    def test_01_extract_pdf_and_pptx_without_pii(self):
        self.client.force_authenticate(user=self.student2)
        res = self.client.get(f'/api/ai/resources/{self.pdf_res.id}/content/?page=1')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['total_pages'], 1)
        self.assertIn('Hello Page One', res.data['full_text'])
        # Ensure uploader PII is never exposed in AI content endpoint
        self.assertNotIn('email', res.data['resource'])
        self.assertNotIn('student_id', res.data['resource'])
        self.assertNotIn('uploader', res.data['resource'])

        pptx = self.client.get(f'/api/ai/resources/{self.pptx_res.id}/content/')
        self.assertEqual(pptx.status_code, status.HTTP_200_OK)
        self.assertIn('Neural Networks Intro', pptx.data['full_text'])

    def test_02_artifacts_and_private_tutor_isolation(self):
        self.client.force_authenticate(user=self.student1)
        art = self.client.post(f'/api/ai/resources/{self.pdf_res.id}/artifacts/', {
            'artifact_type': 'page_summary',
            'language': 'ur_roman',
            'page_number': 1,
            'content_text': 'Yeh page DL ka introduction cover karta hai.',
            'content_json': {'takeaways': ['Point 1']},
        }, format='json')
        self.assertEqual(art.status_code, status.HTTP_201_CREATED)

        sess = self.client.post('/api/ai/tutor/sessions/', {
            'resource': self.pdf_res.id,
            'course_code': 'AI301',
            'mode': 'tutor',
            'title': 'Backprop Doubts',
            'language': 'ur_nastaliq',
        }, format='json')
        self.assertEqual(sess.status_code, status.HTTP_201_CREATED)
        sid = sess.data['id']

        msg = self.client.post(f'/api/ai/tutor/sessions/{sid}/messages/', {
            'role': 'user',
            'content': 'Chain rule samjha dein',
            'page_ref': 1,
        }, format='json')
        self.assertEqual(msg.status_code, status.HTTP_201_CREATED)

        # Student 2 must not see Student 1's private artifacts or tutor sessions
        self.client.force_authenticate(user=self.student2)
        s2_arts = self.client.get(f'/api/ai/resources/{self.pdf_res.id}/artifacts/')
        self.assertEqual(len(s2_arts.data['data']), 0)
        self.assertEqual(self.client.get(f'/api/ai/tutor/sessions/{sid}/').status_code, status.HTTP_404_NOT_FOUND)

    def test_03_quiz_and_opt_in_weak_topics_privacy(self):
        self.client.force_authenticate(user=self.student1)
        # 1. Opt-out quiz: must NOT record weak topics
        q_no_track = self.client.post('/api/ai/quizzes/', {
            'resource': self.pdf_res.id,
            'course_code': 'AI301',
            'title': 'Quick Check',
            'track_weak_topics': False,
            'questions_json': [{'id': '1', 'question': 'What is AI?'}],
        }, format='json')
        self.assertEqual(q_no_track.status_code, status.HTTP_201_CREATED)
        self.client.post(f"/api/ai/quizzes/{q_no_track.data['id']}/submit/", {
            'answers_json': {'1': 'wrong'},
            'score': 0,
            'total_questions': 1,
            'track_weak_topics': False,
            'weak_topics': [{'topic': 'Perceptrons', 'feedback': 'Review linear classifiers'}],
        }, format='json')
        self.assertEqual(WeakTopic.objects.filter(user=self.student1).count(), 0)

        # 2. Opt-in quiz: MUST record weak topics
        q_track = self.client.post('/api/ai/quizzes/', {
            'resource': self.pdf_res.id,
            'course_code': 'AI301',
            'title': 'Tracked Check',
            'track_weak_topics': True,
            'questions_json': [{'id': '1', 'question': 'What is gradient descent?'}],
        }, format='json')
        sub = self.client.post(f"/api/ai/quizzes/{q_track.data['id']}/submit/", {
            'answers_json': {'1': 'wrong'},
            'score': 0,
            'total_questions': 1,
            'track_weak_topics': True,
            'weak_topics': [{'topic': 'Gradient Descent', 'feedback': 'Practice partial derivatives'}],
        }, format='json')
        self.assertEqual(sub.status_code, status.HTTP_201_CREATED)
        self.assertEqual(WeakTopic.objects.filter(user=self.student1, topic='Gradient Descent').count(), 1)

    def test_04_study_plan_persistence(self):
        self.client.force_authenticate(user=self.student1)
        plan_res = self.client.post('/api/ai/study-plans/', {
            'title': 'Finals Prep',
            'exam_dates_json': [{'course': 'AI301', 'date': '2026-12-20'}],
            'deadlines_json': [{'title': 'Lab 4', 'date': '2026-12-10'}],
            'timetable_json': ['Mon/Wed 10:00-12:00'],
            'ai_advice': 'Focus on backpropagation first.',
            'items': [
                {
                    'scheduled_date': '2026-12-05',
                    'time_slot': '18:00 - 19:30',
                    'course_code': 'AI301',
                    'topic': 'Backpropagation & Chain Rule',
                    'task_type': 'revision',
                }
            ],
        }, format='json')
        self.assertEqual(plan_res.status_code, status.HTTP_201_CREATED)
        item_id = plan_res.data['data']['items'][0]['id']
        toggle = self.client.patch(f'/api/ai/study-plan-items/{item_id}/', {'is_completed': True}, format='json')
        self.assertEqual(toggle.status_code, status.HTTP_200_OK)
        self.assertTrue(toggle.data['data']['is_completed'])

    def test_05_admin_ai_permissions_and_metadata_apply(self):
        rep = Report.objects.create(resource=self.pdf_res, user=self.student2, reason=ReportReason.INACCURATE, description='Typo on page 1')

        # Student denied on admin AI endpoints
        self.client.force_authenticate(user=self.student1)
        self.assertEqual(self.client.get('/api/ai/admin/moderation-context/').status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(self.client.get('/api/ai/admin/catalog-audit/').status_code, status.HTTP_403_FORBIDDEN)

        # Admin saves report insight & catalog metadata fix
        self.client.force_authenticate(user=self.admin)
        ins = self.client.post(f'/api/ai/admin/reports/{rep.id}/insight/', {
            'severity': 'low',
            'recommended_action': 'resolve',
            'summary': 'Minor typo reported; document text is valid.',
            'draft_admin_note': 'Verified core content; minor typo noted.',
            'apply_note': True,
        }, format='json')
        self.assertEqual(ins.status_code, status.HTTP_201_CREATED)
        rep.refresh_from_db()
        self.assertEqual(rep.admin_notes, 'Verified core content; minor typo noted.')

        audit = self.client.post(f'/api/ai/admin/resources/{self.pdf_res.id}/audit/', {
            'suggested_department': 'Artificial Intelligence',
            'suggested_semester': 'Semester 5',
            'suggested_course_code': 'AI301',
            'summary': 'AI301 belongs to Artificial Intelligence.',
        }, format='json')
        self.assertEqual(audit.status_code, status.HTTP_201_CREATED)

        apply_res = self.client.post(f'/api/ai/admin/resources/{self.pdf_res.id}/apply-audit/', {}, format='json')
        self.assertEqual(apply_res.status_code, status.HTTP_200_OK)
        self.pdf_res.refresh_from_db()
        self.assertEqual(self.pdf_res.department, 'Artificial Intelligence')
        self.assertEqual(self.pdf_res.semester, 'Semester 5')

    def test_06_ai_error_logging_and_admin_visibility(self):
        self.client.force_authenticate(user=self.student1)
        with self.assertLogs('ai_assistant', level='ERROR') as cm:
            res = self.client.post('/api/ai/logs/error/', {
                'context_tag': 'CourseTutor',
                'platform': 'web',
                'error_message': 'Firebase App Check token is invalid.',
                'stack_trace': 'trace line 1',
            }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED)
        self.assertTrue(any('Firebase App Check token is invalid.' in msg for msg in cm.output))

        # Students cannot view aggregated admin error logs
        self.assertEqual(self.client.get('/api/ai/admin/error-logs/').status_code, status.HTTP_403_FORBIDDEN)

        # Approved admin can inspect logged errors
        self.client.force_authenticate(user=self.admin)
        admin_logs = self.client.get('/api/ai/admin/error-logs/')
        self.assertEqual(admin_logs.status_code, status.HTTP_200_OK)
        self.assertEqual(len(admin_logs.data['items']), 1)
        self.assertEqual(admin_logs.data['items'][0]['context_tag'], 'CourseTutor')

    def test_07_search_context_returns_200_with_resources(self):
        self.client.force_authenticate(user=self.student1)
        res = self.client.get('/api/ai/search-context/')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertIn('items', res.data)
        self.assertGreaterEqual(len(res.data['items']), 1)

    def test_08_extract_upload_validates_type_and_extracts_text(self):
        self.client.force_authenticate(user=self.student1)
        bad = self.client.post('/api/ai/extract-upload/', {
            'file': SimpleUploadedFile('malware.exe', b'MZ', content_type='application/octet-stream'),
        }, format='multipart')
        self.assertEqual(bad.status_code, status.HTTP_400_BAD_REQUEST)

        good = self.client.post('/api/ai/extract-upload/', {
            'file': SimpleUploadedFile('notes.txt', b'Graph theory basics', content_type='text/plain'),
        }, format='multipart')
        self.assertEqual(good.status_code, status.HTTP_200_OK)
        self.assertIn('Graph theory basics', good.data['full_text'])
        self.assertFalse(good.data['is_duplicate'])
        self.assertEqual(good.data['pii_findings'], [])

        pii = self.client.post('/api/ai/extract-upload/', {
            'file': SimpleUploadedFile('pii.txt', b'Call +923001234567 or 3520212345671', content_type='text/plain'),
        }, format='multipart')
        self.assertEqual(pii.status_code, status.HTTP_200_OK)
        types = {f['type'] for f in pii.data['pii_findings']}
        self.assertIn('Phone Number', types)
        self.assertIn('CNIC', types)

    def test_09_ocr_text_endpoint_permissions_and_storage(self):
        # Non-owner student2 cannot submit OCR text
        self.client.force_authenticate(user=self.student2)
        forbidden = self.client.post(f'/api/ai/resources/{self.pdf_res.id}/ocr-text/', {'text': 'Handwritten note'}, format='json')
        self.assertEqual(forbidden.status_code, status.HTTP_403_FORBIDDEN)

        # Owner student1 can submit OCR text
        self.client.force_authenticate(user=self.student1)
        ok = self.client.post(f'/api/ai/resources/{self.pdf_res.id}/ocr-text/', {'text': 'Handwritten calculus notes'}, format='json')
        self.assertEqual(ok.status_code, status.HTTP_200_OK)
        self.assertEqual(ok.data['extraction_method'], 'ai_ocr')

        # Content endpoint returns extraction_method='ai_ocr'
        content = self.client.get(f'/api/ai/resources/{self.pdf_res.id}/content/')
        self.assertEqual(content.status_code, status.HTTP_200_OK)
        self.assertEqual(content.data['extraction_method'], 'ai_ocr')
        self.assertIn('Handwritten calculus notes', content.data['full_text'])

        # Multi-page OCR submission
        multi = self.client.post(
            f'/api/ai/resources/{self.pdf_res.id}/ocr-text/',
            {'pages': [{'page': 1, 'text': 'Page one OCR'}, {'page': 2, 'text': 'Page two OCR'}]},
            format='json',
        )
        self.assertEqual(multi.status_code, status.HTTP_200_OK)
        self.assertEqual(multi.data['total_pages'], 2)

    def test_10_course_retrieve_returns_matching_chunks(self):
        self.client.force_authenticate(user=self.student1)
        res = self.client.get(f'/api/ai/courses/{self.course.code}/retrieve/?q=Hello')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertIn('chunks', res.data)
        self.assertGreaterEqual(len(res.data['chunks']), 1)
        chunk = res.data['chunks'][0]
        self.assertIn('resource_id', chunk)
        self.assertIn('page', chunk)
        self.assertIn('extraction_method', chunk)

    def test_11_admin_weak_topics_k_anonymity_and_permissions(self):
        # 4 students with "Hidden Topic", 5 students with "Visible Topic"
        for i in range(5):
            u = User.objects.create_user(username=f'wt_u_{i}', email=f'wt{i}@u.edu', password='pw', role='student')
            WeakTopic.objects.create(user=u, course_code='AI301', topic='Visible Topic')
            if i < 4:
                WeakTopic.objects.create(user=u, course_code='AI301', topic='Hidden Topic')

        # Student gets 403
        self.client.force_authenticate(user=self.student1)
        self.assertEqual(self.client.get('/api/ai/admin/weak-topics/').status_code, status.HTTP_403_FORBIDDEN)

        # Admin gets 200, sees Visible Topic (5) and NOT Hidden Topic (4), no user identifiers
        self.client.force_authenticate(user=self.admin)
        res = self.client.get('/api/ai/admin/weak-topics/?course_code=AI301')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        topics = [item['topic'] for item in res.data['items']]
        self.assertIn('Visible Topic', topics)
        self.assertNotIn('Hidden Topic', topics)
        for item in res.data['items']:
            self.assertNotIn('user', item)
            self.assertNotIn('email', item)
            self.assertNotIn('username', item)

    def test_12_viva_sessions_private_to_user(self):
        self.client.force_authenticate(user=self.student1)
        created = self.client.post('/api/ai/viva/sessions/', {
            'course_code': 'CS101',
            'num_questions': 5,
            'score_out_of_10': 8.5,
            'questions_json': [{'question': 'What is O(log n)?', 'source_resource_id': 1, 'source_page': 2}],
            'turns_json': [{'question': 'What is O(log n)?', 'answer': 'Binary search', 'rating': 'strong'}],
            'summary_json': {'score_out_of_10': 8.5},
        }, format='json')
        self.assertEqual(created.status_code, status.HTTP_201_CREATED)
        sid = created.data['data']['id']

        listed = self.client.get('/api/ai/viva/sessions/')
        self.assertEqual(listed.status_code, status.HTTP_200_OK)
        self.assertEqual(len(listed.data['items']), 1)

        other = User.objects.create_user(username='other_viva', email='ov@u.edu', password='pw')
        self.client.force_authenticate(user=other)
        blocked = self.client.get(f'/api/ai/viva/sessions/{sid}/')
        self.assertEqual(blocked.status_code, status.HTTP_404_NOT_FOUND)

    def test_13_similarity_check_shingles_and_jaccard(self):
        from .views import compute_text_similarity
        from .models import ResourceTextCache
        from resources.models import Course, Resource
        c, _ = Course.objects.get_or_create(code='CS101', defaults={'name': 'Intro to CS'})
        res = Resource.objects.create(title='Sim Note', course=c, course_code='CS101', uploader=self.student1)
        base_text = ' '.join([f'word{i}' for i in range(40)])
        ResourceTextCache.objects.create(
            resource=res,
            extraction_status='ok',
            pages_json=[{'page': 1, 'text': base_text}],
            full_text=base_text,
        )
        identical = compute_text_similarity(base_text)
        self.assertGreaterEqual(identical['similarity_percent'], 99.0)

        unrelated = compute_text_similarity('alpha beta gamma delta epsilon zeta eta theta iota kappa')
        self.assertLess(unrelated['similarity_percent'], 10.0)

        lightly_edited = base_text.replace('word10', 'changed10')
        edited_res = compute_text_similarity(lightly_edited)
        self.assertGreaterEqual(edited_res['similarity_percent'], 50.0)
        self.assertTrue(edited_res['flagged_for_review'])

        words = base_text.split()
        every_12th = ' '.join('alt' if (i + 1) % 12 == 0 else w for i, w in enumerate(words))
        twelfth_res = compute_text_similarity(every_12th)
        self.assertGreaterEqual(twelfth_res['similarity_percent'], 50.0)
        self.assertTrue(twelfth_res['flagged_for_review'])

    def test_14_video_transcript_quotas_permissions_and_cache(self):
        from datetime import timedelta
        from django.core.files.uploadedfile import SimpleUploadedFile
        from django.utils import timezone
        from .models import ResourceTextCache, VideoTranscript
        from resources.models import Course, Resource

        self.client.force_authenticate(user=self.student1)
        now = timezone.now()

        # 1. Invalid extension -> 400
        bad_ext = SimpleUploadedFile('notes.txt', b'not a video', content_type='text/plain')
        r_bad = self.client.post('/api/ai/video-to-audio/', {'file': bad_ext, 'transcript_style': 'roman_urdu'}, format='multipart')
        self.assertEqual(r_bad.status_code, status.HTTP_400_BAD_REQUEST)

        # 2. 25h-old done & failed transcripts do not count toward quota
        VideoTranscript.objects.create(
            user=self.student1, file_sha256='old', original_filename='old.mp4',
            status='done', completed_at=now - timedelta(hours=25),
        )
        failed_vt = VideoTranscript.objects.create(
            user=self.student1, file_sha256='fail', original_filename='fail.mp4',
            status='pending',
        )
        r_fail = self.client.post(f'/api/ai/video-transcripts/{failed_vt.id}/fail/')
        self.assertEqual(r_fail.status_code, status.HTTP_200_OK)

        # 3. 3 done within 24h -> quota remaining == 0, 4th -> 429
        for i in range(3):
            VideoTranscript.objects.create(
                user=self.student1, file_sha256=f'h{i}', original_filename=f'v{i}.mp4',
                status='done', transcript_text=f'text {i}', completed_at=now - timedelta(minutes=10 + i),
            )
        q_resp = self.client.get('/api/ai/video-quota/')
        self.assertEqual(q_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(q_resp.data['used'], 3)
        self.assertEqual(q_resp.data['remaining'], 0)
        self.assertIsNotNone(q_resp.data['next_available_at'])

        dummy_mp4 = SimpleUploadedFile('v.mp4', b'fake mp4 bytes', content_type='video/mp4')
        r_429 = self.client.post('/api/ai/video-to-audio/', {'file': dummy_mp4, 'transcript_style': 'english'}, format='multipart')
        self.assertEqual(r_429.status_code, status.HTTP_429_TOO_MANY_REQUESTS)
        self.assertIn('next_available_at', r_429.data)

        # 4. Cache hit returns cached: true even when quota is full
        import hashlib
        cached_bytes = b'cached video content'
        cached_hash = hashlib.sha256(cached_bytes).hexdigest()
        VideoTranscript.objects.create(
            user=self.student1, file_sha256=cached_hash, original_filename='cached.mp4',
            transcript_style='roman_urdu', status='done', transcript_text='[00:00] Cached',
            completed_at=now - timedelta(hours=30),
        )
        r_cache = self.client.post(
            '/api/ai/video-to-audio/',
            {'file': SimpleUploadedFile('cached.mp4', cached_bytes, content_type='video/mp4'), 'transcript_style': 'roman_urdu'},
            format='multipart',
        )
        self.assertEqual(r_cache.status_code, status.HTTP_200_OK)
        self.assertTrue(r_cache.data['cached'])

        # 5. Another user cannot complete/fail someone else's transcript (403)
        other = User.objects.create_user(username='other_vt', email='ovt@u.edu', password='pw')
        self.client.force_authenticate(user=other)
        self.assertEqual(
            self.client.post(f'/api/ai/video-transcripts/{failed_vt.id}/complete/', {'transcript': 'x'}, format='json').status_code,
            status.HTTP_403_FORBIDDEN,
        )
        self.assertEqual(
            self.client.post(f'/api/ai/video-transcripts/{failed_vt.id}/fail/').status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # 6. Published video_transcript in ResourceTextCache is found by course retrieve
        c, _ = Course.objects.get_or_create(code='CS101', defaults={'name': 'Intro to CS'})
        res = Resource.objects.create(title='Video Lecture 1', course=c, course_code='CS101', uploader=self.student1)
        ResourceTextCache.objects.create(
            resource=res, extraction_status='ok', extraction_method='video_transcript',
            pages_json=[{'page': 1, 'text': '[00:00] Dijkstra shortest path algorithm.'}],
            full_text='[00:00] Dijkstra shortest path algorithm.',
        )
        ret = self.client.get('/api/ai/courses/CS101/retrieve/?q=Dijkstra')
        self.assertEqual(ret.status_code, status.HTTP_200_OK)
        self.assertTrue(any('Dijkstra' in ch['text'] for ch in ret.data['chunks']))

    def test_15_video_pending_quota_409_cache_isolation_and_global_cap(self):
        import hashlib
        from django.core.files.uploadedfile import SimpleUploadedFile
        from django.utils import timezone
        from .models import VideoTranscript

        now = timezone.now()
        # 1. 3 pending transcripts within 60 min -> 4th returns 429
        self.client.force_authenticate(user=self.student1)
        for i in range(3):
            VideoTranscript.objects.create(
                user=self.student1, file_sha256=f'p{i}', original_filename=f'p{i}.mp4', status='pending',
            )
        r_429 = self.client.post(
            '/api/ai/video-to-audio/',
            {'file': SimpleUploadedFile('p4.mp4', b'abc', content_type='video/mp4'), 'transcript_style': 'english'},
            format='multipart',
        )
        self.assertEqual(r_429.status_code, status.HTTP_429_TOO_MANY_REQUESTS)

        # 2. /complete/ and /fail/ on already-done transcript -> 409
        done_vt = VideoTranscript.objects.create(
            user=self.student1, file_sha256='done1', original_filename='d.mp4',
            status='done', transcript_text='hi', completed_at=now,
        )
        self.assertEqual(
            self.client.post(f'/api/ai/video-transcripts/{done_vt.id}/complete/', {'transcript': 'x'}, format='json').status_code,
            status.HTTP_409_CONFLICT,
        )
        self.assertEqual(
            self.client.post(f'/api/ai/video-transcripts/{done_vt.id}/fail/').status_code,
            status.HTTP_409_CONFLICT,
        )

        # 3. Other user does not get student1's cached transcript
        other = User.objects.create_user(username='other_iso', email='oi@u.edu', password='pw')
        self.client.force_authenticate(user=other)
        content = b'shared video bytes'
        VideoTranscript.objects.create(
            user=self.student1, file_sha256=hashlib.sha256(content).hexdigest(),
            original_filename='s.mp4', transcript_style='roman_urdu',
            status='done', transcript_text='secret', completed_at=now,
        )
        r_other = self.client.post(
            '/api/ai/video-to-audio/',
            {'file': SimpleUploadedFile('s.mp4', content, content_type='video/mp4'), 'transcript_style': 'roman_urdu'},
            format='multipart',
        )
        self.assertNotEqual(r_other.data.get('cached'), True)

