import logging
from django.db import transaction
from django.db.models import F, Q
from django.shortcuts import get_object_or_404
from rest_framework import generics, permissions, status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.response import Response
from rest_framework.views import APIView

from core_project.permissions import IsPlatformAdmin
from reports.models import Report, ReportStatus
from resources.models import Course, Resource

from .extractor import extract_raw_file_text, extract_resource_content
from .models import (
    AIErrorLog,
    AIStudyArtifact,
    AdminAIInsight,
    PracticeQuiz,
    QuizAttempt,
    ResourceTextCache,
    StudyPlan,
    StudyPlanItem,
    TutorMessage,
    TutorSession,
    WeakTopic,
    VivaSession,
)
from .serializers import (
    AIErrorLogSerializer,
    AIStudyArtifactSerializer,
    AdminAIInsightSerializer,
    PracticeQuizSerializer,
    QuizAttemptSerializer,
    StudyPlanItemSerializer,
    StudyPlanSerializer,
    TutorMessageSerializer,
    TutorSessionSerializer,
    WeakTopicSerializer,
    VivaSessionSerializer,
)

logger = logging.getLogger('ai_assistant')


def _anonymized_resource_meta(resource: Resource) -> dict:
    return {
        'id': resource.id,
        'title': resource.title,
        'description': resource.description,
        'course_code': resource.course_code or (resource.course.code if resource.course_id else ''),
        'department': resource.department,
        'semester': resource.semester,
        'resource_type': resource.resource_type,
        'average_rating': float(resource.average_rating),
        'download_count': resource.download_count,
    }


@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def resource_content_view(request, pk):
    """
    Returns anonymized extracted text (full or single page) for AI summarization,
    tutoring, translation, and quiz generation. Never returns uploader PII.
    """
    resource = get_object_or_404(Resource.objects.select_related('course'), pk=pk)
    cache = extract_resource_content(resource)
    page_param = request.query_params.get('page')
    pages = cache.pages_json or []

    selected_page = None
    if page_param and str(page_param).isdigit():
        page_num = int(page_param)
        selected_page = next((p for p in pages if p.get('page') == page_num), None)

    latest = resource.versions.order_by('-version_number').first()
    file_url = request.build_absolute_uri(latest.file.url) if (latest and latest.file) else ''

    return Response({
        'success': True,
        'resource': _anonymized_resource_meta(resource),
        'file_type': cache.file_type,
        'file_url': file_url,
        'total_pages': cache.total_pages,
        'extraction_status': cache.extraction_status,
        'extraction_method': cache.extraction_method,
        'pages': [selected_page] if selected_page is not None else pages,
        'full_text': selected_page.get('text', '') if selected_page is not None else cache.full_text,
    })


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def resource_ocr_text_view(request, pk):
    """Store AI-transcribed OCR text for a resource (uploader or admin only)."""
    from core_project.permissions import is_platform_admin
    from .extractor import _chunk_text_to_pages

    resource = get_object_or_404(Resource, pk=pk)
    if resource.uploader != request.user and not is_platform_admin(request.user):
        return Response({'detail': 'Only the uploader or an admin can submit OCR text.'}, status=status.HTTP_403_FORBIDDEN)

    raw_pages = request.data.get('pages')
    text = (request.data.get('text') or '').strip()
    if isinstance(raw_pages, list) and raw_pages:
        pages_json = [
            {'page': int(p.get('page', idx + 1)), 'text': str(p.get('text', '')).strip()}
            for idx, p in enumerate(raw_pages)
            if isinstance(p, dict) and str(p.get('text', '')).strip()
        ]
        if not text:
            text = '\n\n'.join(f"[Page {p['page']}]\n{p['text']}" for p in pages_json)
    else:
        pages_json = _chunk_text_to_pages(text, chunk_size=3000)

    if not text or not pages_json:
        return Response({'detail': 'OCR text is required.'}, status=status.HTTP_400_BAD_REQUEST)

    latest = resource.versions.order_by('-version_number').first()
    cache, _ = ResourceTextCache.objects.update_or_create(
        resource=resource,
        defaults={
            'file_hash': latest.file_hash if latest else '',
            'file_type': latest.file_type if latest else '',
            'full_text': text[:80000],
            'pages_json': pages_json,
            'total_pages': len(pages_json),
            'extraction_status': 'ok',
            'extraction_method': 'ai_ocr',
        },
    )
    return Response({'success': True, 'extraction_method': cache.extraction_method, 'total_pages': cache.total_pages})


