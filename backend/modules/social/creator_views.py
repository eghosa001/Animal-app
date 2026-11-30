"""Minimal public creator identity and safe follow/unfollow endpoints.

Public profiles require at least one actively moderated, playable video.
Follower identities are never exposed; user blocking is enforced in both directions.
"""
from django.conf import settings
from django.db.models import Q
from django.shortcuts import get_object_or_404
from rest_framework import status
from rest_framework.exceptions import NotAuthenticated, NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from modules.accounts.models import User
from modules.safety.models import UserBlock

from .models import CreatorFollow, VideoPost


def visible_creator(creator_id, viewer):
    if not settings.VIDEO_DELIVERY_HOST:
        raise NotFound("Creator not available")

    creators = User.objects.filter(pk=creator_id, is_active=True)
    if viewer.is_authenticated:
        creators = creators.exclude(
            Q(blocked_accounts__blocked=viewer)
            | Q(blocked_by_accounts__blocker=viewer)
        )
    creator = get_object_or_404(creators.distinct())
    if not VideoPost.objects.filter(
        creator=creator,
        state=VideoPost.State.APPROVED,
        processed_at__isnull=False,
        moderated_at__isnull=False,
        moderated_by__isnull=False,
    ).exists():
        raise NotFound("Creator not available")
    return creator


def follower_count(creator):
    """Exclude deactivated and mutually blocked followers from aggregates."""
    return CreatorFollow.objects.filter(
        creator=creator, follower__is_active=True,
    ).exclude(
        Q(follower__blocked_accounts__blocked=creator)
        | Q(follower__blocked_by_accounts__blocker=creator)
    ).distinct().count()


def creator_payload(creator, viewer):
    return {
        "id": str(creator.pk),
        "display_name": creator.display_name,
        "videos_count": VideoPost.objects.filter(
            creator=creator,
            state=VideoPost.State.APPROVED,
            processed_at__isnull=False,
            moderated_at__isnull=False,
            moderated_by__isnull=False,
        ).count(),
        "followers_count": follower_count(creator),
        "is_following": viewer.is_authenticated and CreatorFollow.objects.filter(
            follower=viewer, creator=creator,
        ).exists(),
        "is_self": viewer.is_authenticated and creator.pk == viewer.pk,
    }


class PublicCreatorProfileView(APIView):
    permission_classes = (AllowAny,)

    def get(self, request, creator_id):
        creator = visible_creator(creator_id, request.user)
        return Response(creator_payload(creator, request.user))


class CreatorFollowView(APIView):
    """Idempotent follow and unfollow, with no public follower list."""

    permission_classes = (IsAuthenticated,)
    throttle_classes = (ScopedRateThrottle,)
    throttle_scope = "creator_follow"

    def _target(self, request, creator_id):
        if not request.user.is_active or not request.user.is_email_verified:
            raise PermissionDenied("Verify your active account before following")
        if request.user.pk == creator_id:
            raise ValidationError({"creator_id": "Cannot follow your own account"})
        return visible_creator(creator_id, request.user)

    def put(self, request, creator_id):
        creator = self._target(request, creator_id)
        CreatorFollow.objects.get_or_create(
            follower=request.user, creator=creator,
        )
        return Response(creator_payload(creator, request.user))

    def delete(self, request, creator_id):
        creator = self._target(request, creator_id)
        CreatorFollow.objects.filter(
            follower=request.user, creator=creator,
        ).delete()
        return Response(creator_payload(creator, request.user))
