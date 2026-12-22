"""Module ratings/tests.py: backend logic for Student Content Hub."""
from django.test import TestCase
from django.contrib.auth import get_user_model
from rest_framework.test import APIClient
from rest_framework import status
from resources.models import Course, Resource
from ratings.models import Rating

User = get_user_model()


class RatingTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user1 = User.objects.create_user(
            username='student_rater1',
            email='rater1@university.edu',
            password='Password123!',
            department='Computer Science',
            semester='Semester 1'
        )
        self.user2 = User.objects.create_user(
            username='student_rater2',
            email='rater2@university.edu',
            password='Password123!',
            department='Computer Science',
            semester='Semester 1'
        )
        self.course = Course.objects.create(code='CS101', name='Computer Science 101')
        self.resource = Resource.objects.create(
            title='Sample Resource',
            course=self.course,
            course_code='CS101',
            department='Computer Science',
            semester='Semester 1',
            uploader=self.user1
        )

    def test_01_submit_rating_success(self):
        self.client.force_authenticate(user=self.user2)
        res = self.client.post('/api/ratings/', {
            'resource': self.resource.id,
            'score': 5,
            'comment': 'Exceptional study material!'
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED)
        self.assertTrue(res.data['success'])
        
        # Verify rating in database and resource average updated
        self.resource.refresh_from_db()
        self.assertEqual(self.resource.total_ratings, 1)
        self.assertEqual(float(self.resource.average_rating), 5.0)

    def test_02_update_existing_rating(self):
        self.client.force_authenticate(user=self.user2)
        # First rating: 5
        self.client.post('/api/ratings/', {
            'resource': self.resource.id,
            'score': 5,
            'comment': 'Good'
        }, format='json')

        # User updates rating to 3
        update_res = self.client.post('/api/ratings/', {
            'resource': self.resource.id,
            'score': 3,
            'comment': 'Updated: had some typos'
        }, format='json')
        self.assertEqual(update_res.status_code, status.HTTP_200_OK)
        self.assertEqual(Rating.objects.filter(resource=self.resource, user=self.user2).count(), 1)
        
        self.resource.refresh_from_db()
        self.assertEqual(float(self.resource.average_rating), 3.0)

    def test_03_invalid_rating_scores(self):
        self.client.force_authenticate(user=self.user2)
        # Score > 5
        res_high = self.client.post('/api/ratings/', {
            'resource': self.resource.id,
            'score': 6,
        }, format='json')
        self.assertEqual(res_high.status_code, status.HTTP_400_BAD_REQUEST)

        # Score < 1
        res_low = self.client.post('/api/ratings/', {
            'resource': self.resource.id,
            'score': 0,
        }, format='json')
        self.assertEqual(res_low.status_code, status.HTTP_400_BAD_REQUEST)

    def test_04_multiple_users_average_rating(self):
        # User 1 rates 4
        self.client.force_authenticate(user=self.user1)
        self.client.post('/api/ratings/', {'resource': self.resource.id, 'score': 4}, format='json')

        # User 2 rates 2
        self.client.force_authenticate(user=self.user2)
        self.client.post('/api/ratings/', {'resource': self.resource.id, 'score': 2}, format='json')

        self.resource.refresh_from_db()
        self.assertEqual(self.resource.total_ratings, 2)
        self.assertEqual(float(self.resource.average_rating), 3.0)
