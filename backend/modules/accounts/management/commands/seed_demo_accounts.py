"""Create actual local-only test logins, never privileged or production accounts.

Requires ANIMA_DEMO_MODE=true and DJANGO_DEBUG=true. No passwords are stored
in code, printed, or logged. Re-running updates only the two reserved test
accounts and never grants seller/moderator status.
"""
import os

from django.conf import settings
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction
from django.utils import timezone

from modules.accounts.models import SellerProfile, User
from modules.demo.fixtures import DEMO_ACCOUNTS


class Command(BaseCommand):
    help = "Seed two restricted local Anima demonstration logins (not for production)"

    def handle(self, *args, **options):
        if not settings.DEBUG or not settings.ANIMA_DEMO_MODE:
            raise CommandError(
                "Demo accounts may only be seeded with DEBUG and ANIMA_DEMO_MODE enabled"
            )
        secrets = {
            "buyer": os.getenv("ANIMA_DEMO_BUYER_PASSWORD", ""),
            "seller": os.getenv("ANIMA_DEMO_SELLER_PASSWORD", ""),
        }
        if not secrets["buyer"] or not secrets["seller"]:
            raise CommandError(
                "Set distinct ANIMA_DEMO_BUYER_PASSWORD and "
                "ANIMA_DEMO_SELLER_PASSWORD in the private environment"
            )
        if secrets["buyer"] == secrets["seller"]:
            raise CommandError("Buyer and seller demo passwords must differ")
        for role, password in secrets.items():
            try:
                validate_password(password)
            except ValidationError as exc:
                raise CommandError(
                    f"The {role} demo password failed Django's validation policy"
                ) from exc
        # Refuse to seed accounts into a database whose configured name looks
        # like a production database, even under DEBUG mode.
        name = str(settings.DATABASES["default"].get("NAME", "")).lower()
        if not any(token in name for token in ("dev", "demo", "test", "sqlite")):
            raise CommandError("Refusing to seed a database not marked dev/demo/test")

        with transaction.atomic():
            for fixture in DEMO_ACCOUNTS:
                account, created = User.objects.get_or_create(
                    email=fixture["email"],
                    defaults={
                        "id": fixture["id"],
                        "display_name": fixture["display_name"],
                        "is_staff": False,
                        "is_superuser": False,
                        "email_verified_at": timezone.now(),
                    },
                )
                if str(account.id) != fixture["id"]:
                    raise CommandError(
                        "Reserved demo email already belongs to another account"
                    )
                if account.is_staff or account.is_superuser:
                    raise CommandError("Cannot replace a privileged user with demo credentials")
                account.display_name = fixture["display_name"]
                account.email_verified_at = timezone.now()
                account.is_active = True
                account.is_staff = False
                account.is_superuser = False
                account.set_password(secrets[fixture["role"]])
                account.save()
                if fixture["role"] == "seller":
                    profile, _ = SellerProfile.objects.get_or_create(
                        user=account,
                        defaults={
                            "business_name": "Anima Sample Breeder — Not Verified",
                            "adult_attested": False,
                            "status": SellerProfile.Status.PENDING,
                        },
                    )
                    # A demo profile must never inherit a reviewer-approved status.
                    profile.business_name = "Anima Sample Breeder — Not Verified"
                    profile.adult_attested = False
                    profile.status = SellerProfile.Status.PENDING
                    profile.reviewed_at = None
                    profile.save()
                label = "created" if created else "updated"
                self.stdout.write(f"{fixture['role']} demo login {label}: {fixture['email']}")
        self.stdout.write("No credentials printed; sample seller is NOT approved.")
