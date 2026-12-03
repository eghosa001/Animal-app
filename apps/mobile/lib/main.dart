import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/api_client.dart';
import 'core/client_themes.dart';
import 'core/faunex_brand.dart';
import 'demo/demo_placeholder_page.dart';
import 'demo/demo_account_page.dart';
import 'blocked_accounts_page.dart';
import 'order_intents_page.dart';
import 'chat_inbox_page.dart';
import 'activity_page.dart';
import 'create_hub_page.dart';
import 'password_recovery_page.dart';
import 'listing_detail_page.dart';
import 'video_feed_page.dart';
import 'creator_profile_page.dart';
import 'revoke_sessions_page.dart';
import 'seller_media_page.dart';
import 'seller_listings_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AnimaApp());
}

class AnimaApp extends StatefulWidget {
  const AnimaApp({super.key, this.api, this.enableThemePreview = animaDemoMode});
  final ApiClient? api;
  final bool enableThemePreview;

  @override
  State<AnimaApp> createState() => _AnimaAppState();
}

class _AnimaAppState extends State<AnimaApp> {
  ClientPalette? _palette;
  ThemeMode _mode = ThemeMode.system;
  int _appearanceGeneration = 0;
  static const _storage = FlutterSecureStorage();

  @override
  void initState() {
    super.initState();
    _restoreAppearance();
  }

  Future<void> _restoreAppearance() async {
    final generation = _appearanceGeneration;
    try {
      final saved = await _storage.read(key: 'faunex_appearance');
      if (!mounted || generation != _appearanceGeneration) return;
      setState(() => _mode = ThemeMode.values.firstWhere((mode) => mode.name == saved, orElse: () => ThemeMode.system));
    } catch (_) {
      // Unsupported storage must not prevent startup.
    }
  }

  Future<void> _changeAppearance(ThemeMode mode) async {
    _appearanceGeneration++;
    setState(() { _mode = mode; _palette = null; });
    try {
      await _storage.write(key: 'faunex_appearance', value: mode.name);
    } catch (_) {
      // Appearance remains usable for this session.
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.enableThemePreview;
    return MaterialApp(
      title: 'FAUNEX',
      debugShowCheckedModeBanner: false,
      theme: preview && _palette != null ? _palette!.theme : faunexTheme(Brightness.light),
      darkTheme: faunexTheme(Brightness.dark),
      themeMode: preview && _palette != null ? ThemeMode.light : _mode,
      home: AppShell(
        api: widget.api,
        previewPalette: preview ? (_palette ?? ClientPalette.purple) : null,
        appearance: _mode,
        onAppearanceChanged: _changeAppearance,
        onPaletteChanged: preview ? (palette) => setState(() => _palette = palette) : null,
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.api, this.previewPalette, this.onPaletteChanged, this.appearance = ThemeMode.system, this.onAppearanceChanged});
  final ApiClient? api;
  final ClientPalette? previewPalette;
  final ValueChanged<ClientPalette>? onPaletteChanged;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode>? onAppearanceChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final ApiClient _api = widget.api ?? ApiClient();
  int _selected = 0;

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  Future<void> _openListing(String id) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ListingDetailPage(api: _api, listingId: id),
      ),
    );
  }

  Future<void> _openCreator(String creatorId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => CreatorProfilePage(
          api: _api,
          creatorId: creatorId,
          openListing: _openListing,
          openCreator: _openCreator,
        ),
      ),
    );
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => ActivityPage(api: _api)));
  }

  Future<void> _openThemes() async {
    final current = widget.previewPalette;
    if (current == null) return;
    final selected = await showClientThemePicker(context, current);
    if (mounted && selected != null) widget.onPaletteChanged?.call(selected);
  }

  Future<void> _openAppearance() async {
    final selected = await showFaunexAppearance(context, widget.appearance);
    if (mounted && selected != null) widget.onAppearanceChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.previewPalette != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget body;
    switch (_selected) {
      case 0:
        body = VideoFeedPage(
          api: _api,
          openMarket: () => setState(() => _selected = 1),
          openListing: _openListing,
          openCreator: _openCreator,
          openThemes: preview ? _openThemes : _openAppearance,
          openActivity: _openActivity,
        );
      case 1:
        body = MarketplacePage(api: _api);
      case 2:
        if (animaDemoMode) {
          body = const DemoPlaceholderPage(kind: 'create');
          break;
        }
        body = CreateHubPage(
          api: _api,
          onOpenAccount: () => setState(() => _selected = 4),
        );
      case 3:
        if (animaDemoMode) {
          body = const DemoPlaceholderPage(kind: 'chats');
          break;
        }
        body = ChatInboxPage(
          api: _api,
          openAccount: () => setState(() => _selected = 4),
        );
      default:
        body = animaDemoMode
            ? const DemoAccountPreviewPage()
            : AccountPage(api: _api);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _selected == 0 || isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
      backgroundColor: _selected == 0 ? Colors.black : null,
      appBar: _selected == 0 ? null : AppBar(
        title: Row(children: [FaunexMark(dark: isDark), const SizedBox(width: 9), const Text('FAUNEX')]),
        actions: [
          IconButton(tooltip: 'Activity', onPressed: _openActivity, icon: const Icon(Icons.notifications_none)),
          if (widget.onAppearanceChanged != null)
            IconButton(key: const Key('open-appearance'), tooltip: 'Appearance', icon: const Icon(Icons.brightness_6_outlined), onPressed: _openAppearance),
          if (preview)
            IconButton(
              key: const Key('open-theme-picker'),
              tooltip: 'Switch theme',
              icon: const Icon(Icons.palette_outlined),
              onPressed: _openThemes,
            ),
        ],
      ),
      body: _selected == 0 ? body : SafeArea(child: body),
      bottomNavigationBar: Theme(
        data: _selected == 0 && !preview
            ? faunexTheme(Brightness.dark)
            : Theme.of(context),
        child: NavigationBar(
        selectedIndex: _selected,
        onDestinationSelected: (value) => setState(() => _selected = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.pets_outlined), selectedIcon: Icon(Icons.pets), label: 'Market'),
          NavigationDestination(icon: Icon(Icons.add_box_outlined), selectedIcon: Icon(Icons.add_box), label: 'Create'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chats'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
      ),
      ),
    );
  }
}

