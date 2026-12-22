"""Module resources/extra_views.py: backend logic for Student Content Hub."""
from django.db.models import Count, Q, Sum
from django.shortcuts import get_object_or_404
from rest_framework import permissions, status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.pagination import PageNumberPagination
from rest_framework.response import Response

from .models import Course, NoteRequest, NoteRequestVote, Notification, PointEvent


# @endpoint API view handler
@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def my_notifications_view(request):
    qs = Notification.objects.filter(user=request.user).order_by('-created_at')
    paginator = PageNumberPagination()
    paginator.page_size = 20
    page = paginator.paginate_queryset(qs, request)
    items = [
        {
            'id': n.id,
            'type': n.type,
            'message': n.message,
            'link_type': n.link_type,
            'link_id': n.link_id,
            'is_read': n.is_read,
            'created_at': n.created_at.isoformat(),
        }
        for n in page
    ]
    return paginator.get_paginated_response(items)


# @endpoint API view handler
@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def unread_notifications_count_view(request):
    count = Notification.objects.filter(user=request.user, is_read=False).count()
    return Response({'unread_count': count})


# @endpoint API view handler
@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def mark_notification_read_view(request, pk):
    notif = get_object_or_404(Notification, pk=pk, user=request.user)
    notif.is_read = True
    notif.save(update_fields=['is_read'])
    return Response({'success': True, 'id': notif.id, 'is_read': True})


# @endpoint API view handler
@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def mark_all_notifications_read_view(request):
    Notification.objects.filter(user=request.user, is_read=False).update(is_read=True)
    return Response({'success': True})


def _serialize_note_request(nr: NoteRequest, user=None):
    return {
        'id': nr.id,
        'requester_id': nr.requester_id,
        'requester_name': nr.requester.username,
        'course_code': nr.course.code,
        'course_name': nr.course.name,
        'department': nr.course.department,
        'resource_type': nr.resource_type,
        'description': nr.description,
        'status': nr.status,
        'fulfilled_resource_id': nr.fulfilled_resource_id,
        'vote_count': nr.votes.count(),
        'has_voted': nr.votes.filter(user=user).exists() if (user and user.is_authenticated) else False,
        'created_at': nr.created_at.isoformat(),
    }