class ResourceArtifactListCreateView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk):
        resource = get_object_or_404(Resource, pk=pk)
        qs = AIStudyArtifact.objects.filter(
            resource=resource,
        ).filter(Q(user=request.user) | Q(is_shared=True))

        artifact_type = request.query_params.get('artifact_type')
        language = request.query_params.get('language')
        page = request.query_params.get('page_number')
        if artifact_type:
            qs = qs.filter(artifact_type=artifact_type)
        if language:
            qs = qs.filter(language=language)
        if page and str(page).isdigit():
            qs = qs.filter(page_number=int(page))

        serializer = AIStudyArtifactSerializer(qs, many=True)
        return Response({'success': True, 'data': serializer.data})

    def post(self, request, pk):
        resource = get_object_or_404(Resource, pk=pk)
        payload = request.data.copy() if hasattr(request.data, 'copy') else dict(request.data)
        payload['resource'] = resource.id
        payload.setdefault('course_code', resource.course_code)

        serializer = AIStudyArtifactSerializer(data=payload)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        artifact, _ = AIStudyArtifact.objects.update_or_create(
            user=request.user,
            resource=resource,
            artifact_type=data['artifact_type'],
            language=data.get('language', 'en'),
            page_number=data.get('page_number'),
            defaults={
                'course_code': data.get('course_code', resource.course_code),
                'title': data.get('title', resource.title),
                'content_text': data.get('content_text', ''),
                'content_json': data.get('content_json', {}),
                'is_shared': False,
            },
        )
        return Response(
            {'success': True, 'data': AIStudyArtifactSerializer(artifact).data},
            status=status.HTTP_201_CREATED,
        )


@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def course_past_papers_context_view(request, course_code):
    """
    Aggregates anonymized extracted text across past papers and lecture notes
    for the requested course code to power Exam Pattern & High-Yield Topic Radar.
    """
    code = course_code.strip().upper()
    resources = Resource.objects.filter(
        Q(course_code__iexact=code) | Q(course__code__iexact=code)
    ).order_by('-created_at')[:12]

    papers_context = []
    for res in resources:
        cache = extract_resource_content(res)
        papers_context.append({
            **_anonymized_resource_meta(res),
            'excerpt': (cache.full_text or res.description or '')[:3500],
        })

    cached_radar = AIStudyArtifact.objects.filter(
        user=request.user,
        course_code__iexact=code,
        artifact_type=AIStudyArtifact.ArtifactType.EXAM_PATTERN,
    ).first()

    return Response({
        'success': True,
        'course_code': code,
        'resources': papers_context,
        'cached_radar': AIStudyArtifactSerializer(cached_radar).data if cached_radar else None,
    })


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def save_course_exam_pattern_view(request, course_code):
    code = course_code.strip().upper()
    artifact, _ = AIStudyArtifact.objects.update_or_create(
        user=request.user,
        resource=None,
        course_code=code,
        artifact_type=AIStudyArtifact.ArtifactType.EXAM_PATTERN,
        language=request.data.get('language', 'en'),
        page_number=None,
        defaults={
            'title': f'{code} Exam Pattern Radar',
            'content_text': request.data.get('content_text', ''),
            'content_json': request.data.get('content_json', {}),
            'is_shared': False,
        },
    )
    return Response({'success': True, 'data': AIStudyArtifactSerializer(artifact).data}, status=status.HTTP_201_CREATED)


@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def course_retrieve_view(request, course_code):
    """Retrieve top matching page-level text chunks across all resources of a course."""
    import re
    query = (request.query_params.get('q') or '').strip()
    terms = [t.lower() for t in re.findall(r'\w+', query) if len(t) > 1]

    from django.db.models import Q
    course_obj = Course.objects.filter(Q(code__iexact=course_code) | Q(name__iexact=course_code)).first()
    resolved_code = course_obj.code if course_obj else course_code

    resources = (
        Resource.objects.filter(course_code__iexact=resolved_code)
        .select_related('course')
        .prefetch_related('versions')
    )
    scored_chunks = []
    for res in resources:
        cache = extract_resource_content(res)
        latest = res.versions.order_by('-version_number').first()
        ver_num = latest.version_number if latest else 1
        for p in (cache.pages_json or []):
            page_text = (p.get('text') or '').strip()
            if not page_text:
                continue
            lower_text = page_text.lower()
            score = sum(lower_text.count(t) for t in terms) if terms else 1
            if not terms or score > 0:
                scored_chunks.append({
                    'score': score,
                    'resource_id': res.id,
                    'resource_title': res.title,
                    'version': ver_num,
                    'page': p.get('page', 1),
                    'text': page_text[:2000],
                    'extraction_method': cache.extraction_method,
                })

    scored_chunks.sort(key=lambda c: c['score'], reverse=True)
    selected = []
    total_chars = 0
    for c in scored_chunks[:8]:
        if total_chars + len(c['text']) > 12000 and selected:
            break
        total_chars += len(c['text'])
        c_out = {k: v for k, v in c.items() if k != 'score'}
        selected.append(c_out)

    return Response({'success': True, 'course_code': course_code.upper(), 'chunks': selected})


