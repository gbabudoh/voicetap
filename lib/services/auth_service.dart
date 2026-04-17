import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voicetap/services/api_client.dart';
import 'package:voicetap/services/config_service.dart';

class AuthService extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  
  bool _isAuthenticated = false;
  bool _isLoading = true;
  String? _userId;
  String? _userName;
  String? _phoneNumber;
  String? _selectedCountry;
  String? _selectedCountryCode;
  String? _selectedCountryFlag;
  String? _selectedCountryHint;
  bool _isPremium = false;

  AuthService() {
    _loadPersistedData();
  }

  Future<void> _loadPersistedData() async {
    _isLoading = true;
    notifyListeners();
    
    final prefs = await SharedPreferences.getInstance();
    await _api.loadToken();
    
    _isAuthenticated = _api.isAuthenticated;
    _userId = prefs.getString('userId');
    _userName = prefs.getString('userName');
    _phoneNumber = prefs.getString('phoneNumber');
    _selectedCountry = prefs.getString('selectedCountry');
    _selectedCountryCode = prefs.getString('selectedCountryCode');
    _selectedCountryFlag = prefs.getString('selectedCountryFlag');
    _selectedCountryHint = prefs.getString('selectedCountryHint');
    _isPremium = prefs.getBool('isPremium') ?? false;
    
    // Verify token is still valid by fetching user profile
    if (_isAuthenticated && AppConfig.useBackendApi) {
      try {
        await _fetchUserProfile();
      } catch (e) {
        // Token expired or invalid
        await signOut();
      }
    }
    
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _fetchUserProfile() async {
    try {
      final response = await _api.get('/users/me');
      _userId = response['id'];
      _userName = response['name'];
      _phoneNumber = response['phone_number'];
      _isPremium = response['is_premium'] ?? false;
      await _savePersistedData();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> _savePersistedData() async {
    final prefs = await SharedPreferences.getInstance();
    if (_userId != null) await prefs.setString('userId', _userId!);
    if (_userName != null) await prefs.setString('userName', _userName!);
    if (_phoneNumber != null) await prefs.setString('phoneNumber', _phoneNumber!);
    if (_selectedCountry != null) await prefs.setString('selectedCountry', _selectedCountry!);
    if (_selectedCountryCode != null) await prefs.setString('selectedCountryCode', _selectedCountryCode!);
    if (_selectedCountryFlag != null) await prefs.setString('selectedCountryFlag', _selectedCountryFlag!);
    if (_selectedCountryHint != null) await prefs.setString('selectedCountryHint', _selectedCountryHint!);
    await prefs.setBool('isPremium', _isPremium);
  }
  
  // Getters
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  String? get userId => _userId;
  String? get userName => _userName;
  String? get phoneNumber => _phoneNumber;
  String? get selectedCountry => _selectedCountry;
  String? get selectedCountryCode => _selectedCountryCode;
  String? get selectedCountryFlag => _selectedCountryFlag;
  String? get selectedCountryHint => _selectedCountryHint;
  bool get isPremium => _isPremium;

  // Temporary storage during onboarding
  String? pendingName;
  String? pendingPhone;
  String? pendingCountry;
  String? pendingCountryCode;
  String? pendingCountryFlag;
  String? pendingCountryHint;

  void setCountry(String name, String code, String flag, String hint) {
    pendingCountry = name;
    pendingCountryCode = code;
    pendingCountryFlag = flag;
    pendingCountryHint = hint;
    notifyListeners();
  }

  Future<bool> startRegistration(String name, String phone) async {
    pendingName = name;
    pendingPhone = phone;
    
    if (AppConfig.useBackendApi) {
      try {
        await _api.post('/auth/send-otp', {
          'phone_number': phone,
        });
        notifyListeners();
        return true;
      } catch (e) {
        print('Send OTP error: $e');
        return false;
      }
    } else {
      // Mock SMS send delay
      await Future.delayed(const Duration(seconds: 1));
      notifyListeners();
      return true;
    }
  }

  Future<bool> verifyOtp(String code) async {
    if (AppConfig.useBackendApi) {
      try {
        final response = await _api.post('/auth/verify-otp', {
          'phone_number': pendingPhone,
          'code': code,
          'name': pendingName,
        });
        
        final token = response['access_token'];
        await _api.saveToken(token);
        
        _userName = pendingName;
        _phoneNumber = pendingPhone;
        _selectedCountry = pendingCountry;
        _selectedCountryCode = pendingCountryCode;
        _selectedCountryFlag = pendingCountryFlag;
        _selectedCountryHint = pendingCountryHint;
        _isAuthenticated = true;
        
        // Fetch full user profile
        await _fetchUserProfile();
        await _savePersistedData();
        
        notifyListeners();
        return true;
      } catch (e) {
        print('Verify OTP error: $e');
        return false;
      }
    } else {
      // Mock verification - using 123456 as the magic code
      await Future.delayed(const Duration(milliseconds: 800));
      
      if (code == '123456') {
        _userName = pendingName;
        _phoneNumber = pendingPhone;
        _selectedCountry = pendingCountry;
        _selectedCountryCode = pendingCountryCode;
        _selectedCountryFlag = pendingCountryFlag;
        _selectedCountryHint = pendingCountryHint;
        _isAuthenticated = true;
        await _savePersistedData();
        notifyListeners();
        return true;
      }
      return false;
    }
  }

  Future<void> updateProfile({String? name}) async {
    if (AppConfig.useBackendApi && name != null) {
      try {
        await _api.post('/users/me', {'name': name});
        _userName = name;
        await _savePersistedData();
        notifyListeners();
      } catch (e) {
        print('Update profile error: $e');
      }
    }
  }

  Future<void> signOut() async {
    print('AuthService: signOut called');
    await _api.clearToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    
    _isAuthenticated = false;
    _userId = null;
    _userName = null;
    _phoneNumber = null;
    _selectedCountry = null;
    _selectedCountryCode = null;
    _selectedCountryFlag = null;
    _selectedCountryHint = null;
    _isPremium = false;
    
    print('AuthService: isAuthenticated = $_isAuthenticated, calling notifyListeners');
    notifyListeners();
    print('AuthService: notifyListeners called');
  }
}