class MarketplacePage extends StatefulWidget {
  const MarketplacePage({required this.api, super.key});
  final ApiClient api;

  @override
  State<MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends State<MarketplacePage> {
  late Future<List<AnimalListing>> _result;
  String _query = '';
  String? _species;
  bool _sortByPrice = false;

  @override
  void initState() {
    super.initState();
    _result = widget.api.getListings();
  }

  void _retry() {
    setState(() => _result = widget.api.getListings());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AnimalListing>>(
      future: _result,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to connect to the marketplace API.'),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _retry, child: const Text('Retry')),
                ],
              ),
            ),
          );
        }
        final allListings = snapshot.data ?? [];
        final listings = allListings.where((item) => (_species == null || item.speciesName == _species) && '${item.title} ${item.animalName} ${item.speciesName} ${item.region} ${item.sellerName}'.toLowerCase().contains(_query.trim().toLowerCase())).toList();
        if (_sortByPrice) {
          listings.sort((a, b) {
            final currency = a.currency.compareTo(b.currency);
            return currency == 0 ? a.priceMinor.compareTo(b.priceMinor) : currency;
          });
        }
        if (allListings.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No approved animal listings yet. Sellers and animal categories must pass review before they appear here.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 4), child: TextField(key: const Key('market-search'), onChanged: (value) => setState(() => _query = value), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Search animals, breeders or locations', border: OutlineInputBorder()))),
          SizedBox(height: 52, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [for (final species in <String?>[null, ...allListings.map((item) => item.speciesName).toSet()]) Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(species ?? 'All animals'), selected: _species == species, onSelected: (_) => setState(() => _species = species)))])),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(child: Text('${listings.length} animals')),
              FilterChip(key: const Key('market-sort-price'), label: const Text('Price: low first'), selected: _sortByPrice, onSelected: (value) => setState(() => _sortByPrice = value)),
            ]),
          ),
          if (listings.isEmpty) const Expanded(child: Center(child: Text('No animals match your search.'))) else Expanded(child: RefreshIndicator(
          onRefresh: () async {
            final next = widget.api.getListings();
            setState(() => _result = next);
            await next;
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: listings.length,
            itemBuilder: (context, index) {
              final item = listings[index];
              return Card(
                child: ListTile(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => ListingDetailPage(
                        api: widget.api, listingId: item.id,
                      ),
                    ),
                  ),
                  leading: item.photoUrls.isEmpty
                      ? const Icon(Icons.pets_outlined, size: 34)
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            Uri.parse(apiBaseUrl).resolve(item.photoUrls.first).toString(),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.pets_outlined, size: 34),
                          ),
                        ),
                  title: Text(item.title),
                  subtitle: Text('${item.speciesName} • ${item.region}\nSeller: ${item.sellerName}'),
                  isThreeLine: true,
                  trailing: Text(item.displayPrice, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              );
            },
          ),
        )),
        ]);
      },
    );
  }
}