@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated, IsPlatformAdmin])
def admin_weak_topics_report_view(request):
    """Anonymous course-level weak-topic report for admins (k-anonymity >= 5)."""
    from django.db.models import Count

    course_code = (request.query_params.get('course_code') or '').strip()
    qs = WeakTopic.objects.all()
    if course_code:
        qs = qs.filter(course_code__iexact=course_code)

    total_students = qs.values('user_id').distinct().count()
    aggregated = (
        qs.values('course_code', 'topic')
        .annotate(student_count=Count('user_id', distinct=True))
        .filter(student_count__gte=5)
        .order_by('-student_count', 'course_code', 'topic')
    )

    items = [
        {
            'course_code': row['course_code'],
            'topic': row['topic'],
            'student_count': row['student_count'],
            'percentage': round((row['student_count'] / total_students) * 100, 1) if total_students else 0.0,
        }
        for row in aggregated
    ]
    return Response({'success': True, 'total_opt_in_students': total_students, 'items': items})


@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def ai_search_context_view(request):
    """
    Returns anonymized catalog summaries & excerpts for Firebase AI semantic ranking.
    """
    resources = Resource.objects.select_related('course').order_by('-average_rating', '-download_count')[:40]
    items = []
    for res in resources:
        cache = ResourceTextCache.objects.filter(resource=res).first()
        snippet = ''
        if cache and cache.full_text:
            snippet = cache.full_text[:400]
        items.append({
            **_anonymized_resource_meta(res),
            'snippet': snippet,
        })
    return Response({'success': True, 'items': items})


def _word_shingles(text: str, k: int = 5) -> set:
    import re
    words = re.findall(r'\w+', (text or '').lower())
    if len(words) < k:
        return {' '.join(words)} if words else set()
    return {' '.join(words[i:i + k]) for i in range(len(words) - k + 1)}


