import 'dart:async';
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
  static final List<String> _countries = ["Afghanistan","Albania","Algeria","Andorra","Angola","Antigua and Barbuda","Argentina","Armenia","Australia","Austria","Azerbaijan","Bahamas","Bahrain","Bangladesh","Barbados","Belarus","Belgium","Belize","Benin","Bhutan","Bolivia","Bosnia and Herzegovina","Botswana","Brazil","Brunei","Bulgaria","Burkina Faso","Burundi","Cabo Verde","Cambodia","Cameroon","Canada","Central African Republic","Chad","Chile","China","Colombia","Comoros","Congo","Costa Rica","Croatia","Cuba","Cyprus","Czechia","Democratic Republic of the Congo","Denmark","Djibouti","Dominica","Dominican Republic","Ecuador","Egypt","El Salvador","Equatorial Guinea","Eritrea","Estonia","Eswatini","Ethiopia","Fiji","Finland","France","Gabon","Gambia","Georgia","Germany","Ghana","Greece","Grenada","Guatemala","Guinea","Guinea-Bissau","Guyana","Haiti","Honduras","Hungary","Iceland","India","Indonesia","Iran","Iraq","Ireland","Israel","Italy","Jamaica","Japan","Jordan","Kazakhstan","Kenya","Kiribati","Kuwait","Kyrgyzstan","Laos","Latvia","Lebanon","Lesotho","Liberia","Libya","Liechtenstein","Lithuania","Luxembourg","Madagascar","Malawi","Malaysia","Maldives","Mali","Malta","Marshall Islands","Mauritania","Mauritius","Mexico","Micronesia","Moldova","Monaco","Mongolia","Montenegro","Morocco","Mozambique","Myanmar","Namibia","Nauru","Nepal","Netherlands","New Zealand","Nicaragua","Niger","Nigeria","North Korea","North Macedonia","Norway","Oman","Pakistan","Palau","Palestine","Panama","Papua New Guinea","Paraguay","Peru","Philippines","Poland","Portugal","Qatar","Romania","Russia","Rwanda","Saint Kitts and Nevis","Saint Lucia","Saint Vincent and the Grenadines","Samoa","San Marino","Sao Tome and Principe","Saudi Arabia","Senegal","Serbia","Seychelles","Sierra Leone","Singapore","Slovakia","Slovenia","Solomon Islands","Somalia","South Africa","South Korea","South Sudan","Spain","Sri Lanka","Sudan","Suriname","Sweden","Switzerland","Syria","Tajikistan","Tanzania","Thailand","Timor-Leste","Togo","Tonga","Trinidad and Tobago","Tunisia","Turkey","Turkmenistan","Tuvalu","Uganda","Ukraine","United Arab Emirates","United Kingdom","United States","Uruguay","Uzbekistan","Vanuatu","Vatican City","Venezuela","Vietnam","Yemen","Zambia","Zimbabwe"].toList()..sort();
  final _db = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_recoverLostPhotoSelection());
    IdentityService().ensureUserId().catchError((error) {
      debugPrint('User ID allocation failed: $error');
      return '';
    });
  }

  DocumentReference<Map<String, dynamic>> get _profileRef {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return _db.collection('users').doc(uid);
  }

  Future<void> _recoverLostPhotoSelection() async {
    // Android may destroy the Flutter activity while the system photo picker
    // is open. Recover the selected image when the app process is recreated.
    try {
      final response = await ImagePicker().retrieveLostData();
      if (response.isEmpty) return;
      final files = response.files;
      if (files != null && files.isNotEmpty) {
        await _processSelectedPhoto(files.first);
      } else if (response.exception != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not recover selected photo: ${response.exception}')),
        );
      }
    } catch (e) {
      debugPrint('Lost photo recovery failed: $e');
    }
  }

  Future<void> _changePhoto() async {
    if (FirebaseAuth.instance.currentUser == null) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1000,
        maxHeight: 1000,
      );
      if (picked == null || !mounted) return;
      await _processSelectedPhoto(picked);
    } catch (e, stack) {
      debugPrint('Gallery photo selection failed: $e\\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select photo: $e')),
        );
      }
    }
  }

  Future<void> _processSelectedPhoto(XFile picked) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !mounted) return;
    try {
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
      if (cropped == null || !mounted) return;

      final bytes = await cropped.readAsBytes();
      if (bytes.length > 450000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image is larger than 450 KB. Please choose a smaller image and try again.')),
        );
        return;
      }

      final currentProfile = await _profileRef.get();
      final currentData = currentProfile.data() ?? <String, dynamic>{};
      await _profileRef.set({
        'name': (currentData['name'] ?? user.displayName ?? 'Chippi Party User').toString(),
        'country': (currentData['country'] ?? 'Bangladesh').toString(),
        'gender': (currentData['gender'] ?? 'Not selected').toString(),
        'signature': (currentData['signature'] ?? '').toString(),
        'birthDate': currentData['birthDate'],
        'imageBase64': base64Encode(bytes),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated successfully.')),
        );
      }
    } catch (e, stack) {
      debugPrint('Profile photo processing failed: $e\\n$stack');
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
    final currentCountry = (data['country'] ?? 'Bangladesh').toString();
    String selectedCountry = _countries.contains(currentCountry) ? currentCountry : 'Bangladesh';
    final signature = TextEditingController(text: (data['signature'] ?? '').toString());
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
                StatefulBuilder(builder: (context, setCountryState) => DropdownButtonFormField<String>(
                  value: selectedCountry,
                  isExpanded: true,
                  menuMaxHeight: 420,
                  decoration: const InputDecoration(labelText: 'Country', prefixIcon: Icon(Icons.public)),
                  items: _countries.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (v) { if (v != null) setCountryState(() => selectedCountry = v); },
                )),
                const SizedBox(height: 12),
                TextField(controller: signature, maxLength: 80, maxLines: 2, decoration: const InputDecoration(labelText: 'Signature', hintText: 'Write a short signature', prefixIcon: Icon(Icons.edit_note))),
                const SizedBox(height: 12),
                ValueListenableBuilder<String>(
                  valueListenable: gender,
                  builder: (_, value, __) => DropdownButtonFormField<String>(
                    value: ['Male', 'Female', 'Other', 'Not selected'].contains(value) ? value : 'Not selected',
                    decoration: const InputDecoration(labelText: 'Gender', prefixIcon: Icon(Icons.wc)),
                    items: const ['Male', 'Female', 'Other', 'Not selected'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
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
                    if (cleanName.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name is required.')));
                      return;
                    }
                    setSheetState(() => saving = true);
                    try {
                      await _profileRef.set({
                        'name': cleanName,
                        'country': selectedCountry,
                        'signature': signature.text.trim(),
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
    final normalizedId = userId.trim();
    if (!RegExp(r'^\\d{7}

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
          final signatureText = (data['signature'] ?? '').toString();
          final cc = (data['cc'] ?? 0).toString();
          final diamonds = (data['diamonds'] ?? 0).toString();
          final level = (data['level'] ?? 1).toString();
          final vip = (data['vipStatus'] ?? 'Normal').toString();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF54258A), Color(0xFF922D83), Color(0xFF321B58)]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 48,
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
                  Text(name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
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
                        IconButton(
                          tooltip: 'Copy 7-digit User ID',
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          padding: EdgeInsets.zero,
                          onPressed: data['userId'] is String &&
                                  RegExp(r'^\\d{7}
                      ],
                    ),
                  ),
                  if (user.email != null) ...[const SizedBox(height: 5), Text(user.email!, style: const TextStyle(color: Colors.white70))],
                  const SizedBox(height: 14),
                  FilledButton.tonalIcon(onPressed: () => _editProfile(data), icon: const Icon(Icons.edit), label: const Text('Edit Profile')),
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
              Row(children: [
                Expanded(child: _statCard(Icons.monetization_on, 'Chippi Coin', '$cc CC')),
                const SizedBox(width: 10),
                Expanded(child: _statCard(Icons.diamond, 'Diamonds', diamonds)),
              ]),
              const SizedBox(height: 20),
              _sectionTitle('Personal Information'),
              _infoTile(Icons.public, 'Country', country),
              if (signatureText.isNotEmpty) _infoTile(Icons.edit_note, 'Signature', signatureText),
              _infoTile(Icons.wc, 'Gender', gender),
              _infoTile(Icons.cake, 'Date of Birth', _dateText(data['birthDate'])),
              const SizedBox(height: 12),
              _sectionTitle('Account'),
              _actionTile(Icons.account_balance_wallet, 'My Wallet', 'CC, Diamonds and USD', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()))),
              _actionTile(Icons.workspace_premium, 'VIP & Level', 'Membership levels and benefits', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen()))),
              _actionTile(Icons.people_alt, 'My Social', 'Profile visitors, followers and following', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialScreen()))),
              _actionTile(Icons.card_giftcard, 'Gift Wall', 'See gifts received from friends', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftWallScreen()))),
              _actionTile(Icons.diamond, 'Diamond Exchange', 'Host payout request and history', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiamondExchangeScreen()))),
              _actionTile(Icons.business_center, 'Agency & Host', 'Agency management and Host invitations', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgencyScreen()))),
              _actionTile(Icons.lock_outline, 'Privacy & Security', 'Account privacy settings', () => _showInfo('Privacy & Security', 'Privacy controls will be connected with the account settings service.')),
              _actionTile(Icons.settings, 'Settings', 'Profile and app preferences', () => _showInfo('Settings', 'More settings will be added after the Fofochat feature videos are reviewed.')),
              _actionTile(Icons.help_outline, 'Help & Support', 'Get help with Chippi Party', () => _showInfo('Help & Support', 'Please contact Chippi Party support when support channels are configured.')),
              _actionTile(Icons.logout, 'Sign Out', 'Sign out of this account', _signOut, danger: true),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(padding: const EdgeInsets.only(bottom: 8, top: 8), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.pinkAccent)));

  Widget _statCard(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
    child: Column(children: [Icon(icon, color: _pink, size: 25), const SizedBox(height: 7), Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))]),
  );

  Widget _infoTile(IconData icon, String title, String value) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: _pink), title: Text(title), trailing: Text(value, style: const TextStyle(color: Colors.white70))),
  );

  Widget _actionTile(IconData icon, String title, String subtitle, VoidCallback onTap, {bool danger = false}) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: danger ? Colors.redAccent : _pink), title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: onTap),
  );

  void _showInfo(String title, String message) => showDialog<void>(context: context, builder: (context) => AlertDialog(
    backgroundColor: _panel, title: Text(title), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
  ));
}
).hasMatch(normalizedId)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your 7-digit User ID is not ready yet. Please try again shortly.')),
        );
      }
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: normalizedId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User ID copied successfully.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not copy User ID: $error')),
        );
      }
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
          final signatureText = (data['signature'] ?? '').toString();
          final cc = (data['cc'] ?? 0).toString();
          final diamonds = (data['diamonds'] ?? 0).toString();
          final level = (data['level'] ?? 1).toString();
          final vip = (data['vipStatus'] ?? 'Normal').toString();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF54258A), Color(0xFF922D83), Color(0xFF321B58)]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 48,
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
                  Text(name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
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
                  FilledButton.tonalIcon(onPressed: () => _editProfile(data), icon: const Icon(Icons.edit), label: const Text('Edit Profile')),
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
              Row(children: [
                Expanded(child: _statCard(Icons.monetization_on, 'Chippi Coin', '$cc CC')),
                const SizedBox(width: 10),
                Expanded(child: _statCard(Icons.diamond, 'Diamonds', diamonds)),
              ]),
              const SizedBox(height: 20),
              _sectionTitle('Personal Information'),
              _infoTile(Icons.public, 'Country', country),
              if (signatureText.isNotEmpty) _infoTile(Icons.edit_note, 'Signature', signatureText),
              _infoTile(Icons.wc, 'Gender', gender),
              _infoTile(Icons.cake, 'Date of Birth', _dateText(data['birthDate'])),
              const SizedBox(height: 12),
              _sectionTitle('Account'),
              _actionTile(Icons.account_balance_wallet, 'My Wallet', 'CC, Diamonds and USD', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()))),
              _actionTile(Icons.workspace_premium, 'VIP & Level', 'Membership levels and benefits', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen()))),
              _actionTile(Icons.people_alt, 'My Social', 'Profile visitors, followers and following', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialScreen()))),
              _actionTile(Icons.card_giftcard, 'Gift Wall', 'See gifts received from friends', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftWallScreen()))),
              _actionTile(Icons.diamond, 'Diamond Exchange', 'Host payout request and history', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiamondExchangeScreen()))),
              _actionTile(Icons.business_center, 'Agency & Host', 'Agency management and Host invitations', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgencyScreen()))),
              _actionTile(Icons.lock_outline, 'Privacy & Security', 'Account privacy settings', () => _showInfo('Privacy & Security', 'Privacy controls will be connected with the account settings service.')),
              _actionTile(Icons.settings, 'Settings', 'Profile and app preferences', () => _showInfo('Settings', 'More settings will be added after the Fofochat feature videos are reviewed.')),
              _actionTile(Icons.help_outline, 'Help & Support', 'Get help with Chippi Party', () => _showInfo('Help & Support', 'Please contact Chippi Party support when support channels are configured.')),
              _actionTile(Icons.logout, 'Sign Out', 'Sign out of this account', _signOut, danger: true),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(padding: const EdgeInsets.only(bottom: 8, top: 8), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.pinkAccent)));

  Widget _statCard(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
    child: Column(children: [Icon(icon, color: _pink, size: 25), const SizedBox(height: 7), Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))]),
  );

  Widget _infoTile(IconData icon, String title, String value) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: _pink), title: Text(title), trailing: Text(value, style: const TextStyle(color: Colors.white70))),
  );

  Widget _actionTile(IconData icon, String title, String subtitle, VoidCallback onTap, {bool danger = false}) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: danger ? Colors.redAccent : _pink), title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: onTap),
  );

  void _showInfo(String title, String message) => showDialog<void>(context: context, builder: (context) => AlertDialog(
    backgroundColor: _panel, title: Text(title), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
  ));
}
).hasMatch((data['userId'] as String).trim())
                              ? () => _copyUserId(data['userId'] as String)
                              : null,
                          icon: const Icon(Icons.copy, size: 16, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  if (user.email != null) ...[const SizedBox(height: 5), Text(user.email!, style: const TextStyle(color: Colors.white70))],
                  const SizedBox(height: 14),
                  FilledButton.tonalIcon(onPressed: () => _editProfile(data), icon: const Icon(Icons.edit), label: const Text('Edit Profile')),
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
              Row(children: [
                Expanded(child: _statCard(Icons.monetization_on, 'Chippi Coin', '$cc CC')),
                const SizedBox(width: 10),
                Expanded(child: _statCard(Icons.diamond, 'Diamonds', diamonds)),
              ]),
              const SizedBox(height: 20),
              _sectionTitle('Personal Information'),
              _infoTile(Icons.public, 'Country', country),
              if (signatureText.isNotEmpty) _infoTile(Icons.edit_note, 'Signature', signatureText),
              _infoTile(Icons.wc, 'Gender', gender),
              _infoTile(Icons.cake, 'Date of Birth', _dateText(data['birthDate'])),
              const SizedBox(height: 12),
              _sectionTitle('Account'),
              _actionTile(Icons.account_balance_wallet, 'My Wallet', 'CC, Diamonds and USD', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()))),
              _actionTile(Icons.workspace_premium, 'VIP & Level', 'Membership levels and benefits', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen()))),
              _actionTile(Icons.people_alt, 'My Social', 'Profile visitors, followers and following', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialScreen()))),
              _actionTile(Icons.card_giftcard, 'Gift Wall', 'See gifts received from friends', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftWallScreen()))),
              _actionTile(Icons.diamond, 'Diamond Exchange', 'Host payout request and history', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiamondExchangeScreen()))),
              _actionTile(Icons.business_center, 'Agency & Host', 'Agency management and Host invitations', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgencyScreen()))),
              _actionTile(Icons.lock_outline, 'Privacy & Security', 'Account privacy settings', () => _showInfo('Privacy & Security', 'Privacy controls will be connected with the account settings service.')),
              _actionTile(Icons.settings, 'Settings', 'Profile and app preferences', () => _showInfo('Settings', 'More settings will be added after the Fofochat feature videos are reviewed.')),
              _actionTile(Icons.help_outline, 'Help & Support', 'Get help with Chippi Party', () => _showInfo('Help & Support', 'Please contact Chippi Party support when support channels are configured.')),
              _actionTile(Icons.logout, 'Sign Out', 'Sign out of this account', _signOut, danger: true),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(padding: const EdgeInsets.only(bottom: 8, top: 8), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.pinkAccent)));

  Widget _statCard(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
    child: Column(children: [Icon(icon, color: _pink, size: 25), const SizedBox(height: 7), Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))]),
  );

  Widget _infoTile(IconData icon, String title, String value) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: _pink), title: Text(title), trailing: Text(value, style: const TextStyle(color: Colors.white70))),
  );

  Widget _actionTile(IconData icon, String title, String subtitle, VoidCallback onTap, {bool danger = false}) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: danger ? Colors.redAccent : _pink), title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: onTap),
  );

  void _showInfo(String title, String message) => showDialog<void>(context: context, builder: (context) => AlertDialog(
    backgroundColor: _panel, title: Text(title), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
  ));
}
).hasMatch(normalizedId)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your 7-digit User ID is not ready yet. Please try again shortly.')),
        );
      }
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: normalizedId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User ID copied successfully.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not copy User ID: $error')),
        );
      }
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
          final signatureText = (data['signature'] ?? '').toString();
          final cc = (data['cc'] ?? 0).toString();
          final diamonds = (data['diamonds'] ?? 0).toString();
          final level = (data['level'] ?? 1).toString();
          final vip = (data['vipStatus'] ?? 'Normal').toString();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF54258A), Color(0xFF922D83), Color(0xFF321B58)]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 48,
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
                  Text(name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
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
                  FilledButton.tonalIcon(onPressed: () => _editProfile(data), icon: const Icon(Icons.edit), label: const Text('Edit Profile')),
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
              Row(children: [
                Expanded(child: _statCard(Icons.monetization_on, 'Chippi Coin', '$cc CC')),
                const SizedBox(width: 10),
                Expanded(child: _statCard(Icons.diamond, 'Diamonds', diamonds)),
              ]),
              const SizedBox(height: 20),
              _sectionTitle('Personal Information'),
              _infoTile(Icons.public, 'Country', country),
              if (signatureText.isNotEmpty) _infoTile(Icons.edit_note, 'Signature', signatureText),
              _infoTile(Icons.wc, 'Gender', gender),
              _infoTile(Icons.cake, 'Date of Birth', _dateText(data['birthDate'])),
              const SizedBox(height: 12),
              _sectionTitle('Account'),
              _actionTile(Icons.account_balance_wallet, 'My Wallet', 'CC, Diamonds and USD', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()))),
              _actionTile(Icons.workspace_premium, 'VIP & Level', 'Membership levels and benefits', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen()))),
              _actionTile(Icons.people_alt, 'My Social', 'Profile visitors, followers and following', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialScreen()))),
              _actionTile(Icons.card_giftcard, 'Gift Wall', 'See gifts received from friends', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftWallScreen()))),
              _actionTile(Icons.diamond, 'Diamond Exchange', 'Host payout request and history', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiamondExchangeScreen()))),
              _actionTile(Icons.business_center, 'Agency & Host', 'Agency management and Host invitations', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgencyScreen()))),
              _actionTile(Icons.lock_outline, 'Privacy & Security', 'Account privacy settings', () => _showInfo('Privacy & Security', 'Privacy controls will be connected with the account settings service.')),
              _actionTile(Icons.settings, 'Settings', 'Profile and app preferences', () => _showInfo('Settings', 'More settings will be added after the Fofochat feature videos are reviewed.')),
              _actionTile(Icons.help_outline, 'Help & Support', 'Get help with Chippi Party', () => _showInfo('Help & Support', 'Please contact Chippi Party support when support channels are configured.')),
              _actionTile(Icons.logout, 'Sign Out', 'Sign out of this account', _signOut, danger: true),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(padding: const EdgeInsets.only(bottom: 8, top: 8), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.pinkAccent)));

  Widget _statCard(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
    child: Column(children: [Icon(icon, color: _pink, size: 25), const SizedBox(height: 7), Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))]),
  );

  Widget _infoTile(IconData icon, String title, String value) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: _pink), title: Text(title), trailing: Text(value, style: const TextStyle(color: Colors.white70))),
  );

  Widget _actionTile(IconData icon, String title, String subtitle, VoidCallback onTap, {bool danger = false}) => Card(
    color: _card, margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(leading: Icon(icon, color: danger ? Colors.redAccent : _pink), title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: onTap),
  );

  void _showInfo(String title, String message) => showDialog<void>(context: context, builder: (context) => AlertDialog(
    backgroundColor: _panel, title: Text(title), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
  ));
}
