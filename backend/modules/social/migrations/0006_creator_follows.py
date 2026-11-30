import uuid

import django.db.models.deletion
import django.utils.timezone
from django.conf import settings
from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
        ("social", "0005_video_comments"),
    ]

    operations = [
        migrations.CreateModel(
            name="CreatorFollow",
            fields=[
                ("id", models.UUIDField(
                    default=uuid.uuid4, editable=False,
                    primary_key=True, serialize=False,
                )),
                ("created_at", models.DateTimeField(default=django.utils.timezone.now)),
                ("creator", models.ForeignKey(
                    on_delete=django.db.models.deletion.PROTECT,
                    related_name="followers_of_animal_creator",
                    to=settings.AUTH_USER_MODEL,
                )),
                ("follower", models.ForeignKey(
                    on_delete=django.db.models.deletion.PROTECT,
                    related_name="following_animal_creators",
                    to=settings.AUTH_USER_MODEL,
                )),
            ],
            options={
                "indexes": [
                    models.Index(
                        fields=("creator", "-created_at"),
                        name="anima_creator_follow_idx",
                    ),
                ],
                "constraints": [
                    models.UniqueConstraint(
                        fields=("follower", "creator"),
                        name="anima_creator_one_follow",
                    ),
                    models.CheckConstraint(
                        condition=~models.Q(follower=models.F("creator")),
                        name="anima_creator_no_self_follow",
                    ),
                ],
            },
        ),
    ]
