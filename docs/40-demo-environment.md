# Video-first Anima demo environment — safe sample accounts and clips

This milestone gives the owner a **usable Android debug demonstration** without a
production backend. Launching the debug demo opens the full-height swipeable
animal feed containing four licensed example MP4 clips (two dog, two cat),
with sample seller tags, and two clearly fake example listings. The Profile tab
switches between an offline sample buyer and breeder (not authenticated).
Demo content
is read-only: it cannot cause a message, video upload, animal sale, payment,
staff approval, escrow, or a live listing.

## Exact media provenance

| Preview | Original source | Direct preview file |
|---|---|---|
| Dog returns to handler | https://mixkit.co/free-stock-video/dog-runs-to-a-man-1491/ | https://assets.mixkit.co/videos/1491/1491-720.mp4 |
| Cat playing with owner | https://mixkit.co/free-stock-video/pet-owner-playing-with-a-cute-cat-1779/ | https://assets.mixkit.co/videos/1779/1779-720.mp4 |
| Dogs walking in a park | https://mixkit.co/free-stock-video/man-and-woman-chatting-in-a-park-with-their-dogs-10354/ | https://assets.mixkit.co/videos/10354/10354-720.mp4 |
| Cat being petted | https://mixkit.co/free-stock-video/a-woman-petting-and-talking-with-her-cat-1544/ | https://assets.mixkit.co/videos/1544/1544-720.mp4 |

These **specific** media pages were checked for the Mixkit **Stock Video Free
License**, which permits commercial projects. Read its current terms:
https://mixkit.co/license/modal/videoFree/

The original preview MP4 URLs and the dog/cat poster URLs were read directly
from the source pages. MP4 loading requires internet access; this is a
backend-free **not** internet-free video demo. External CDN uptime is not
guaranteed. Clips must never be presented as user uploads, proof of seller
ownership, health certification, or real animals offered for sale. Keep
source/license attribution in the repository and revalidate before stores.

## Build and try the offline-data demo (no server needed for browsing)

```sh
cd apps/mobile
flutter pub get
flutter test --dart-define=ANIMA_DEMO_MODE=true test/demo_preview_test.dart
flutter build apk --debug --dart-define=ANIMA_DEMO_MODE=true
```

On a phone, install the debug APK; the animal Home and Market data are bundled
into the app. Creator, Chats, payment, animal moderation and storage operations
are **disabled or explicitly preview-only**. Media still downloads over HTTPS
from Mixkit CDN. By design, no universal demo password is packaged.

`ANIMA_DEMO_MODE` is compiled **off in Flutter release builds**, including
when someone mistakenly passes `--dart-define=ANIMA_DEMO_MODE=true` in a
release build. Normal debug builds without this define use the actual API.

## Real local demo buyer and seller logins (optional)

There are TWO non-privileged accounts: `buyer@demo.anima.invalid` and
`seller@demo.anima.invalid`. They do not exist in a fresh database until
the explicitly restricted seed command runs. The reserved .invalid addresses
cannot receive real email and remain unverified. Demo logins are **not** impersonated identities and
do not confer real seller approval or provide any staff permission.

Use a separate development database and private environment. The shortest route
is `bash scripts/start-demo.sh` from the repository root; it starts the local
Docker API, privately prompts for two passwords, and creates the restricted
sample users. You can also run the underlying steps manually:

```sh
ANIMA_DEMO_MODE=true docker compose --profile app up --build -d
read -rs -p "Buyer demo password: " BUYER_DEMO_PASSWORD; echo
read -rs -p "Seller demo password: " SELLER_DEMO_PASSWORD; echo
docker compose exec -e ANIMA_DEMO_BUYER_PASSWORD="$BUYER_DEMO_PASSWORD" \
  -e ANIMA_DEMO_SELLER_PASSWORD="$SELLER_DEMO_PASSWORD" \
  api python manage.py seed_demo_accounts
unset BUYER_DEMO_PASSWORD SELLER_DEMO_PASSWORD
```

Choose unique strong passwords (the backend validates them), never store them in
Git or messages. Use the local URL and a debug build **without**
`ANIMA_DEMO_MODE` for exercising actual registration and backend JWT login.
The Android simulator can connect to the host through `10.0.2.2`; a USB
device can use `adb reverse tcp:8000 tcp:8000` with
`API_BASE_URL=http://127.0.0.1:8000`.
Android release and remote real-device testing require HTTPS and supported
network configuration. Seller sample status is always `pending`, not
approved. No real inventory is created by the seeder.

## Backend preview API (disabled unless two independent gates)

Set `DJANGO_DEBUG=true` and `ANIMA_DEMO_MODE=true` ONLY in local dev:

- `GET /api/v1/demo/` — explicit demo banner and account display names.
- `GET /api/v1/demo/videos/` — approved **fictional preview** cards only.
- `GET /api/v1/demo/listings/` and `.../<uuid>/` — read-only sample inventory.

Any write to demo routes is denied. Both query and body are rejected for
unsupported actions. When `ANIMA_DEMO_MODE=false`, all demo endpoints
return 404, even with DEBUG. Setting it true while `DJANGO_DEBUG=false` is a
startup error; no demo content can leak into the production social feed. The
existing authenticated user, staff moderation, listings and safety APIs retain
their independent authorization and do not use demo media records.

## Verification and missing gates

CI runs full PostgreSQL/Django tests, Flutter analyzer, widget tests, the
explicit demo preview tests and demo Android APK compilation. A CI pass is **not**
evidence of testing actual CDN playback on an Android/iOS device.

This milestone does not provide live public hosting, a verified organization,
real video uploads to Cloudflare Stream, an approved seller, customer support
staffing, an iOS signing certificate, push delivery, or payment-provider custody.
Those require separate infrastructure, owner/policy decisions and acceptance
before production. Never configure other projects' credentials here.