def compute_text_similarity(text: str, exclude_resource_id=None) -> dict:
    from .models import ResourceTextCache
    upload_shingles = _word_shingles(text, k=5)
    if not upload_shingles:
        return {'similarity_percent': 0.0, 'matches': []}
    matches = []
    caches = ResourceTextCache.objects.select_related('resource').all()
    if exclude_resource_id is not None:
        caches = caches.exclude(resource_id=exclude_resource_id)
    for cache in caches:
        target_text = cache.full_text or ''
        target_shingles = _word_shingles(target_text, k=5)
        if not target_shingles:
            continue
        inter = upload_shingles & target_shingles
        if not inter:
            continue
        pct = round((len(inter) / len(upload_shingles)) * 100.0, 1)
        if pct > 0:
            sections = []
            for p in (cache.pages_json or []):
                p_text = p.get('text') or ''
                p_shingles = _word_shingles(p_text, k=5)
                overlap = p_shingles & upload_shingles
                if overlap:
                    first_shingle = next(iter(overlap))
                    idx = p_text.lower().find(first_shingle)
                    if idx != -1:
                        start = max(0, idx - 60)
                        end = min(len(p_text), idx + len(first_shingle) + 140)
                        excerpt = p_text[start:end].strip()
                    else:
                        excerpt = p_text[:200].strip()
                    sections.append({
                        'source_page': p.get('page', 1),
                        'snippet': excerpt,
                    })
            matches.append({
                'resource_id': cache.resource_id,
                'resource_title': cache.resource.title if cache.resource else '',
                'similarity_percent': pct,
                'sections': sections[:5],
            })
    matches.sort(key=lambda m: m['similarity_percent'], reverse=True)
    top_pct = matches[0]['similarity_percent'] if matches else 0.0
    return {
        'similarity_percent': top_pct,
        'flagged_for_review': top_pct >= 50.0,
        'matches': matches[:5],
    }


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def extract_upload_view(request):
    """Extract text from an ad-hoc uploaded file for AI Tutor analysis."""
    import os
    import tempfile

    uploaded = request.FILES.get('file')
    if not uploaded:
        return Response({'error': 'No file provided.'}, status=status.HTTP_400_BAD_REQUEST)

    max_size = 20 * 1024 * 1024
    if uploaded.size > max_size:
        return Response({'error': 'File size exceeds the 20MB limit.'}, status=status.HTTP_400_BAD_REQUEST)

    allowed_extensions = {'.pdf', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.txt', '.md', '.csv'}
    suffix = os.path.splitext(uploaded.name or '')[1].lower()
    if suffix not in allowed_extensions:
        return Response({'error': f'Unsupported file type: {suffix}'}, status=status.HTTP_400_BAD_REQUEST)

    tmp_path = None
    try:
        import hashlib
        import re
        from resources.models import ResourceVersion

        sha256 = hashlib.sha256()
        with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
            for chunk in uploaded.chunks():
                sha256.update(chunk)
                tmp.write(chunk)
            tmp_path = tmp.name
        file_hash = sha256.hexdigest()
        is_duplicate = ResourceVersion.objects.filter(file_hash=file_hash).exists()

        result = extract_raw_file_text(tmp_path, uploaded.name or 'document')
        full_text = result.get('full_text') or ''

        pii_patterns = [
            ('CNIC', re.compile(r'(?<!\d)(?:\d{5}-\d{7}-\d|\d{13})(?!\d)')),
            ('Phone Number', re.compile(r'(?<!\d)(?:\+92[\s-]?|0)3\d{2}[\s-]?\d{7}(?!\d)')),
            ('Email Address', re.compile(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b')),
        ]
        pii_findings = []
        seen = set()
        page_blocks = re.split(r'\[Page\s+(\d+)\]', full_text)
        if len(page_blocks) > 1:
            for i in range(1, len(page_blocks), 2):
                page_num = int(page_blocks[i])
                block_text = page_blocks[i + 1] if i + 1 < len(page_blocks) else ''
                for label, pat in pii_patterns:
                    if pat.search(block_text) and (label, page_num) not in seen:
                        seen.add((label, page_num))
                        pii_findings.append({'type': label, 'page': page_num})
        else:
            for label, pat in pii_patterns:
                if pat.search(full_text):
                    pii_findings.append({'type': label, 'page': 1})

        similarity = compute_text_similarity(full_text)
        return Response({
            'success': True,
            'is_duplicate': is_duplicate,
            'pii_findings': pii_findings,
            'similarity': similarity,
            **result,
        })
    finally:
        if tmp_path and os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass


# -------------------------------------------------------------
# Private Tutor & Portal Helpdesk Sessions
# -------------------------------------------------------------
class TutorSessionListCreateView(generics.ListCreateAPIView):
    serializer_class = TutorSessionSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        qs = TutorSession.objects.filter(user=self.request.user).prefetch_related('messages')
        mode = self.request.query_params.get('mode')
        if mode:
            qs = qs.filter(mode=mode)
        return qs

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)


class TutorSessionDetailView(generics.RetrieveDestroyAPIView):
    serializer_class = TutorSessionSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return TutorSession.objects.filter(user=self.request.user).prefetch_related('messages')


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def tutor_session_add_message_view(request, pk):
    session = get_object_or_404(TutorSession, pk=pk, user=request.user)
    serializer = TutorMessageSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    msg = serializer.save(session=session)
    if request.data.get('language'):
        session.language = request.data['language']
    session.save(update_fields=['language', 'updated_at'])
    return Response({'success': True, 'data': TutorMessageSerializer(msg).data}, status=status.HTTP_201_CREATED)


# -------------------------------------------------------------
# Private Practice Quizzes & Opt-in Weak Topics
# -------------------------------------------------------------
class PracticeQuizListCreateView(generics.ListCreateAPIView):
    serializer_class = PracticeQuizSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return PracticeQuiz.objects.filter(user=self.request.user).prefetch_related('attempts')

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)


class PracticeQuizDetailView(generics.RetrieveDestroyAPIView):
    serializer_class = PracticeQuizSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return PracticeQuiz.objects.filter(user=self.request.user).prefetch_related('attempts')


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def quiz_submit_attempt_view(request, pk):
    quiz = get_object_or_404(PracticeQuiz, pk=pk, user=request.user)
    serializer = QuizAttemptSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    attempt = serializer.save(quiz=quiz, user=request.user)

    # Strictly update WeakTopic ONLY when the user explicitly opted in on this quiz or request
    should_track = bool(request.data.get('track_weak_topics', quiz.track_weak_topics))
    weak_topics_input = request.data.get('weak_topics') or []
    if should_track and isinstance(weak_topics_input, list):
        for wt in weak_topics_input:
            topic_name = str(wt.get('topic', '')).strip()[:200] if isinstance(wt, dict) else str(wt).strip()[:200]
            feedback = str(wt.get('feedback', '')).strip() if isinstance(wt, dict) else ''
            if not topic_name:
                continue
            obj, created = WeakTopic.objects.get_or_create(
                user=request.user,
                course_code=quiz.course_code or 'GENERAL',
                topic=topic_name,
                defaults={'miss_count': 1, 'last_feedback': feedback, 'is_resolved': False},
            )
            if not created:
                WeakTopic.objects.filter(pk=obj.pk).update(
                    miss_count=F('miss_count') + 1,
                    last_feedback=feedback or obj.last_feedback,
                    is_resolved=False,
                )

    return Response({'success': True, 'data': QuizAttemptSerializer(attempt).data}, status=status.HTTP_201_CREATED)


class WeakTopicListView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        topics = WeakTopic.objects.filter(user=request.user)
        return Response({'success': True, 'data': WeakTopicSerializer(topics, many=True).data})

    def delete(self, request):
        WeakTopic.objects.filter(user=request.user).delete()
        return Response({'success': True, 'message': 'Weak topics cleared.'})


@api_view(['POST', 'DELETE'])
@permission_classes([permissions.IsAuthenticated])
def weak_topic_detail_view(request, pk):
    topic = get_object_or_404(WeakTopic, pk=pk, user=request.user)
    if request.method == 'DELETE':
        topic.delete()
        return Response({'success': True})
    topic.is_resolved = not topic.is_resolved
    topic.save(update_fields=['is_resolved', 'updated_at'])
    return Response({'success': True, 'data': WeakTopicSerializer(topic).data})


# -------------------------------------------------------------
# Private AI Study Planner
# -------------------------------------------------------------
class StudyPlanListCreateView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        plans = StudyPlan.objects.filter(user=request.user).prefetch_related('items')
        return Response({'success': True, 'data': StudyPlanSerializer(plans, many=True).data})

    def post(self, request):
        plan_serializer = StudyPlanSerializer(data=request.data)
        plan_serializer.is_valid(raise_exception=True)
        raw_items = request.data.get('items') or []

        with transaction.atomic():
            plan = plan_serializer.save(user=request.user)
            for item in raw_items:
                if not isinstance(item, dict):
                    continue
                item_ser = StudyPlanItemSerializer(data=item)
                if item_ser.is_valid():
                    item_ser.save(plan=plan)

        plan.refresh_from_db()
        return Response({'success': True, 'data': StudyPlanSerializer(plan).data}, status=status.HTTP_201_CREATED)


@api_view(['DELETE'])
@permission_classes([permissions.IsAuthenticated])
def study_plan_delete_view(request, pk):
    plan = get_object_or_404(StudyPlan, pk=pk, user=request.user)
    plan.delete()
    return Response({'success': True})


@api_view(['PATCH'])
@permission_classes([permissions.IsAuthenticated])
def study_plan_item_toggle_view(request, pk):
    item = get_object_or_404(StudyPlanItem, pk=pk, plan__user=request.user)
    is_completed = request.data.get('is_completed')
    item.is_completed = bool(is_completed) if is_completed is not None else not item.is_completed
    item.save(update_fields=['is_completed'])
    return Response({'success': True, 'data': StudyPlanItemSerializer(item).data})


# -------------------------------------------------------------
# Admin-Only AI Insights (Report Triage & Catalog Audit)
# -------------------------------------------------------------
@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated, IsPlatformAdmin])
def admin_moderation_context_view(request):
    reports = Report.objects.filter(status=ReportStatus.PENDING).select_related('resource').order_by('-created_at')
    items = []
    for rep in reports:
        cache = extract_resource_content(rep.resource)
        insight = AdminAIInsight.objects.filter(report=rep).first()
        items.append({
            'report_id': rep.id,
            'reason': rep.reason,
            'details': rep.details or rep.description,
            'resource': _anonymized_resource_meta(rep.resource),
            'extraction_status': cache.extraction_status,
            'text_excerpt': (cache.full_text or '')[:3500],
            'insight': AdminAIInsightSerializer(insight).data if insight else None,
        })
    return Response({'success': True, 'items': items})





