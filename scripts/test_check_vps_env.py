"""Pure unit checks for safe dedicated VPS configuration."""
import unittest

from check_vps_env import parse_env, validate


def fixture():
    return parse_env("\n".join([
        "ANIMA_DOMAIN=api.anima.example.org",
        "DJANGO_SECRET_KEY=" + "a" * 64,
        "ANIMA_DB_PASSWORD=" + "b" * 64,
        "ANIMA_DB_NAME=anima_staging",
        "ANIMA_DB_USER=anima",
        "MEDIA_STORAGE_BACKEND=r2",
        "STREAM_UPLOADS_ENABLED=false",
        "STREAM_PUBLICATION_ENABLED=false",
    ]))


class VPSChecks(unittest.TestCase):
    def test_accepts_isolated_staging(self):
        self.assertEqual(validate(fixture()), [])

    def test_rejects_default_domain(self):
        data = fixture()
        data["ANIMA_DOMAIN"] = "api.example.invalid"
        self.assertTrue(validate(data))

    def test_rejects_nonhex_or_identical_secrets(self):
        data = fixture()
        data["ANIMA_DB_PASSWORD"] = data["DJANGO_SECRET_KEY"]
        self.assertTrue(validate(data))
        data["ANIMA_DB_PASSWORD"] = "a bad password"
        self.assertTrue(validate(data))

    def test_rejects_production_like_public_media_bucket_mistake(self):
        data = fixture()
        data["R2_ENDPOINT_URL"] = "https://r2.example.org"
        data["R2_ACCESS_KEY_ID"] = "example"
        data["R2_SECRET_ACCESS_KEY"] = "example"
        data["R2_BUCKET_PHOTOS"] = "shared"
        data["R2_BUCKET_EVIDENCE"] = "shared"
        self.assertTrue(validate(data))

    def test_rejects_unreviewed_video_and_local_uploads(self):
        data = fixture()
        data["STREAM_PUBLICATION_ENABLED"] = "true"
        data["MEDIA_STORAGE_BACKEND"] = "local"
        self.assertGreaterEqual(len(validate(data)), 2)

    def test_rejects_ambiguous_env_assignments(self):
        with self.assertRaises(ValueError):
            parse_env("ANIMA_DOMAIN=example.org\nANIMA_DOMAIN=duplicate.org")
        with self.assertRaises(ValueError):
            parse_env("missing_equals")
        with self.assertRaises(ValueError):
            parse_env("ANIMA_DOMAIN=\"quoted\"")


if __name__ == "__main__":
    unittest.main()
