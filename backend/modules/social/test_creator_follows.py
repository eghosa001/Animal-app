"""Creator profiles/follows: moderation, blocking, privacy, counts and feed filtering."""
import uuid

from django.core.cache import cache
from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from modules.accounts.models import User
from modules.safety.models import UserBlock

from .models import CreatorFollow, VideoPost


@override_settings(VIDEO_DELIVERY_HOST="videodelivery.net")
class CreatorFollowTests(APITestCase):
    def setUp(self):
        cache.clear()
        self.creator = User.objects.create_user(
            email="creator-follow@example.com", display_name="Animal creator",
            password="VeryStrongPass!2026", email_verified_at=timezone.now(),
        )
        self.other_creator = User.objects.create_user(
            email="other-creator-follow@example.com", display_name="Another creator",
            password="VeryStrongPass!2026", email_verified_at=timezone.now(),
        )
        self.viewer = User.objects.create_user(
            email="viewer-follow@example.com", display_name="Viewer",
            password="VeryStrongPass!2026", email_verified_at=timezone.now(),
        )
        self.second = User.objects.create_user(
            email="second-follow@example.com", display_name="Second viewer",
            password="VeryStrongPass!2026", email_verified_at=timezone.now(),
        )
        self.staff = User.objects.create_superuser(
            email="staff-follow@example.com", display_name="Reviewer",
            password="VeryStrongPass!2026",
        )
        self.clip = self.make_video(self.creator, "a")
        self.other_clip = self.make_video(self.other_creator, "b")
        self.base = f"/api/v1/feed/creators/{self.creator.pk}/"
        self.follow_url = self.base + "follow/"

    def make_video(self, creator, prefix, **kw):
        attrs = dict(
            creator=creator, caption="Animal welfare and enrichment",
            video_uid=prefix * 32,
            processed_at=timezone.now(), moderated_at=timezone.now(),
            moderated_by=self.staff, state=VideoPost.State.APPROVED,
        )
        attrs.update(kw)
        return VideoPost.objects.create(**attrs)

    def test_guest_can_read_creator_only_with_published_playable_video(self):
        response = self.client.get(self.base)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["id"], str(self.creator.pk))
        self.assertEqual(response.data["display_name"], "Animal creator")
        self.assertEqual(response.data["videos_count"], 1)
        self.assertEqual(response.data["followers_count"], 0)
        self.assertFalse(response.data["is_following"])
        self.assertFalse(response.data["is_self"])
        self.assertNotIn(self.creator.email, str(response.data))
        self.assertEqual(self.client.get(self.base + "nonexistent/").status_code, 404)
        self.assertEqual(self.client.put(self.follow_url, {}).status_code, 401)

    def test_pending_removed_and_no_stream_creators_are_not_discoverable(self):
        for state in (VideoPost.State.PENDING, VideoPost.State.REMOVED, VideoPost.State.REJECTED):
            self.clip.state = state
            self.clip.save(update_fields=("state",))
            self.assertEqual(self.client.get(self.base).status_code, 404)
        self.clip.state = VideoPost.State.APPROVED
        self.clip.processed_at = None
        self.clip.save(update_fields=("state", "processed_at"))
        self.assertEqual(self.client.get(self.base).status_code, 404)
        self.clip.processed_at = timezone.now()
        self.clip.save(update_fields=("processed_at",))
        with override_settings(VIDEO_DELIVERY_HOST=""):
            self.assertEqual(self.client.get(self.base).status_code, 404)
            self.client.force_authenticate(self.viewer)
            self.assertEqual(self.client.put(self.follow_url, {}).status_code, 404)

    def test_follow_unfollow_idempotent_and_never_exposes_follower_identity(self):
        self.client.force_authenticate(self.viewer)
        first = self.client.put(self.follow_url, {})
        self.assertEqual(first.status_code, 200)
        self.assertTrue(first.data["is_following"])
        self.assertEqual(first.data["followers_count"], 1)
        self.assertNotIn(self.viewer.email, str(first.data))
        self.assertNotIn(str(self.viewer.pk), str(first.data))
        second = self.client.put(self.follow_url, {})
        self.assertEqual(second.data["followers_count"], 1)
        self.assertEqual(CreatorFollow.objects.count(), 1)
        self.assertTrue(self.client.get(self.base).data["is_following"])
        removed = self.client.delete(self.follow_url)
        self.assertEqual(removed.status_code, 200)
        self.assertEqual(removed.data["followers_count"], 0)
        self.assertFalse(removed.data["is_following"])
        self.assertEqual(self.client.delete(self.follow_url).data["followers_count"], 0)

    def test_cannot_follow_self_or_with_unverified_or_inactive_account(self):
        self.client.force_authenticate(self.creator)
        self.assertTrue(self.client.get(self.base).data["is_self"])
        self.assertEqual(self.client.put(self.follow_url, {}).status_code, 400)
        self.viewer.email_verified_at = None
        self.viewer.save(update_fields=("email_verified_at",))
        self.client.force_authenticate(self.viewer)
        self.assertEqual(self.client.put(self.follow_url, {}).status_code, 403)
        self.viewer.email_verified_at = timezone.now()
        self.viewer.is_active = False
        self.viewer.save(update_fields=("email_verified_at", "is_active"))
        self.assertEqual(self.client.put(self.follow_url, {}).status_code, 403)

    def test_blocked_in_either_direction_cannot_follow_or_view_profile(self):
        self.client.force_authenticate(self.viewer)
        UserBlock.objects.create(blocker=self.viewer, blocked=self.creator)
        self.assertEqual(self.client.get(self.base).status_code, 404)
        self.assertEqual(self.client.put(self.follow_url, {}).status_code, 404)
        UserBlock.objects.all().delete()
        UserBlock.objects.create(blocker=self.creator, blocked=self.viewer)
        self.assertEqual(self.client.get(self.base).status_code, 404)
        self.assertEqual(self.client.delete(self.follow_url).status_code, 404)

    def test_block_api_removes_both_follow_edges_permanently(self):
        CreatorFollow.objects.create(follower=self.viewer, creator=self.creator)
        CreatorFollow.objects.create(follower=self.creator, creator=self.viewer)
        self.client.force_authenticate(self.viewer)
        response = self.client.post(
            "/api/v1/safety/blocks/",
            {"blocked_user_id": str(self.creator.pk)}, format="json",
        )
        self.assertEqual(response.status_code, 201)
        self.assertFalse(CreatorFollow.objects.exists())
        self.assertEqual(self.client.delete(
            f"/api/v1/safety/blocks/{self.creator.pk}/",
        ).status_code, 204)
        self.assertFalse(self.client.get(self.base).data["is_following"])

    def test_deactivated_follower_does_not_inflate_aggregate(self):
        CreatorFollow.objects.create(follower=self.viewer, creator=self.creator)
        self.assertEqual(self.client.get(self.base).data["followers_count"], 1)
        self.viewer.is_active = False
        self.viewer.save(update_fields=("is_active",))
        self.assertEqual(self.client.get(self.base).data["followers_count"], 0)

    def test_hidden_mutual_blocks_do_not_inflate_aggregate(self):
        CreatorFollow.objects.create(follower=self.viewer, creator=self.creator)
        CreatorFollow.objects.create(follower=self.second, creator=self.creator)
        UserBlock.objects.create(blocker=self.creator, blocked=self.viewer)
        self.assertEqual(self.client.get(self.base).data["followers_count"], 1)

    def test_following_feed_is_private_and_moderated(self):
        self.client.force_authenticate(self.viewer)
        regular = self.client.get("/api/v1/feed/videos/")
        self.assertEqual(regular.data["count"], 2)
        follow = self.client.put(self.follow_url)
        self.assertEqual(follow.status_code, 200)
        following = self.client.get("/api/v1/feed/videos/?following=1")
        self.assertEqual(following.status_code, 200)
        self.assertEqual(following.data["count"], 1)
        self.assertEqual(following.data["results"][0]["creator_id"], str(self.creator.pk))
        self.assertEqual(
            self.client.get(f"/api/v1/feed/videos/?creator_id={self.other_creator.pk}").data["count"],
            1,
        )
        self.assertEqual(
            self.client.get("/api/v1/feed/videos/?creator_id=garbage").status_code,
            400,
        )
        self.clip.state = VideoPost.State.REMOVED
        self.clip.save(update_fields=("state",))
        self.assertEqual(
            self.client.get("/api/v1/feed/videos/?following=1").data["count"], 0,
        )
        self.client.force_authenticate(user=None)
        self.assertIn(
            self.client.get("/api/v1/feed/videos/?following=1").status_code,
            (401, 403),
        )
        self.assertEqual(
            self.client.get("/api/v1/feed/videos/?following=0").status_code, 400,
        )

    def test_no_public_profile_for_unknown_or_non_creators(self):
        self.assertEqual(
            self.client.get(f"/api/v1/feed/creators/{self.viewer.pk}/").status_code,
            404,
        )
        self.assertEqual(
            self.client.get(f"/api/v1/feed/creators/{uuid.uuid4()}/").status_code,
            404,
        )
        self.creator.is_active = False
        self.creator.save(update_fields=("is_active",))
        self.assertEqual(self.client.get(self.base).status_code, 404)

    def test_search_only_returns_visible_matching_videos(self):
        self.clip.caption = "Cane Corso enrichment"
        self.clip.save(update_fields=("caption",))
        path = "/api/v1/feed/videos/"
        self.client.force_authenticate(self.viewer)
        result = self.client.get(path, {"q": "cane corso"})
        self.assertEqual(result.status_code, 200)
        self.assertEqual([row["id"] for row in result.data["results"]], [str(self.clip.pk)])
        result = self.client.get(path, {"q": "Another creator"})
        self.assertEqual([row["id"] for row in result.data["results"]], [str(self.other_clip.pk)])
        self.assertEqual(self.client.get(path, {"q": "x" * 101}).status_code, 400)
        UserBlock.objects.create(blocker=self.viewer, blocked=self.creator)
        self.assertEqual(self.client.get(path, {"q": "cane corso"}).data["results"], [])
        self.client.force_authenticate(None)
        self.clip.state = VideoPost.State.REMOVED
        self.clip.save(update_fields=("state",))
        self.assertEqual(self.client.get(path, {"q": "cane corso"}).data["results"], [])
