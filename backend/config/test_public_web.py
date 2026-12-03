from django.test import SimpleTestCase
from django.contrib.staticfiles import finders


class PublicWebTests(SimpleTestCase):
    def test_public_home_and_local_assets(self):
        response = self.client.get("/")
        self.assertContains(response, "FAUNEX")
        self.assertContains(response, "Discover animal videos")
        self.assertContains(response, "Browsing only")
        for name in ("site.css", "site.js", "nexus-light.svg", "nexus-dark.svg"):
            self.assertIsNotNone(finders.find("faunex/" + name))
