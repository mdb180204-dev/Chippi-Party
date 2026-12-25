import 'owner_configuration_screen.dart';
import 'public_id_management_screen.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:country_picker/country_picker.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'services/auth_service.dart';
import 'services/identity_service.dart';
import 'widgets/colorful_public_id.dart';
import 'wallet_screen.dart';
import 'vip_screen.dart';
import 'social_screen.dart';
import 'gift_wall_screen.dart';
import 'diamond_exchange_screen.dart';
import 'agency_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color _bg = Color(0xFF120B24);
  static const Color _panel = Color(0xFF24143B);
  static const Color _card = Color(0xFF302047);
  static const Color _pink = Color(0xFFFF4FA3);
  final _db = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    IdentityService().ensureUserId().catchError((error) {
      debugPrint('User ID allocation failed: $error');
      return '';
    });
  }

  DocumentReference<Map<String, dynamic>> get _profileRef {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return _db.collection('users').doc(uid);
  }

  Future<void> _changePhoto() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1000,
        maxHeight: 1000,
      );
      if (picked == null) return;

      final originalSize = await picked.length();
      if (originalSize > 5 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile photos must be 5 MB or smaller. Please choose another image.')),
          );
        }
        return;
      }

      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 78,
        maxWidth: 720,
        maxHeight: 720,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Adjust Profile Photo',
            toolbarColor: _panel,
            toolbarWidgetColor: Colors.white,
            activeControlsWidgetColor: _pink,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
          ),
        ],
      );
      if (cropped == null) return;

      final bytes = await cropped.readAsBytes();
      if (bytes.length > 450000) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This photo could not be compressed enough to save safely. Please crop it closer or choose a smaller image.')),
          );
        }
        return;
      }

      await IdentityService().ensureUserId();
      final currentProfile = await _profileRef.get();
      final currentData = currentProfile.data() ?? <String, dynamic>{};
      await _profileRef.set({
        'name': (currentData['name'] ?? user.displayName ?? 'Chippi Party User').toString(),
        'country': (currentData['country'] ?? 'Bangladesh').toString(),
        'gender': (currentData['gender'] ?? 'Not selected').toString(),
        'imageBase64': base64Encode(bytes),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Photo update failed: $e')),
        );
      }
    }
  }

  Future<void> _editProfile(Map<String, dynamic> data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final name = TextEditingController(text: (data['name'] ?? user.displayName ?? '').toString());
    final country = TextEditingController(text: (data['country'] ?? 'Bangladesh').toString());
    final description = TextEditingController(text: (data['description'] ?? '').toString());
    final gender = ValueNotifier<String>((data['gender'] ?? 'Not selected').toString());
    DateTime? birthDate;
    final rawDate = data['birthDate'];
    if (rawDate is Timestamp) birthDate = rawDate.toDate();
    if (rawDate is String && rawDate.isNotEmpty) birthDate = DateTime.tryParse(rawDate);
    DateTime? selectedDate = birthDate;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Edit Profile', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 18),
                TextField(controller: name, maxLength: 30, decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person))),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    showCountryPicker(
                      context: context,
                      showPhoneCode: false,
                      countryListTheme: const CountryListThemeData(
                        backgroundColor: _panel,
                        textStyle: TextStyle(color: Colors.white),
                        searchTextStyle: TextStyle(color: Colors.white),
                        inputDecoration: InputDecoration(
                          hintText: 'Search country',
                          hintStyle: TextStyle(color: Colors.white54),
                          prefixIcon: Icon(Icons.search, color: _pink),
                        ),
                      ),
                      onSelect: (selected) => setSheetState(() => country.text = selected.name),
                    );
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Country', prefixIcon: Icon(Icons.public), suffixIcon: Icon(Icons.arrow_drop_down)),
                    child: Text(country.text, style: const TextStyle(color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(controller: description, maxLength: 160, maxLines: 3,
                  decoration: const InputDecoration(labelText: 'About me', alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.edit_note_rounded))),
                const SizedBox(height: 12),
                ValueListenableBuilder<String>(
                  valueListenable: gender,
                  builder: (_, value, __) => DropdownButtonFormField<String>(
                    value: ['Male', 'Female', 'Not selected'].contains(value) ? value : 'Not selected',
                    decoration: const InputDecoration(labelText: 'Gender', prefixIcon: Icon(Icons.wc)),
                    items: const ['Male', 'Female', 'Not selected'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) { if (v != null) gender.value = v; },
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month),
                  label: Text(selectedDate == null ? 'Select date of birth' : '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}'),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(context: context, initialDate: selectedDate ?? DateTime(2000, 1, 1), firstDate: DateTime(1900), lastDate: now);
                    if (picked != null) setSheetState(() => selectedDate = picked);
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(width: double.infinity, child: FilledButton(
                  onPressed: saving ? null : () async {
                    final cleanName = name.text.trim();
                    final cleanCountry = country.text.trim();
                    if (cleanName.isEmpty || cleanCountry.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name and country are required.')));
                      return;
                    }
                    setSheetState(() => saving = true);
                    try {
                      // Allocate the mandatory public ID and registry before the
                      // profile write so first-save timing cannot race initState.
                      await IdentityService().ensureUserId();
                      await _profileRef.set({
                        'name': cleanName,
                        'country': cleanCountry,
                        'description': description.text.trim(),
                        'gender': gender.value,
                        'birthDate': selectedDate == null ? null : Timestamp.fromDate(selectedDate!),
                        'updatedAt': FieldValue.serverTimestamp(),
                      }, SetOptions(merge: true));
                      if ((user.displayName ?? '') != cleanName) await user.updateDisplayName(cleanName);
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                    } catch (e) {
                      if (sheetContext.mounted) ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(content: Text('Could not save profile: $e')));
                    } finally {
                      if (sheetContext.mounted) setSheetState(() => saving = false);
                    }
                  },
                  child: Text(saving ? 'Saving...' : 'Save Profile'),
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _copyUserId(String userId) async {
    await Clipboard.setData(ClipboardData(text: userId));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User ID copied.')),
      );
    }
  }

  Future<void> _signOut() async {
    try {
      await AuthService().signOut();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sign out failed: $e')));
    }
  }

  String _dateText(dynamic value) {
    DateTime? date;
    if (value is Timestamp) date = value.toDate();
    if (value is String) date = DateTime.tryParse(value);
    if (date == null) return 'Not set';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _ageText(dynamic value) {
    DateTime? date;
    if (value is Timestamp) date = value.toDate();
    if (value is String && value.isNotEmpty) date = DateTime.tryParse(value);
    if (date == null) return 'Not set';
    final now = DateTime.now();
    var age = now.year - date.year;
    if (now.month < date.month || (now.month == date.month && now.day < date.day)) age--;
    return age >= 0 ? '$age years' : 'Not set';
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Please sign in again.')));
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _panel,
        title: const Text('My Profile', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [IconButton(tooltip: 'Edit profile', onPressed: () => _profileRef.get().then((s) => _editProfile(s.data() ?? {})), icon: const Icon(Icons.edit))],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _profileRef.snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? <String, dynamic>{};
          final name = (data['name'] ?? user.displayName ?? 'Chippi Party User').toString();
          final country = (data['country'] ?? 'Not set').toString();
          final gender = (data['gender'] ?? 'Not set').toString();
          final description = (data['description'] ?? '').toString();
          final level = (data['level'] ?? 1).toString();
          final vip = (data['vipStatus'] ?? 'Normal').toString();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF7138B8), Color(0xFFB52F83), Color(0xFF321B58)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0x66FF83BE)),
                  boxShadow: const [BoxShadow(color: Color(0x443F1B68), blurRadius: 20, offset: Offset(0, 9))],
                ),
                child: Column(children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFFFC45C), width: 2),
                          boxShadow: const [BoxShadow(color: Color(0x55FF4FA3), blurRadius: 14)],
                        ),
                        child: CircleAvatar(
                        radius: 46,
                        backgroundColor: _card,
                        backgroundImage: data['imageBase64'] is String
                            ? null
                            : (user.photoURL != null ? NetworkImage(user.photoURL!) : null),
                        child: data['imageBase64'] is String
                            ? ClipOval(
                                child: Image.memory(
                                  base64Decode(data['imageBase64'] as String),
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.person, size: 52),
                                ),
                              )
                            : (user.photoURL == null ? const Icon(Icons.person, size: 52, color: Colors.white) : null),
                      ),
                      ),
                      Material(
                        color: _pink,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Change profile photo',
                          onPressed: _changePhoto,
                          icon: const Icon(Icons.camera_alt, size: 18, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                     style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, letterSpacing: .2)),
                  const SizedBox(height: 5),
                  Container(
                    margin: const EdgeInsets.only(top: 5),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('User ID: ', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 190),
                          child: ColorfulPublicId(
                            value: (data['userId'] ?? 'Assigning...').toString(),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: data['userId'] is String ? () => _copyUserId(data['userId'] as String) : null,
                          borderRadius: BorderRadius.circular(20),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.copy, size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (user.email != null) ...[const SizedBox(height: 5), Text(user.email!, style: const TextStyle(color: Colors.white70))],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                     style: FilledButton.styleFrom(
                       backgroundColor: const Color(0xFFFFC45C),
                       foregroundColor: const Color(0xFF32144F),
                       padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                     ),
                     onPressed: () => _editProfile(data),
                     icon: const Icon(Icons.edit_rounded),
                     label: const Text('Edit Profile', style: TextStyle(fontWeight: FontWeight.w900)),
                   ),
                ]),
              ),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: _statCard(Icons.star, 'Level', level)),
                const SizedBox(width: 10),
                Expanded(child: _statCard(Icons.workspace_premium, 'VIP', vip)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _statCard(Icons.people, 'Followers', (data['followerCount'] ?? 0).toString())),
                const SizedBox(width: 10),
                Expanded(child: _statCard(Icons.visibility, 'Visitors', (data['profileVisitCount'] ?? 0).toString())),
              ]),
              const SizedBox(height: 10),
              const SizedBox(height: 20),
              _sectionTitle('Personal Information'),
              _infoTile(Icons.public, 'Country', country),
              _infoTile(Icons.wc, 'Gender', gender),
              _infoTile(Icons.cake, 'Date of Birth', _dateText(data['birthDate'])),
              _infoTile(Icons.calendar_today, 'Age', _ageText(data['birthDate'])),
              if (description.isNotEmpty) _infoTile(Icons.info_outline, 'About Me', description),
              const SizedBox(height: 12),
              _sectionTitle('Account'),
              _actionTile(Icons.account_balance_wallet, 'My Wallet', 'CC, Diamonds and USD', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()))),
              _actionTile(Icons.workspace_premium, 'VIP & Level', 'Membership levels and benefits', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen()))),
              _actionTile(Icons.people_alt, 'My Social', 'Profile visitors, followers and following', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialScreen()))),
              _actionTile(Icons.card_giftcard, 'Gift Wall', 'See gifts received from friends', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftWallScreen()))),
              _actionTile(Icons.diamond, 'Diamond Exchange', 'Host payout request and history', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiamondExchangeScreen()))),
              _actionTile(Icons.business_center, 'Agency & Host', 'Agency management and Host invitations', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgencyScreen()))),
              _actionTile(Icons.lock_outline, 'Privacy & Security', 'Account privacy settings', () => _showInfo('Privacy & Security', 'Privacy controls will be connected with the account settings service.')),
              FutureBuilder<HttpsCallableResult<dynamic>>(
                future: FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable('getMyPlatformRole').call(),
                builder: (context, roleSnapshot) {
                  final role = roleSnapshot.data?.data['role']?.toString() ?? '';
                  if (role != 'Owner' && role != 'Manager') return const SizedBox.shrink();
                  return Column(children: [
                    _actionTile(Icons.badge_outlined, 'User ID & Room Number Requests', 'Review feedback and assign custom public IDs', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PublicIdManagementScreen()))),
                    if (role == 'Owner')
                      _actionTile(Icons.admin_panel_settings, 'Owner Configuration', 'Manage platform settings', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerConfigurationScreen()))),
                  ]);
                },
              ),
              _actionTile(Icons.settings, 'Settings', 'Profile and app preferences', () => _showInfo('Settings', 'Profile and app preferences.')),
              _actionTile(Icons.help_outline, 'Help & Support', 'Get help with Chippi Party', () => _showInfo('Help & Support', 'Please contact Chippi Party support when support channels are configured.')),
              _actionTile(Icons.logout, 'Sign Out', 'Sign out of this account', _signOut, danger: true),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 9, top: 13),
    child: Row(children: [
      Container(width: 4, height: 19, decoration: BoxDecoration(color: _pink, borderRadius: BorderRadius.circular(5))),
      const SizedBox(width: 9),
      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
    ]),
  );

  Widget _statCard(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
    child: Column(children: [Icon(icon, color: _pink, size: 25), const SizedBox(height: 7), Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))]),
  );

  Widget _infoTile(IconData icon, String title, String value) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: _pink), title: Text(title), trailing: Text(value, style: const TextStyle(color: Colors.white70))),
  );

  Widget _actionTile(IconData icon, String title, String subtitle, VoidCallback onTap, {bool danger = false}) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    decoration: BoxDecoration(
      color: _card, borderRadius: BorderRadius.circular(16),
      border: Border.all(color: danger ? Colors.redAccent.withValues(alpha: .28) : const Color(0xFF70459A).withValues(alpha: .38)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: Container(
        width: 40, height: 40,
        decoration: BoxDecoration(
          color: (danger ? Colors.redAccent : _pink).withValues(alpha: .13),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: danger ? Colors.redAccent : _pink, size: 21),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 11)),
      trailing: Icon(Icons.chevron_right_rounded, color: danger ? Colors.redAccent : Colors.white54),
      onTap: onTap,
    ),
  );

  void _showInfo(String title, String message) => showDialog<void>(context: context, builder: (context) => AlertDialog(
    backgroundColor: _panel, title: Text(title), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
  ));
}