class UpcomingPage extends StatelessWidget {
  const UpcomingPage({required this.icon, required this.title, required this.message, super.key});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 58),
            const SizedBox(height: 18),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class AccountPage extends StatefulWidget {
  const AccountPage({required this.api, super.key});
  final ApiClient api;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _token = TextEditingController();
  final _business = TextEditingController();
  Map<String, dynamic>? _profile;
  bool _register = false;
  bool _busy = false;
  bool _adultConfirmed = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await widget.api.me();
      if (mounted) { setState(() => _profile = profile); }
    } catch (_) {
      // Expired sessions are handled by the API client on the next login.
    }
  }

  Future<void> _act(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await action();
    } on ApiFailure catch (error) {
      if (mounted) { setState(() => _message = error.message); }
    } catch (_) {
      if (mounted) { setState(() => _message = 'Network error. Please try again.'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _token.dispose();
    _business.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Your account', style: Theme.of(context).textTheme.headlineSmall),
        if (animaDemoMode) Card(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('DEMO ACCOUNTS',
                  style: TextStyle(fontWeight: FontWeight.bold)),
                const Text(
                  'These sample logins exist only after local setup. '
                  'No identity is verified and no payment is available.',
                ),
                const SizedBox(height: 8),
                for (final email in const [
                  'buyer@demo.anima.invalid',
                  'seller@demo.anima.invalid',
                ]) TextButton(
                  onPressed: () {
                    _email.text = email;
                    setState(() => _register = false);
                  },
                  child: Text('Use ${email.startsWith('buyer') ? 'buyer' : 'seller'} email'),
                ),
                const Text(
                  'Enter the local password you configured in the demo '
                  'environment. Passwords are never bundled in this APK.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (profile == null) ...[
          Wrap(
            spacing: 12,
            children: [
              ChoiceChip(label: const Text('Sign in'), selected: !_register, onSelected: (_) => setState(() => _register = false)),
              ChoiceChip(label: const Text('Register'), selected: _register, onSelected: (_) => setState(() => _register = true)),
            ],
          ),
          const SizedBox(height: 14),
          Form(
            key: _formKey,
            child: Column(
              children: [
                if (_register) TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Display name'),
                  validator: (value) => value == null || value.trim().length < 2 ? 'Enter your name' : null,
                ),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (value) => value == null || !value.contains('@') ? 'Enter a valid email' : null,
                ),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                  validator: (value) => value == null || value.length < 10 ? 'Use at least 10 characters' : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : () {
              if (!_formKey.currentState!.validate()) { return; }
              _act(() async {
                if (_register) {
                  await widget.api.register(email: _email.text.trim(), displayName: _name.text.trim(), password: _password.text);
                  if (mounted) { setState(() => _message = 'Account registered. Check your email for a verification token; then sign in.'); }
                } else {
                  await widget.api.login(_email.text.trim(), _password.text);
                  final profile = await widget.api.me();
                  if (mounted) { setState(() => _profile = profile); }
                }
              });
            },
            child: Text(_register ? 'Register' : 'Sign in'),
          ),
          if (!_register)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () async {
                        final recovered = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (context) => PasswordRecoveryPage(
                              api: widget.api,
                              initialEmail: _email.text.trim(),
                            ),
                          ),
                        );
                        if (recovered == true && mounted) {
                          setState(() {
                            _password.clear();
                            _message = 'Password updated. Sign in with your new password.';
                          });
                        }
                      },
                child: const Text('Forgot password?'),
              ),
            ),
          const SizedBox(height: 16),
          TextField(controller: _token, decoration: const InputDecoration(labelText: 'Email verification token')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _act(() async {
              await widget.api.verifyEmail(_email.text.trim(), _token.text.trim());
              if (mounted) { setState(() => _message = 'Email verified. You may now sign in.'); }
            }),
            child: const Text('Verify email'),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => _act(() async {
              await widget.api.resendVerification(_email.text.trim());
              if (mounted) { setState(() => _message =
                'If verification is still needed, a new code will be emailed. Repeated requests may be limited.'); }
            }),
            child: const Text('Resend verification code'),
          ),
        ] else ...[
          ListTile(title: Text(profile['display_name']?.toString() ?? ''), subtitle: Text(profile['email']?.toString() ?? '')),
          ListTile(
            leading: Icon(profile['email_verified'] == true ? Icons.verified : Icons.warning_amber_outlined),
            title: Text(profile['email_verified'] == true ? 'Email verified' : 'Email not verified'),
            subtitle: Text('Seller status: ${profile['seller_status'] ?? 'Not applied'}'),
          ),
          if (profile['email_verified'] != true) ...[
            TextField(
              controller: _token,
              decoration: const InputDecoration(labelText: 'Email verification token'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _act(() async {
                await widget.api.verifyEmail(profile['email']?.toString() ?? '', _token.text.trim());
                await _loadProfile();
                if (mounted) { setState(() => _message = 'Your email is verified.'); }
              }),
              child: const Text('Verify email'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _act(() async {
                await widget.api.resendVerification(profile['email']?.toString() ?? '');
                if (mounted) { setState(() => _message =
                  'If verification is still needed, a new code will be emailed. Repeated requests may be limited.'); }
              }),
              child: const Text('Resend verification code'),
            ),
          ],
          if (profile['seller_status'] == null && profile['email_verified'] == true) ...[
            TextField(controller: _business, decoration: const InputDecoration(labelText: 'Breeder or seller business name')),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('I confirm I am an adult and eligible to apply as a seller'),
              value: _adultConfirmed,
              onChanged: _busy ? null : (checked) => setState(() => _adultConfirmed = checked ?? false),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _busy || !_adultConfirmed ? null : () => _act(() async {
                await widget.api.applyAsSeller(_business.text.trim(), adultAttested: _adultConfirmed);
                await _loadProfile();
                if (mounted) { setState(() => _message = 'Application submitted for staff review. Approval is not automatic.'); }
              }),
              child: const Text('Apply to become a seller (adults only)'),
            ),
          ],
          if (profile['seller_status'] == 'pending' || profile['seller_status'] == 'approved') ...[
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => SellerListingsPage(api: widget.api),
                ),
              ),
              icon: const Icon(Icons.pets_outlined),
              label: const Text('Manage animal listings'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => SellerMediaPage(api: widget.api),
                ),
              ),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Upload animal photos or verification'),
            ),
          ],
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => OrderIntentsPage(api: widget.api),
              ),
            ),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('My order requests'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => BlockedAccountsPage(api: widget.api),
              ),
            ),
            icon: const Icon(Icons.block),
            label: const Text('Manage blocked accounts'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : () async {
              final revoked = await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (context) => RevokeSessionsPage(api: widget.api),
                ),
              );
              if (revoked == true && mounted) {
                setState(() {
                  _profile = null;
                  _password.clear();
                  _message = 'Signed out of all devices. Sign in again to continue.';
                });
              }
            },
            icon: const Icon(Icons.phonelink_lock_outlined),
            label: const Text('Sign out on all devices'),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => _act(() async {
              await widget.api.logout();
              if (mounted) { setState(() => _profile = null); }
            }),
            child: const Text('Sign out'),
          ),
        ],
        if (_busy) const LinearProgressIndicator(),
        if (_message.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(_message),
        ),
      ],
    );
  }
}