# @endpoint API view handler
@api_view(['GET', 'POST'])
@permission_classes([permissions.IsAuthenticated])
def note_requests_list_create_view(request):
    if request.method == 'GET':
        qs = NoteRequest.objects.select_related('course', 'requester').prefetch_related('votes').all()
        dept = (request.query_params.get('department') or '').strip()
        course_code = (request.query_params.get('course_code') or '').strip()
        req_status = (request.query_params.get('status') or 'open').strip()
        if req_status:
            qs = qs.filter(status=req_status)
        if dept:
            qs = qs.filter(course__department__iexact=dept)
        if course_code:
            qs = qs.filter(course__code__iexact=course_code)
        return Response({'results': [_serialize_note_request(nr, request.user) for nr in qs[:100]]})

    # POST
    raw_course = (request.data.get('course_code') or request.data.get('course_name') or '').strip()
    if not raw_course:
        return Response({'detail': 'Course is required.'}, status=status.HTTP_400_BAD_REQUEST)
    course = Course.objects.filter(Q(code__iexact=raw_course) | Q(name__iexact=raw_course)).first()
    if not course:
        import re
        if sum(c.isalpha() for c in raw_course) < 3:
            return Response(
                {'detail': 'Course name must have at least 3 letters.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        words = [w for w in re.split(r'\s+', raw_course) if w and w[0].isalnum()]
        initials = ''.join(w[0].upper() for w in words[:3]) or 'CRS'
        if len(initials) == 1:
            initials = (words[0][:2].upper() if len(words[0]) >= 2 else f"{initials}C")
        num = 101
        candidate = f"{initials}{num}"
        while Course.objects.filter(code__iexact=candidate).exists():
            num += 1
            candidate = f"{initials}{num}"
        course = Course.objects.create(code=candidate, name=raw_course)

    rtype = (request.data.get('resource_type') or 'lecture_note').strip()
    allowed_types = {'lecture_note', 'past_paper', 'assignment', 'syllabus'}
    if rtype not in allowed_types:
        return Response(
            {'detail': f'Invalid resource_type. Must be one of: {", ".join(sorted(allowed_types))}.'},
            status=status.HTTP_400_BAD_REQUEST,
        )
    desc = (request.data.get('description') or '').strip()

    existing = NoteRequest.objects.filter(course=course, resource_type=rtype, status='open').first()
    if existing:
        return Response(
            {'already_exists': True, 'request': _serialize_note_request(existing, request.user)},
            status=status.HTTP_200_OK,
        )

    nr = NoteRequest.objects.create(
        requester=request.user,
        course=course,
        resource_type=rtype,
        description=desc,
    )
    return Response(
        {'already_exists': False, 'request': _serialize_note_request(nr, request.user)},
        status=status.HTTP_201_CREATED,
    )


# @endpoint POST /api/note-requests/<id>/vote/: Upvote an open note request (blocks self-vote & duplicate vote)
@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def note_request_vote_view(request, pk):
    nr = get_object_or_404(NoteRequest, pk=pk)
    if nr.requester == request.user:
        return Response({'detail': 'You cannot vote on your own request.'}, status=status.HTTP_403_FORBIDDEN)
    _, created = NoteRequestVote.objects.get_or_create(request=nr, user=request.user)
    if not created:
        return Response({'detail': 'You have already voted for this request.'}, status=status.HTTP_409_CONFLICT)
    return Response({'success': True, 'vote_count': nr.votes.count()})


# @endpoint API view handler
@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def note_request_close_view(request, pk):
    nr = get_object_or_404(NoteRequest, pk=pk)
    if nr.requester != request.user:
        return Response({'detail': 'Only the requester can close this request.'}, status=status.HTTP_403_FORBIDDEN)
    nr.status = 'closed'
    nr.save(update_fields=['status'])
    return Response({'success': True, 'status': nr.status})


# @endpoint API view handler
@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def note_request_reopen_view(request, pk):
    nr = get_object_or_404(NoteRequest, pk=pk)
    if nr.requester != request.user:
        return Response({'detail': 'Only the requester can reopen this request.'}, status=status.HTTP_403_FORBIDDEN)
    nr.status = 'open'
    nr.fulfilled_resource = None
    nr.save(update_fields=['status', 'fulfilled_resource'])
    return Response({'success': True, 'status': nr.status})


# @endpoint API view handler
@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def my_points_view(request):
    total = PointEvent.objects.filter(user=request.user).aggregate(total=Sum('points'))['total'] or 0
    events = [
        {
            'id': e.id,
            'reason': e.reason,
            'points': e.points,
            'resource_id': e.resource_id,
            'created_at': e.created_at.isoformat(),
        }
        for e in PointEvent.objects.filter(user=request.user)[:30]
    ]
    return Response({'total_points': total, 'events': events})


# @endpoint GET /api/points/leaderboard/: Return top 10 contributors per department
@api_view(['GET'])
@permission_classes([permissions.IsAuthenticated])
def points_leaderboard_view(request):
    dept = (request.query_params.get('department') or '').strip()
    qs = PointEvent.objects.values('user_id', 'user__username', 'user__first_name', 'user__last_name')
    if dept:
        qs = qs.filter(user__department__iexact=dept)
    rows = qs.annotate(total_points=Sum('points')).order_by('-total_points')[:10]
    leaders = [
        {
            'name': (f"{r['user__first_name']} {r['user__last_name']}".strip() or r['user__username']),
            'points': r['total_points'] or 0,
        }
        for r in rows
    ]
    return Response({'department': dept or 'All', 'leaders': leaders})

