import '../../categories/data/models/category_item.dart';
import 'models/document_item.dart';

/// Starter data written to local storage on a user's first launch.
/// Mirrors the design prototype (additional_resources/App.tsx); dates are
/// relative to "now" so expiry highlighting and metrics stay meaningful.
class SeedData {
  SeedData._();

  static const List<CategoryItem> categories = [
    CategoryItem(
      id: 'id-passports',
      name: 'ID & Passports',
      description: 'Identity and travel records',
      iconKey: 'id',
      toneKey: 'blue',
    ),
    CategoryItem(
      id: 'medical',
      name: 'Medical',
      description: 'Health and insurance records',
      iconKey: 'medical',
      toneKey: 'mint',
    ),
    CategoryItem(
      id: 'education',
      name: 'Education',
      description: 'Certificates and transcripts',
      iconKey: 'education',
      toneKey: 'purple',
    ),
    CategoryItem(
      id: 'finance',
      name: 'Finance',
      description: 'Banking and tax documents',
      iconKey: 'finance',
      toneKey: 'amber',
    ),
    CategoryItem(
      id: 'personal',
      name: 'Personal',
      description: 'Important personal records',
      iconKey: 'profile',
      toneKey: 'rose',
    ),
    CategoryItem(
      id: 'legal',
      name: 'Legal',
      description: 'Contracts and agreements',
      iconKey: 'shield',
      toneKey: 'slate',
    ),
  ];

  static List<DocumentItem> documents({DateTime? now}) {
    final today = now ?? DateTime.now();
    DateTime days(int offset) => today.add(Duration(days: offset));

    DocumentItem doc({
      required String id,
      required String name,
      required String? categoryId,
      required int issuedDaysAgo,
      required int? expiresInDays,
      required int createdDaysAgo,
      required Duration updatedAgo,
      required String fileName,
      required String mimeType,
      required int sizeKb,
    }) {
      return DocumentItem(
        id: id,
        name: name,
        categoryId: categoryId,
        issueDate: days(-issuedDaysAgo),
        expiryDate: expiresInDays == null ? null : days(expiresInDays),
        createdAt: days(-createdDaysAgo),
        updatedAt: today.subtract(updatedAgo),
        files: [
          DocumentFile(
            id: '$id-file-1',
            name: fileName,
            sizeBytes: sizeKb * 1024,
            mimeType: mimeType,
          ),
        ],
      );
    }

    return [
      doc(
        id: 'passport',
        name: 'National Passport',
        categoryId: 'id-passports',
        issuedDaysAgo: 3350,
        expiresInDays: 300,
        createdDaysAgo: 4,
        updatedAgo: const Duration(hours: 2),
        fileName: 'national-passport.pdf',
        mimeType: 'application/pdf',
        sizeKb: 2400,
      ),
      doc(
        id: 'health-insurance',
        name: 'Health Insurance Card',
        categoryId: 'medical',
        issuedDaysAgo: 330,
        expiresInDays: 35,
        createdDaysAgo: 12,
        updatedAgo: const Duration(days: 1, hours: 3),
        fileName: 'health-insurance-card.png',
        mimeType: 'image/png',
        sizeKb: 860,
      ),
      doc(
        id: 'home-insurance',
        name: 'Home Insurance Policy',
        categoryId: 'finance',
        issuedDaysAgo: 160,
        expiresInDays: 205,
        createdDaysAgo: 20,
        updatedAgo: const Duration(days: 9),
        fileName: 'home-insurance-policy.pdf',
        mimeType: 'application/pdf',
        sizeKb: 1300,
      ),
      doc(
        id: 'diploma',
        name: 'University Diploma',
        categoryId: 'education',
        issuedDaysAgo: 2010,
        expiresInDays: null,
        createdDaysAgo: 40,
        updatedAgo: const Duration(days: 15),
        fileName: 'university-diploma.pdf',
        mimeType: 'application/pdf',
        sizeKb: 3100,
      ),
      doc(
        id: 'drivers-license',
        name: "Driver's License",
        categoryId: 'id-passports',
        issuedDaysAgo: 1830,
        expiresInDays: -12,
        createdDaysAgo: 60,
        updatedAgo: const Duration(days: 28),
        fileName: 'drivers-license.jpg',
        mimeType: 'image/jpeg',
        sizeKb: 720,
      ),
      doc(
        id: 'dental-records',
        name: 'Dental Records',
        categoryId: 'medical',
        issuedDaysAgo: 230,
        expiresInDays: null,
        createdDaysAgo: 75,
        updatedAgo: const Duration(days: 34),
        fileName: 'dental-records.pdf',
        mimeType: 'application/pdf',
        sizeKb: 540,
      ),
      doc(
        id: 'birth-certificate',
        name: 'Birth Certificate',
        categoryId: 'personal',
        issuedDaysAgo: 12600,
        expiresInDays: null,
        createdDaysAgo: 90,
        updatedAgo: const Duration(days: 47),
        fileName: 'birth-certificate.jpg',
        mimeType: 'image/jpeg',
        sizeKb: 1100,
      ),
      doc(
        id: 'vaccination-record',
        name: 'Vaccination Record',
        categoryId: 'medical',
        issuedDaysAgo: 260,
        expiresInDays: null,
        createdDaysAgo: 110,
        updatedAgo: const Duration(days: 60),
        fileName: 'vaccination-record.png',
        mimeType: 'image/png',
        sizeKb: 450,
      ),
      doc(
        id: 'tax-return',
        name: '2025 Tax Return',
        categoryId: 'finance',
        issuedDaysAgo: 280,
        expiresInDays: null,
        createdDaysAgo: 130,
        updatedAgo: const Duration(days: 80),
        fileName: '2025-tax-return.pdf',
        mimeType: 'application/pdf',
        sizeKb: 980,
      ),
      doc(
        id: 'professional-certificate',
        name: 'Professional Certificate',
        categoryId: 'education',
        issuedDaysAgo: 450,
        expiresInDays: 640,
        createdDaysAgo: 160,
        updatedAgo: const Duration(days: 105),
        fileName: 'professional-certificate.pdf',
        mimeType: 'application/pdf',
        sizeKb: 640,
      ),
      doc(
        id: 'lease-agreement',
        name: 'Apartment Lease Agreement',
        categoryId: 'legal',
        issuedDaysAgo: 300,
        expiresInDays: 65,
        createdDaysAgo: 190,
        updatedAgo: const Duration(days: 120),
        fileName: 'apartment-lease.pdf',
        mimeType: 'application/pdf',
        sizeKb: 1500,
      ),
    ];
  }
}