@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated, IsPlatformAdmin])
def admin_save_report_insight_view(request, report_id):
    report = get_object_or_404(Report, pk=report_id)
    insight, _ = AdminAIInsight.objects.update_or_create(
        report=report,
        defaults={
            'kind': AdminAIInsight.InsightKind.REPORT_TRIAGE,
            'resource': None,
            'severity': str(request.data.get('severity', 'medium'))[:20],
            'recommended_action': str(request.data.get('recommended_action', 'review'))[:50],
            'summary': str(request.data.get('summary', '')),
            'draft_admin_note': str(request.data.get('draft_admin_note', '')),
            'analyzed_by': request.user,
        },
    )
    if request.data.get('apply_note') and insight.draft_admin_note:
        report.admin_notes = insight.draft_admin_note
        report.save(update_fields=['admin_notes', 'updated_at'])
        insight.applied = True
        insight.save(update_fields=['applied'])

    return Response({'success': True, 'data': AdminAIInsightSerializer(insight).data}, status=status.HTTP_201_CREATED)


@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated, IsPlatformAdmin])
def admin_catalog_audit_context_view(request):
    resources = Resource.objects.select_related('course').order_by('-created_at')[:40]
    items = []
    for res in resources:
        cache = extract_resource_content(res)
        insight = AdminAIInsight.objects.filter(resource=res, kind=AdminAIInsight.InsightKind.CATALOG_AUDIT).first()
        items.append({
            'resource': _anonymized_resource_meta(res),
            'extraction_status': cache.extraction_status,
            'text_excerpt': (cache.full_text or '')[:2000],
            'insight': AdminAIInsightSerializer(insight).data if insight else None,
        })
    return Response({'success': True, 'items': items})





