/// Self-contained preview content. All media origins are Mixkit Stock Video
/// Free License clips; all animal profiles and offers are fictitious.
/// This data is compiled only when ANIMA_DEMO_MODE is enabled in a debug build.
const demoBuyerEmail = 'buyer@demo.anima.invalid';
const demoSellerEmail = 'seller@demo.anima.invalid';

const demoDogListingId = '22222222-2222-4222-8222-222222222201';
const demoCatListingId = '22222222-2222-4222-8222-222222222202';
const demoSellerId = '11111111-1111-4111-8111-111111111101';

const List<Map<String, dynamic>> demoListingData = [
  {
    'id': demoDogListingId,
    'title': 'DEMO · River, Cane Corso',
    'description': 'Example animal profile for testing this application. '
        'This is not an actual animal available for sale or adoption. '
        'No funds are collected and no delivery will take place.',
    'species': {'name': 'Dogs'},
    'animal_name': 'River',
    'seller_name': 'FAUNEX Demo Breeder',
    'seller_id': demoSellerId,
    'region': 'Example: Benin City',
    'currency': 'NGN',
    'price_minor': 30000000,
    'photo_urls': [
      'https://assets.mixkit.co/videos/1491/1491-thumb-720-0.jpg',
    ],
    'is_demo': true,
  },
  {
    'id': demoCatListingId,
    'title': 'DEMO · Milo, house cat',
    'description': 'A fictional example for viewing the animal marketplace. '
        'This is not a real offer, confirmed breeder or adoption listing.',
    'species': {'name': 'Cats'},
    'animal_name': 'Milo',
    'seller_name': 'FAUNEX Demo Breeder',
    'seller_id': demoSellerId,
    'region': 'Example: Lagos',
    'currency': 'NGN',
    'price_minor': 9000000,
    'photo_urls': [
      'https://assets.mixkit.co/videos/1779/1779-thumb-720-0.jpg',
    ],
    'is_demo': true,
  },
];

const List<Map<String, dynamic>> demoVideoData = [
  {
    'id': '33333333-3333-4333-8333-333333333301',
    'creator_id': demoSellerId,
    'creator_name': 'FAUNEX Demo Breeder',
    'caption': 'A dog returns to its handler on a quiet forest path. 🐕',
    'playback_url': 'https://assets.mixkit.co/videos/1491/1491-720.mp4',
    'poster_url': 'https://assets.mixkit.co/videos/1491/1491-thumb-720-0.jpg',
    'likes_count': 0, 'comments_count': 0, 'is_liked': false,
    'is_demo': true,
    'listing': {
      'id': demoDogListingId,
      'title': 'DEMO · River, Cane Corso',
      'price_minor': 30000000, 'currency': 'NGN',
      'region': 'Example: Benin City', 'is_demo': true,
    },
  },
  {
    'id': '33333333-3333-4333-8333-333333333302',
    'creator_id': demoSellerId,
    'creator_name': 'FAUNEX Demo Breeder',
    'caption': 'An owner spends a few playful moments with a cat. 🐈',
    'playback_url': 'https://assets.mixkit.co/videos/1779/1779-720.mp4',
    'poster_url': 'https://assets.mixkit.co/videos/1779/1779-thumb-720-0.jpg',
    'likes_count': 0, 'comments_count': 0, 'is_liked': false,
    'is_demo': true,
    'listing': {
      'id': demoCatListingId,
      'title': 'DEMO · Milo, house cat',
      'price_minor': 9000000, 'currency': 'NGN',
      'region': 'Example: Lagos', 'is_demo': true,
    },
  },
  {
    'id': '33333333-3333-4333-8333-333333333303',
    'creator_id': demoSellerId,
    'creator_name': 'FAUNEX Demo Breeder',
    'caption': 'Dogs out for a relaxed walk with their people.',
    'playback_url': 'https://assets.mixkit.co/videos/10354/10354-720.mp4',
    'poster_url': '',
    'likes_count': 0, 'comments_count': 0, 'is_liked': false,
    'is_demo': true,
    'listing': {
      'id': demoDogListingId,
      'title': 'DEMO · River, Cane Corso',
      'price_minor': 30000000, 'currency': 'NGN',
      'region': 'Example: Benin City', 'is_demo': true,
    },
  },
  {
    'id': '33333333-3333-4333-8333-333333333304',
    'creator_id': demoSellerId,
    'creator_name': 'FAUNEX Demo Breeder',
    'caption': 'Quiet time at home with a curious cat.',
    'playback_url': 'https://assets.mixkit.co/videos/1544/1544-720.mp4',
    'poster_url': '',
    'likes_count': 0, 'comments_count': 0, 'is_liked': false,
    'is_demo': true,
    'listing': {
      'id': demoCatListingId,
      'title': 'DEMO · Milo, house cat',
      'price_minor': 9000000, 'currency': 'NGN',
      'region': 'Example: Lagos', 'is_demo': true,
    },
  },
];
