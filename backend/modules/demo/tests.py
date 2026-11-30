"""Demo content is clearly synthetic and unconditionally absent in production."""
import os
from unittest.mock import patch

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import override_settings
from rest_framework.test import APITestCase

from modules.accounts.models import SellerProfile, User
from modules.demo.fixtures import DEMO_ACCOUNTS, DEMO_CLIPS, DEMO_LISTINGS
from modules.listings.models import Listing
from modules.social.models import VideoPost


class DemoSafetyTests(APITestCase):
    def test_demo_routes_are_hidden_without_both_gates(self):
        for mode in (False, True):
            with override_settings(DEBUG=False, ANIMA_DEMO_MODE=mode):
                for path in ("/api/v1/demo/", "/api/v1/demo/videos/",
                             "/api/v1/demo/listings/"):
                    self.assertEqual(self.client.get(path).status_code, 404)
        with override_settings(DEBUG=True, ANIMA_DEMO_MODE=False):
            self.assertEqual(self.client.get("/api/v1/demo/").status_code, 404)

    @override_settings(DEBUG=True, ANIMA_DEMO_MODE=True)
    def test_demo_video_catalog_is_video_first_and_not_real_inventory(self):
        overview = self.client.get("/api/v1/demo/")
        self.assertEqual(overview.status_code, 200)
        self.assertTrue(overview.data["demo"])
        self.assertFalse(overview.data["payments_enabled"])
        self.assertEqual(len(overview.data["sample_accounts"]), 2)
        feed = self.client.get("/api/v1/demo/videos/?page=1")
        self.assertEqual(feed.status_code, 200)
        self.assertEqual(feed.data["count"], len(DEMO_CLIPS))
        self.assertEqual(feed.data["next"], None)
        self.assertEqual(feed.data["results"][0]["id"], DEMO_CLIPS[0]["id"])
        for clip in feed.data["results"]:
            self.assertTrue(clip["is_demo"])
            self.assertEqual(clip["likes_count"], 0)
            self.assertEqual(clip["comments_count"], 0)
            self.assertFalse(clip["is_liked"])
            self.assertTrue(clip["playback_url"].startswith(
                "https://assets.mixkit.co/videos/"
            ))
            self.assertTrue(clip["listing"]["is_demo"])
            self.assertTrue(clip["source_url"].startswith(
                "https://mixkit.co/free-stock-video/"
            ))
        self.assertEqual(self.client.get("/api/v1/demo/videos/?page=2").data["results"], [])
        self.assertEqual(self.client.get("/api/v1/demo/videos/?page=x").status_code, 400)
        self.assertFalse(VideoPost.objects.exists())
        self.assertFalse(Listing.objects.exists())

    @override_settings(DEBUG=True, ANIMA_DEMO_MODE=True)
    def test_demo_listings_are_read_only_and_never_start_market_workflow(self):
        rows = self.client.get("/api/v1/demo/listings/")
        self.assertEqual(rows.data["count"], len(DEMO_LISTINGS))
        item = DEMO_LISTINGS[0]
        response = self.client.get(f"/api/v1/demo/listings/{item['id']}/")
        self.assertEqual(response.status_code, 200)
        self.assertTrue(response.data["is_demo"])
        self.assertIn("No animal", response.data["description"])
        self.assertEqual(
            self.client.post("/api/v1/demo/listings/", {"price_minor": 1}).status_code,
            405,
        )
        self.assertEqual(
            self.client.post("/api/v1/demo/videos/", {"caption": "forged"}).status_code,
            405,
        )
        self.assertEqual(self.client.get(
            "/api/v1/demo/listings/22222222-2222-4222-8222-222222222299/"
        ).status_code, 404)
        self.assertFalse(Listing.objects.exists())

    def test_seeder_is_off_by_default(self):
        with override_settings(DEBUG=True, ANIMA_DEMO_MODE=False):
            with self.assertRaises(CommandError):
                call_command("seed_demo_accounts")
        self.assertFalse(User.objects.exists())

    @override_settings(DEBUG=True, ANIMA_DEMO_MODE=True)
    def test_seed_creates_hashed_restricted_real_logins_and_is_idempotent(self):
        passwords = {
            "ANIMA_DEMO_BUYER_PASSWORD": "LocalExample-Buyer-96!safe",
            "ANIMA_DEMO_SELLER_PASSWORD": "LocalExample-Seller-75!safe",
        }
        with patch.dict(os.environ, passwords):
            call_command("seed_demo_accounts", verbosity=0)
            call_command("seed_demo_accounts", verbosity=0)
        self.assertEqual(User.objects.count(), 2)
        self.assertEqual(SellerProfile.objects.count(), 1)
        for fixture in DEMO_ACCOUNTS:
            person = User.objects.get(email=fixture["email"])
            self.assertEqual(str(person.pk), fixture["id"])
            self.assertFalse(person.is_staff)
            self.assertFalse(person.is_superuser)
            self.assertFalse(person.is_email_verified)
            self.assertTrue(person.check_password(passwords[
                "ANIMA_DEMO_" + fixture["role"].upper() + "_PASSWORD"
            ]))
        seller = SellerProfile.objects.get(user__email="seller@demo.anima.invalid")
        self.assertEqual(seller.status, SellerProfile.Status.PENDING)
        self.assertFalse(seller.adult_attested)
        self.assertFalse(Listing.objects.exists())
        self.assertFalse(VideoPost.objects.exists())

    @override_settings(DEBUG=True, ANIMA_DEMO_MODE=True)
    def test_seeder_rejects_missing_equal_or_unsafe_passwords(self):
        with patch.dict(os.environ, {
            "ANIMA_DEMO_BUYER_PASSWORD": "",
            "ANIMA_DEMO_SELLER_PASSWORD": "",
        }):
            with self.assertRaises(CommandError):
                call_command("seed_demo_accounts", verbosity=0)
        with patch.dict(os.environ, {
            "ANIMA_DEMO_BUYER_PASSWORD": "SameVeryLongDemoSecret2026!",
            "ANIMA_DEMO_SELLER_PASSWORD": "SameVeryLongDemoSecret2026!",
        }):
            with self.assertRaises(CommandError):
                call_command("seed_demo_accounts", verbosity=0)
        self.assertFalse(User.objects.exists())
