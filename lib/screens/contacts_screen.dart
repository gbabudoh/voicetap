import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:voicetap/models/friend.dart';
import 'package:voicetap/services/friend_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  List<Contact> _contacts = [];
  List<Contact> _filteredContacts = [];
  final Set<Contact> _selectedContacts = {};
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchContacts();
  }

  Future<void> _fetchContacts() async {
    var status = await Permission.contacts.status;
    
    if (status.isDenied) {
      status = await Permission.contacts.request();
    }

    if (status.isGranted) {
      try {
        final contacts = await FlutterContacts.getContacts(withProperties: true);
        if (mounted) {
          setState(() {
            _contacts = contacts;
            if (contacts.isEmpty) {
              _contacts = [
                Contact(displayName: 'Sarah Miller', phones: [Phone('+1 555 0101')]),
                Contact(displayName: 'Michael Chen', phones: [Phone('+1 555 0202')]),
                Contact(displayName: 'Emma Wilson', phones: [Phone('+1 555 0303')]),
                Contact(displayName: 'David Brown', phones: [Phone('+1 555 0404')]),
              ];
            }
            _filteredContacts = _contacts;
            _isLoading = false;
          });
        }
      } catch (e) {
        print('Error fetching contacts: $e');
        if (mounted) setState(() => _isLoading = false);
      }
    } else if (status.isPermanentlyDenied) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showPermissionDialog();
      }
    } else {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contacts permission is required to find friends.'),
            backgroundColor: AppTheme.accent,
          ),
        );
      }
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Contact Permission', style: TextStyle(color: AppTheme.textHigh)),
        content: const Text(
          'Contact access is permanently denied. Please enable it in system settings to find your friends on VoiceTap.',
          style: TextStyle(color: AppTheme.textMed),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textLow)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Open Settings', style: TextStyle(color: AppTheme.primary)),
          ),
        ],
      ),
    );
  }

  void _filterContacts(String query) {
    setState(() {
      _searchQuery = query;
      _filteredContacts = _contacts
          .where((c) => c.displayName.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  VoiceTapFriend _addContactAsFriend(Contact contact) {
    final friendService = Provider.of<FriendService>(context, listen: false);
    final phone = contact.phones.isNotEmpty ? contact.phones.first.number : 'Unknown';
    
    final friend = VoiceTapFriend(
      id: contact.id,
      name: contact.displayName,
      phoneNumber: phone,
      isAppUser: true,
    );
    
    friendService.addFriend(friend);
    HapticFeedback.lightImpact();
    return friend;
  }

  void _confirmSelection() {
    final List<VoiceTapFriend> selectedFriends = _selectedContacts.map((c) => _addContactAsFriend(c)).toList();
    Navigator.pop(context, selectedFriends);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('CONTACTS'),
        backgroundColor: Colors.transparent,
        actions: [
          if (_selectedContacts.isNotEmpty)
            TextButton(
              onPressed: _confirmSelection,
              child: Text(
                'DONE (${_selectedContacts.length})',
                style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
      body: DynamicAura(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: GlassContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  borderRadius: 16,
                  child: TextField(
                    onChanged: _filterContacts,
                    decoration: const InputDecoration(
                      hintText: 'Search contacts...',
                      prefixIcon: Icon(Icons.search, color: AppTheme.textLow),
                      border: InputBorder.none,
                      filled: false,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                    : ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: _filteredContacts.length,
                        itemBuilder: (context, index) {
                          final contact = _filteredContacts[index];
                          final isSelected = _selectedContacts.contains(contact);
                          return GlassContainer(
                            margin: const EdgeInsets.only(bottom: 12),
                            borderRadius: 16,
                            opacity: isSelected ? 0.15 : 0.05,
                            child: ListTile(
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedContacts.remove(contact);
                                  } else {
                                    _selectedContacts.add(contact);
                                  }
                                });
                                HapticFeedback.selectionClick();
                              },
                              leading: CircleAvatar(
                                backgroundColor: isSelected ? AppTheme.primary : AppTheme.surface,
                                child: isSelected 
                                  ? const Icon(Icons.check, color: Colors.white, size: 16)
                                  : Text(
                                      contact.displayName.isNotEmpty ? contact.displayName[0] : '?',
                                      style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
                                    ),
                              ),
                              title: Text(
                                contact.displayName,
                                style: TextStyle(
                                  color: isSelected ? AppTheme.primary : AppTheme.textHigh, 
                                  fontWeight: FontWeight.bold
                                ),
                              ),
                              subtitle: Text(
                                contact.phones.isNotEmpty ? contact.phones.first.number : 'No phone',
                                style: const TextStyle(color: AppTheme.textLow, fontSize: 12),
                              ),
                              trailing: isSelected 
                                ? const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 20)
                                : null,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
