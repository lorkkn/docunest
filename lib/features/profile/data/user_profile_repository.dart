import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../auth/data/user_display.dart';

/// User profile record (lab 2 spec, "Користувацькі профілі").
///
/// The password itself stays in Firebase Authentication; Firestore keeps the
/// public profile fields so they can be read together with the user's data.
class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
  });

  Map<String, dynamic> toFirestore() => {
    'displayName': displayName,
    'email': email,
    'photoUrl': photoUrl,
  };

  factory UserProfile.fromFirestore(String uid, Map<String, dynamic> data) =>
      UserProfile(
        uid: uid,
        displayName: data['displayName'] as String? ?? '',
        email: data['email'] as String? ?? '',
        photoUrl: data['photoUrl'] as String?,
      );
}

/// Profile fields of the signed-in Firebase Auth account.
UserProfile profileFromUser(User user) => UserProfile(
  uid: user.uid,
  displayName: user.nameForDisplay,
  email: user.emailForDisplay,
  photoUrl: user.photoURL,
);

/// Keeps the `users/{uid}` profile document in sync.
abstract interface class UserProfileRepository {
  /// Creates the profile on first sign-in, otherwise updates its fields.
  Future<void> saveProfile(UserProfile profile);

  Future<UserProfile?> getProfile(String uid);
}

class FirestoreUserProfileRepository implements UserProfileRepository {
  final CollectionReference<Map<String, dynamic>> _users;
  final DateTime Function() _clock;

  FirestoreUserProfileRepository({
    required FirebaseFirestore firestore,
    DateTime Function()? clock,
  }) : _users = firestore.collection('users'),
       _clock = clock ?? DateTime.now;

  @override
  Future<void> saveProfile(UserProfile profile) async {
    final doc = _users.doc(profile.uid);
    final now = Timestamp.fromDate(_clock());
    final existing = await doc.get();
    await doc.set({
      ...profile.toFirestore(),
      if (existing.data()?['createdAt'] == null) 'createdAt': now,
      'updatedAt': now,
    }, SetOptions(merge: true));
  }

  @override
  Future<UserProfile?> getProfile(String uid) async {
    final snapshot = await _users.doc(uid).get();
    final data = snapshot.data();
    return data == null ? null : UserProfile.fromFirestore(uid, data);
  }
}