@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated, IsPlatformAdmin])
def admin_save_catalog_audit_view(request, resource_id):
    resource = get_object_or_404(Resource, pk=resource_id)
    insight, _ = AdminAIInsight.objects.update_or_create(
        resource=resource,
        kind=AdminAIInsight.InsightKind.CATALOG_AUDIT,
        defaults={
            'report': None,
            'severity': str(request.data.get('severity', 'low'))[:20],
            'recommended_action': str(request.data.get('recommended_action', 'update_metadata'))[:50],
            'summary': str(request.data.get('summary', '')),
            'suggested_department': str(request.data.get('suggested_department', ''))[:100],
            'suggested_semester': str(request.data.get('suggested_semester', ''))[:50],
            'suggested_course_code': str(request.data.get('suggested_course_code', ''))[:50].upper(),
            'suggested_description': str(request.data.get('suggested_description', '')),
            'suggested_tags_json': request.data.get('suggested_tags_json') or [],
            'applied': False,
            'analyzed_by': request.user,
        },
    )
    return Response({'success': True, 'data': AdminAIInsightSerializer(insight).data}, status=status.HTTP_201_CREATED)


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated, IsPlatformAdmin])
def admin_apply_catalog_audit_view(request, resource_id):
    resource = get_object_or_404(Resource, pk=resource_id)
    insight = get_object_or_404(
        AdminAIInsight,
        resource=resource,
        kind=AdminAIInsight.InsightKind.CATALOG_AUDIT,
    )
    if insight.suggested_department:
        resource.department = insight.suggested_department
    if insight.suggested_semester:
        resource.semester = insight.suggested_semester
    if insight.suggested_course_code:
        code = insight.suggested_course_code.strip().upper()
        course_obj, _ = Course.objects.get_or_create(
            code=code,
            defaults={'name': f'Course {code}', 'department': resource.department},
        )
        resource.course = course_obj
        resource.course_code = course_obj.code
        resource.subject_code = course_obj.code
    if insight.suggested_description and not resource.description.strip():
        resource.description = insight.suggested_description
    resource.save()

    insight.applied = True
    insight.save(update_fields=['applied'])

    return Response({
        'success': True,
        'resource': _anonymized_resource_meta(resource),
        'insight': AdminAIInsightSerializer(insight).data,
    })


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def ai_report_error_log_view(request):
    context_tag = str(request.data.get('context_tag', 'VaultAI'))[:100].strip() or 'VaultAI'
    platform = str(request.data.get('platform', ''))[:40].strip()
    error_message = str(request.data.get('error_message', '')).strip()[:2000]
    stack_trace = str(request.data.get('stack_trace', '')).strip()[:4000]

    if not error_message:
        return Response({'success': False, 'message': 'error_message is required.'}, status=status.HTTP_400_BAD_REQUEST)

    entry = AIErrorLog.objects.create(
        user=request.user,
        context_tag=context_tag,
        platform=platform,
        error_message=error_message,
        stack_trace=stack_trace,
    )
    logger.error(
        'Client AI error [%s] user_id=%s platform=%s: %s',
        context_tag,
        request.user.id,
        platform or 'unknown',
        error_message,
    )
    return Response({'success': True, 'data': AIErrorLogSerializer(entry).data}, status=status.HTTP_201_CREATED)


