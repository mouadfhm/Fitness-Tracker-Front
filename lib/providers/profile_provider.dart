// lib/providers/profile_provider.dart
import 'dart:io';
import '../utils/friendly_error.dart';
import 'package:flutter/material.dart';
import 'package:fitness_tracker_app/services/api_service.dart';
import '../services/profile_photo_store.dart';

class ProfileProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  Map<String, dynamic>? _profileData;
  Map<String, dynamic>? get profileData => _profileData;
  
  bool _isLoading = false;
  bool get isLoading => _isLoading;
  
  String _errorMessage = '';
  String get errorMessage => _errorMessage;
  
  /// Fetch profile data from the API.
  Future<void> fetchProfile() async {
    _isLoading = true;
    _errorMessage = '';
    notifyListeners();
    
    try {
      final data = await _apiService.getProfile();

      // The photo is kept on the phone, per account.
      final userId = data['id'];
      final photo = userId == null ? null : await ProfilePhotoStore.pathFor(userId);
      if (photo != null) data['custom_profile_pic'] = photo;

      _profileData = data;
    } catch (e) {
      _errorMessage = "We couldn't load your profile. ${friendlyError(e)}";
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  /// Update profile picture: a copy is kept on the phone for this account
  /// (it is not uploaded).
  Future<void> updateProfilePicture(String imagePath) async {
    try {
      // Check if file exists
      final file = File(imagePath);
      if (!await file.exists()) {
        throw Exception('Selected image does not exist');
      }
      final userId = _profileData?['id'];
      if (userId == null) throw Exception('Profile not loaded');

      final saved = await ProfilePhotoStore.save(userId, imagePath);
      _profileData!['custom_profile_pic'] = saved;
      notifyListeners();
    } catch (e) {
      _errorMessage = "Couldn't update your photo. ${friendlyError(e)}";
      notifyListeners();
    }
  }
  
  /// Update profile information.
  Future<void> updateProfile(Map<String, dynamic> updatedData) async {
    _isLoading = true;
    _errorMessage = '';
    notifyListeners();
    
    try {
      // In a real app, you would update the profile on the server
      final updatedProfile = await _apiService.updateProfile(updatedData);
      
      // Preserve custom profile picture if it exists
      if (_profileData != null && _profileData!.containsKey('custom_profile_pic')) {
        updatedProfile['custom_profile_pic'] = _profileData!['custom_profile_pic'];
      }
      
      _profileData = updatedProfile;
    } catch (e) {
      _errorMessage = "Couldn't update your profile. ${friendlyError(e)}";
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  /// Deletes the photo kept on the phone for [userId] (by default the loaded
  /// account), once that account is deleted.
  Future<void> forgetLocalPhoto([Object? userId]) async {
    final id = userId ?? _profileData?['id'];
    if (id == null) return;
    try {
      await ProfilePhotoStore.remove(id);
    } catch (_) {}
    _profileData?.remove('custom_profile_pic');
  }

  /// Reset profile data (for testing or logout).
  void resetProfile() {
    _profileData = null;
    notifyListeners();
  }
}