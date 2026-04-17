import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/services/auth_service.dart';
import 'package:voicetap/screens/registration_screen.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class LocationScreen extends StatefulWidget {
  final bool isFromLogin;
  const LocationScreen({super.key, this.isFromLogin = false});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  String? _selectedCountry;
  final TextEditingController _searchController = TextEditingController();
  
  final List<Map<String, String>> _countries = [
    {'name': 'United Kingdom', 'code': '+44', 'flag': '🇬🇧', 'hint': '781 4482082'},
    {'name': 'United States', 'code': '+1', 'flag': '🇺🇸', 'hint': '(555) 000-0000'},
    {'name': 'Canada', 'code': '+1', 'flag': '🇨🇦', 'hint': '(555) 000-0000'},
    {'name': 'Australia', 'code': '+61', 'flag': '🇦🇺', 'hint': '400 000 000'},
    {'name': 'Nigeria', 'code': '+234', 'flag': '🇳🇬', 'hint': '803 000 0000'},
    {'name': 'Germany', 'code': '+49', 'flag': '🇩🇪', 'hint': '151 00000000'},
    {'name': 'France', 'code': '+33', 'flag': '🇫🇷', 'hint': '6 00 00 00 00'},
    {'name': 'India', 'code': '+91', 'flag': '🇮🇳', 'hint': '98765 43210'},
    {'name': 'Brazil', 'code': '+55', 'flag': '🇧🇷', 'hint': '(11) 90000-0000'},
    {'name': 'Japan', 'code': '+81', 'flag': '🇯🇵', 'hint': '90-0000-0000'},
    {'name': 'United Arab Emirates', 'code': '+971', 'flag': '🇦🇪', 'hint': '50 000 0000'},
  ];

  List<Map<String, String>> _filteredCountries = [];

  @override
  void initState() {
    super.initState();
    _filteredCountries = _countries;
  }

  void _filterCountries(String query) {
    setState(() {
      _filteredCountries = _countries
          .where((c) => c['name']!.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void _handleContinue() {
    if (_selectedCountry == null) return;
    
    final countryMap = _countries.firstWhere((c) => c['name'] == _selectedCountry);
    final code = countryMap['code']!;
    final flag = countryMap['flag']!;
    final hint = countryMap['hint']!;

    HapticFeedback.mediumImpact();
    final auth = Provider.of<AuthService>(context, listen: false);
    auth.setCountry(_selectedCountry!, code, flag, hint);

    // If coming from login, just pop back
    if (widget.isFromLogin) {
      Navigator.pop(context);
      return;
    }

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const RegistrationScreen(),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 48),
                const Text(
                  'Welcome to\nVoiceTap',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textHigh,
                    letterSpacing: -1.0,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Please select your location to continue.',
                  style: TextStyle(color: AppTheme.textLow, fontSize: 16),
                ),
                const SizedBox(height: 40),
                
                GlassContainer(
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _filterCountries,
                    style: const TextStyle(color: AppTheme.textHigh),
                    decoration: const InputDecoration(
                      hintText: 'Search for your country...',
                      hintStyle: TextStyle(color: AppTheme.textLow),
                      border: InputBorder.none,
                      icon: Icon(Icons.public_rounded, color: AppTheme.primary),
                    ),
                  ),
                ),
                
                const SizedBox(height: 24),
                
                Expanded(
                  child: ListView.builder(
                    itemCount: _filteredCountries.length,
                    itemBuilder: (context, index) {
                      final country = _filteredCountries[index];
                      final isSelected = _selectedCountry == country['name'];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedCountry = country['name'];
                            });
                            HapticFeedback.selectionClick();
                          },
                          child: GlassContainer(
                            borderRadius: 16,
                            opacity: isSelected ? 0.2 : 0.05,
                            child: ListTile(
                              leading: Text(country['flag']!, style: const TextStyle(fontSize: 24)),
                              title: Text(
                                country['name']!,
                                style: TextStyle(
                                  color: isSelected ? AppTheme.primary : AppTheme.textHigh,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                              trailing: Text(
                                country['code']!,
                                style: const TextStyle(color: AppTheme.textLow, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                
                const SizedBox(height: 24),
                
                ElevatedButton(
                  onPressed: _selectedCountry == null ? null : _handleContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    minimumSize: const Size.fromHeight(68),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    disabledBackgroundColor: AppTheme.surface.withOpacity(0.5),
                  ),
                  child: const Text(
                    'CONTINUE',
                    style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
