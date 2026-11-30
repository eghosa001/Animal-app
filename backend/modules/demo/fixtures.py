"""Curated Mixkit Free License clip metadata; synthetic offers are NOT real listings.

Video URLs were read from the actual Mixkit video player, not guessed. Do not
promote fixture objects into real marketplace approval or financial flows.
"""
from uuid import UUID

DEMO_SELLER_ID = UUID("11111111-1111-4111-8111-111111111101")
DEMO_BUYER_ID = UUID("11111111-1111-4111-8111-111111111102")
DEMO_LISTING_DOG_ID = UUID("22222222-2222-4222-8222-222222222201")
DEMO_LISTING_CAT_ID = UUID("22222222-2222-4222-8222-222222222202")

DEMO_ACCOUNTS = (
    {
        "id": str(DEMO_SELLER_ID),
        "role": "seller",
        "display_name": "Anima Demo Breeder",
        "email": "seller@demo.anima.invalid",
        "notice": "Sample seller only — not identity-verified",
    },
    {
        "id": str(DEMO_BUYER_ID),
        "role": "buyer",
        "display_name": "Anima Demo Buyer",
        "email": "buyer@demo.anima.invalid",
        "notice": "Sample buyer only — no real orders or funds",
    },
)

def _listing(id, animal, species, breed, title, price, region, source):
    return {
        "id": str(id),
        "title": title,
        "description": (
            f"Fictional {species.lower()} listing for evaluating the Anima user "
            "experience. No animal is being offered for sale or adoption; "
            "no delivery, guarantee or payment is available."
        ),
        "species": {"name": species},
        "animal_name": animal,
        "breed_label": breed,
        "seller_name": "Anima Demo Breeder",
        "seller_id": str(DEMO_SELLER_ID),
        "price_minor": price,
        "currency": "NGN",
        "region": region,
        "photo_urls": [
            "https://assets.mixkit.co/videos/1491/1491-thumb-720-0.jpg"
            if species == "Dogs" else
            "https://assets.mixkit.co/videos/1779/1779-thumb-720-0.jpg"
        ],
        "is_demo": True,
        "demo_source": source,
    }

DEMO_LISTINGS = (
    _listing(
        DEMO_LISTING_DOG_ID, "River", "Dogs", "Cane Corso",
        "DEMO — River, Cane Corso", 30000000,
        "Sample location: Benin City", "Synthetic listing, no animal available",
    ),
    _listing(
        DEMO_LISTING_CAT_ID, "Milo", "Cats", "Domestic Shorthair",
        "DEMO — Milo, friendly cat", 9000000,
        "Sample location: Lagos", "Synthetic listing, no animal available",
    ),
)

# Exact MP4 player URLs and per-clip license verified on the linked source pages.
# Keep the clips read-only. Respect Mixkit's full license and terms.
DEMO_CLIPS = (
    {
        "id": "33333333-3333-4333-8333-333333333301",
        "caption": "A dog runs back to its handler — supervised outdoor exercise. 🐕",
        "playback_url": "https://assets.mixkit.co/videos/1491/1491-720.mp4",
        "source_url": "https://mixkit.co/free-stock-video/dog-runs-to-a-man-1491/",
        "listing_id": str(DEMO_LISTING_DOG_ID),
        "creator_name": "Anima Demo Breeder",
    },
    {
        "id": "33333333-3333-4333-8333-333333333302",
        "caption": "A cat joins its owner for gentle playtime. 🐈",
        "playback_url": "https://assets.mixkit.co/videos/1779/1779-720.mp4",
        "source_url": "https://mixkit.co/free-stock-video/pet-owner-playing-with-a-cute-cat-1779/",
        "listing_id": str(DEMO_LISTING_CAT_ID),
        "creator_name": "Anima Demo Breeder",
    },
    {
        "id": "33333333-3333-4333-8333-333333333303",
        "caption": "An afternoon dog walk with enrichment and company.",
        "playback_url": "https://assets.mixkit.co/videos/10354/10354-720.mp4",
        "source_url": "https://mixkit.co/free-stock-video/man-and-woman-chatting-in-a-park-with-their-dogs-10354/",
        "listing_id": str(DEMO_LISTING_DOG_ID),
        "creator_name": "Anima Demo Breeder",
    },
    {
        "id": "33333333-3333-4333-8333-333333333304",
        "caption": "A quiet bonding moment with a curious cat.",
        "playback_url": "https://assets.mixkit.co/videos/1544/1544-720.mp4",
        "source_url": "https://mixkit.co/free-stock-video/a-woman-petting-and-talking-with-her-cat-1544/",
        "listing_id": str(DEMO_LISTING_CAT_ID),
        "creator_name": "Anima Demo Breeder",
    },
)

DEMO_LICENSE_NOTICE = (
    "Demo stock clips: Mixkit Stock Video Free License. These clips do not "
    "represent animals listed for sale, verified sellers or real customers."
)
