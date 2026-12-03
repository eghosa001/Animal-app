from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase
from modules.accounts.models import User
from modules.safety.models import UserBlock
from .models import VideoBookmark, VideoPost


@override_settings(VIDEO_DELIVERY_HOST="videodelivery.net")
class VideoBookmarkTests(APITestCase):
    def test_bookmarks_are_private_idempotent_and_visibility_checked(self):
        creator = User.objects.create_user(email="bookmark-creator@example.com", password="StrongPass!123", display_name="Creator", email_verified_at=timezone.now())
        viewer = User.objects.create_user(email="bookmark-viewer@example.com", password="StrongPass!123", display_name="Viewer", email_verified_at=timezone.now())
        video = VideoPost.objects.create(creator=creator, caption="Animal clip", video_uid="c" * 32, state=VideoPost.State.APPROVED, processed_at=timezone.now(), moderated_at=timezone.now(), moderated_by=creator)
        base = "/api/v1/feed/videos/"
        url = f"{base}{video.pk}/bookmark/"
        self.assertIn(self.client.get(base, {"saved": "1"}).status_code, (401, 403))
        self.client.force_authenticate(viewer)
        self.assertTrue(self.client.put(url).data["is_saved"])
        self.assertTrue(self.client.put(url).data["is_saved"])
        self.assertEqual(VideoBookmark.objects.count(), 1)
        self.assertTrue(self.client.get(base, {"saved": "1"}).data["results"][0]["is_saved"])
        self.client.force_authenticate(creator)
        self.assertEqual(self.client.get(base, {"saved": "1"}).data["count"], 0)
        self.assertFalse(self.client.get(base).data["results"][0]["is_saved"])
        self.client.force_authenticate(viewer)
        UserBlock.objects.create(blocker=viewer, blocked=creator)
        self.assertEqual(self.client.get(base, {"saved": "1"}).data["count"], 0)
        self.assertEqual(self.client.put(url).status_code, 404)
        self.assertFalse(self.client.delete(url).data["is_saved"])
        self.assertEqual(VideoBookmark.objects.count(), 0)
