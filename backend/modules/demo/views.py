"""Explicit development-only sample API, entirely separate from production data.

The fixtures are never inserted as real listings or public VideoPost objects.
All demo endpoints 404 when DEMO_MODE is off, including in production.
"""
from django.conf import settings
from django.http import Http404
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from .fixtures import (
    DEMO_ACCOUNTS, DEMO_CLIPS, DEMO_LICENSE_NOTICE,
    DEMO_LISTINGS, DEMO_SELLER_ID,
)


def _require_demo():
    if not settings.DEBUG or not settings.ANIMA_DEMO_MODE:
        raise Http404("Demo disabled")


class DemoOverviewView(APIView):
    permission_classes = (AllowAny,)

    def get(self, request):
        _require_demo()
        return Response({
            "demo": True,
            "notice": "Preview only: sample videos, buyers and animal listings",
            "payments_enabled": False,
            "sample_accounts": DEMO_ACCOUNTS,
            "license_notice": DEMO_LICENSE_NOTICE,
        })


class DemoVideosView(APIView):
    permission_classes = (AllowAny,)

    def get(self, request):
        _require_demo()
        page = request.query_params.get("page", "1")
        if page not in ("1", "2"):
            from rest_framework.exceptions import ValidationError
            raise ValidationError({"page": "Demo supports page 1 or 2"})
        all_listings = {listing["id"]: listing for listing in DEMO_LISTINGS}
        results = []
        if page == "1":
            for video in DEMO_CLIPS:
                listing = all_listings[video["listing_id"]]
                results.append({
                    "id": video["id"],
                    "creator_id": str(DEMO_SELLER_ID),
                    "creator_name": video["creator_name"],
                    "caption": video["caption"],
                    "playback_url": video["playback_url"],
                    "poster_url": (
                        "https://assets.mixkit.co/videos/1491/1491-thumb-720-0.jpg"
                        if video["listing_id"] == str(DEMO_LISTINGS[0]["id"]) else
                        "https://assets.mixkit.co/videos/1779/1779-thumb-720-0.jpg"
                    ),
                    "listing": {
                        key: listing[key] for key in (
                            "id", "title", "price_minor", "currency", "region", "is_demo",
                        )
                    },
                    "likes_count": 0,
                    "is_liked": False,
                    "comments_count": 0,
                    "is_demo": True,
                    "source_url": video["source_url"],
                    "created_at": "2026-11-30T00:00:00Z",
                })
        return Response({
            "count": len(DEMO_CLIPS),
            "next": None,
            "previous": None,
            "results": results,
        })


class DemoListingsView(APIView):
    permission_classes = (AllowAny,)

    def get(self, request):
        _require_demo()
        return Response({
            "count": len(DEMO_LISTINGS),
            "next": None,
            "previous": None,
            "results": DEMO_LISTINGS,
        })


class DemoListingDetailView(APIView):
    permission_classes = (AllowAny,)

    def get(self, request, listing_id):
        _require_demo()
        for listing in DEMO_LISTINGS:
            if listing["id"] == str(listing_id):
                return Response(listing)
        raise Http404("No such demo animal")


class DemoRefuseWriteView(APIView):
    permission_classes = (AllowAny,)

    def post(self, request, *args, **kwargs):
        return Response(
            {"detail": "Demo content cannot be purchased, messaged or edited"},
            status=403,
        )