@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated, IsPlatformAdmin])
def admin_error_logs_view(request):
    logs = AIErrorLog.objects.select_related('user').order_by('-created_at')[:40]
    return Response({'success': True, 'items': AIErrorLogSerializer(logs, many=True).data})


@api_view(['GET', 'POST'])
@permission_classes([permissions.IsAuthenticated])
def viva_sessions_view(request):
    if request.method == 'GET':
        qs = VivaSession.objects.filter(user=request.user).order_by('-updated_at')[:30]
        return Response({'success': True, 'items': VivaSessionSerializer(qs, many=True).data})
    serializer = VivaSessionSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    session = serializer.save(user=request.user)
    return Response({'success': True, 'data': VivaSessionSerializer(session).data}, status=status.HTTP_201_CREATED)


@api_view(['GET', 'PATCH', 'DELETE'])
@permission_classes([permissions.IsAuthenticated])
def viva_session_detail_view(request, pk):
    session = VivaSession.objects.filter(pk=pk, user=request.user).first()
    if not session:
        return Response({'detail': 'Viva session not found.'}, status=status.HTTP_404_NOT_FOUND)
    if request.method == 'GET':
        return Response({'success': True, 'data': VivaSessionSerializer(session).data})
    if request.method == 'PATCH':
        serializer = VivaSessionSerializer(session, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response({'success': True, 'data': VivaSessionSerializer(session).data})
    session.delete()
    return Response(status=status.HTTP_204_NO_CONTENT)


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def split_audio_view(request):
    """Split long audio into valid 10-minute segments using ffmpeg."""
    import base64
    import os
    import shutil
    import subprocess
    import tempfile

    uploaded = request.FILES.get('file')
    if not uploaded:
        return Response({'detail': 'No audio file provided.'}, status=status.HTTP_400_BAD_REQUEST)
    ext = os.path.splitext(uploaded.name or '')[1].lower()
    if ext not in {'.m4a', '.mp3', '.wav', '.aac', '.ogg'}:
        return Response({'detail': 'Unsupported audio format.'}, status=status.HTTP_400_BAD_REQUEST)

    ffmpeg_bin = shutil.which('ffmpeg')
    if not ffmpeg_bin:
        raw = uploaded.read()
        return Response({'segments': [base64.b64encode(raw).decode('ascii')]})

    with tempfile.TemporaryDirectory() as tmpdir:
        in_path = os.path.join(tmpdir, f'input{ext}')
        with open(in_path, 'wb') as f:
            for chunk in uploaded.chunks():
                f.write(chunk)
        out_pattern = os.path.join(tmpdir, f'part_%03d{ext}')
        try:
            subprocess.run(
                [ffmpeg_bin, '-y', '-i', in_path, '-f', 'segment', '-segment_time', '600', '-c', 'copy', out_pattern],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception as exc:
            return Response({'detail': f'Audio splitting failed: {exc}'}, status=status.HTTP_400_BAD_REQUEST)
        segments = []
        for fname in sorted(os.listdir(tmpdir)):
            if fname.startswith('part_'):
                with open(os.path.join(tmpdir, fname), 'rb') as pf:
                    segments.append(base64.b64encode(pf.read()).decode('ascii'))
        return Response({'segments': segments})

