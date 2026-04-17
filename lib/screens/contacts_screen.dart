import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/friend.dart';
import 'package:voicetap/services/friend_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class SimpleContact {
  final String id;
  final String name;
  final String phone;
  
  SimpleContact({required this.id, required this.name, required this.phone});
}

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  List<SimpleContact> _contacts = [];
  List<SimpleContact> _filteredContacts = [];
  final Set<SimpleContact> _selectedContacts = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  void _loadContacts() {
    // Mock contacts for now - real device contacts can be added later
    _contacts = [
      SimpleContact(id: '1', name: 'Sarah Miller', phone: '+1 555 0101'),
      SimpleContact(id: '2', name: 'Michael Chen', phone: '+1 555 0202'),
      SimpleContact(id: '3', name: 'Emma Wilson', phone: '+1 555 0303'),
      SimpleContact(id: '4', name: 'David Brown', phone: '+1 555 0404'),
      SimpleContact(id: '5', name: 'Lisa Johnson', phone: '+1 555 0505'),
      SimpleContact(id: '6', name: 'James Taylor', phone: '+1 555 0606'),
    ];
    _filteredContacts = _contacts;
  }

  void _filterContacts(String query) {
    setState(() {
      _filteredContacts = _contacts
          .where((c) => c.name.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void _showAddContactDialog() {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Add Contact', style: TextStyle(color: AppTheme.textHigh)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Name',
                labelStyle: TextStyle(color: AppTheme.textLow),
              ),
              style: const TextStyle(color: AppTheme.textHigh),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                labelStyle: TextStyle(color: AppTheme.textLow),
              ),
              keyboardType: TextInputType.phone,
              style: const TextStyle(color: AppTheme.textHigh),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textLow)),
          ),
          TextButton(
            onPressed: () {
              if (nameController.text.isNotEmpty && phoneController.text.isNotEmpty) {
                setState(() {
                  final newContact = SimpleContact(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: nameController.text,
                    phone: phoneController.text,
                  );
                  _contacts.add(newContact);
                  _filteredContacts = _contacts;
                });
                Navigator.pop(context);
              }
            },
            child: const Text('Add', style: TextStyle(color: AppTheme.primary)),
          ),
        ],
      ),
    );
  }

  VoiceTapFriend _addContactAsFriend(SimpleContact contact) {
    final friendService = Provider.of<FriendService>(context, listen: false);
    
    final friend = VoiceTapFriend(
      id: contact.id,
      name: contact.name,
      phoneNumber: contact.phone,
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
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: _showAddContactDialog,
          ),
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
                                      contact.name.isNotEmpty ? contact.name[0] : '?',
                                      style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
                                    ),
                              ),
                              title: Text(
                                contact.name,
                                style: TextStyle(
                                  color: isSelected ? AppTheme.primary : AppTheme.textHigh, 
                                  fontWeight: FontWeight.bold
                                ),
                              ),
                              subtitle: Text(
                                contact.phone,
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
