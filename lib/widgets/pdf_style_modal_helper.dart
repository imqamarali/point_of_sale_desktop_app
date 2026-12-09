import 'package:flutter/material.dart';
import '../services/company_profile_service.dart';
import '../utils/company_logo_helper.dart';

/// Helper class for building PDF-style modal components
/// that match the PDF layout exactly
class PdfStyleModalHelper {
  // PDF style constants
  static const Color tableHeaderColor = Color(0xFF4A4A4A); // Dark gray
  static const Color primaryColor = Color(0xFF2196F3); // Blue
  static const double borderWidth = 0.5;

  /// Format date like PDF: "15 Jan, 2024"
  static String fmtDate(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${two(dt.day)} ${months[dt.month - 1]}, ${dt.year}';
  }

  /// Format money like PDF: "USD 123.45"
  static String fmtMoney(num v, String currencyCode) {
    return '$currencyCode ${v.toStringAsFixed(2)}';
  }

  /// Build inline info item with underlined value (matching PDF style)
  static Widget buildInfoItemInline(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.normal,
          ),
        ),
        Container(
          padding: const EdgeInsets.only(bottom: 1),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Colors.black,
                width: 1,
              ),
            ),
          ),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  /// Build PDF-style header with logo, company details, and document title
  static Future<Widget> buildPdfHeader({
    required String documentTitle,
    String? documentDate,
  }) async {
    await CompanyProfileService.initialize();
    final profile = CompanyProfileService.getCompanyProfile();

    // Get logo file
    final logoFile = await CompanyLogoHelper.getCompanyLogoFile();
    Widget logoWidget = const SizedBox(width: 100, height: 100);
    if (logoFile != null && await logoFile.exists()) {
      logoWidget = Image.file(
        logoFile,
        width: 100,
        height: 100,
        fit: BoxFit.contain,
      );
    }

    // Build company address
    String companyAddress = '';
    if (profile?.address != null && profile!.address!.isNotEmpty) {
      companyAddress = profile.address!;
    }
    final addressParts = <String>[];
    if (profile?.city != null && profile!.city!.isNotEmpty) {
      addressParts.add(profile.city!);
    }
    if (profile?.state != null && profile!.state!.isNotEmpty) {
      addressParts.add(profile.state!);
    }
    if (profile?.zipCode != null && profile!.zipCode!.isNotEmpty) {
      addressParts.add(profile.zipCode!);
    }
    if (profile?.country != null && profile!.country!.isNotEmpty) {
      addressParts.add(profile.country!);
    }
    if (addressParts.isNotEmpty) {
      if (companyAddress.isNotEmpty) {
        companyAddress += ', ${addressParts.join(', ')}';
      } else {
        companyAddress = addressParts.join(', ');
      }
    }

    // Get print date
    String printDate = '';
    if (documentDate != null) {
      printDate = documentDate;
    } else {
      printDate = 'Date: ${fmtDate(DateTime.now())}';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.grey.shade400, width: borderWidth),
          left: BorderSide(color: Colors.grey.shade400, width: borderWidth),
          right: BorderSide(color: Colors.grey.shade400, width: borderWidth),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left side: Logo and Company Details
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  logoWidget,
                  const SizedBox(width: 16),
                  // Company Details
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Company Name
                      Text(
                        profile?.name ?? 'Company Name',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Email and Phone in a row
                      Row(
                        children: [
                          if (profile?.email != null &&
                              profile!.email!.isNotEmpty) ...[
                            Text(
                              profile.email!,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                          if (profile?.phone != null &&
                              profile!.phone!.isNotEmpty &&
                              profile.email != null &&
                              profile.email!.isNotEmpty) ...[
                            const SizedBox(width: 16),
                          ],
                          if (profile?.phone != null &&
                              profile!.phone!.isNotEmpty)
                            Text(
                              profile.phone!,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade700,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Address on last row
                      if (companyAddress.isNotEmpty)
                        Text(
                          companyAddress,
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              // Right side: Document Title and Print Date
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Document Title
                  Text(
                    documentTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Print Date
                  Text(
                    printDate,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Line below all without padding or margin
          const SizedBox(height: 8),
          Divider(
            color: Colors.grey.shade400,
            height: 1,
            thickness: 1,
          ),
        ],
      ),
    );
  }

  /// Build PDF-style footer with Payment Info, Terms, and Authorized Sign
  static Future<Widget> buildPdfFooter() async {
    await CompanyProfileService.initialize();
    final profile = CompanyProfileService.getCompanyProfile();

    // Build address text
    String companyFullAddress = '';
    if (profile?.address != null && profile!.address!.isNotEmpty) {
      companyFullAddress = profile.address!;
    }
    final addressParts = <String>[];
    if (profile?.city != null && profile!.city!.isNotEmpty) {
      addressParts.add(profile.city!);
    }
    if (profile?.state != null && profile!.state!.isNotEmpty) {
      addressParts.add(profile.state!);
    }
    if (profile?.zipCode != null && profile!.zipCode!.isNotEmpty) {
      addressParts.add(profile.zipCode!);
    }
    if (profile?.country != null && profile!.country!.isNotEmpty) {
      addressParts.add(profile.country!);
    }
    if (addressParts.isNotEmpty) {
      if (companyFullAddress.isNotEmpty) {
        companyFullAddress += ', ${addressParts.join(', ')}';
      } else {
        companyFullAddress = addressParts.join(', ');
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade400, width: borderWidth),
          left: BorderSide(color: Colors.grey.shade400, width: borderWidth),
          right: BorderSide(color: Colors.grey.shade400, width: borderWidth),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Left: Payment Info and Terms
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Payment Info
                  const Text(
                    'Payment Info :',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (profile?.phone != null && profile!.phone!.isNotEmpty)
                    Text(
                      'Phone Number : ${profile.phone!}',
                      style: const TextStyle(fontSize: 10),
                    ),
                  if (profile?.website != null &&
                      profile!.website!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Website : ${profile.website!}',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ],
                  if (profile?.email != null && profile!.email!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Email Address : ${profile.email!}',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ],
                  if (companyFullAddress.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Address : $companyFullAddress',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ],
                  // Terms and Conditions
                  const SizedBox(height: 10),
                  const Text(
                    'Terms and Condition',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Payment is 30 days net upon delivery. Safe storage of the products is necessary to ensure their quality. We will not be held accountable in case of unsafe storage of the products.',
                    style: TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
            // Right: Authorized Sign
            const SizedBox(width: 20),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Authorized Sign',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 40),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Build PDF-style table cell
  static Widget buildTableCell(String text, {bool isHeader = false}) {
    return Container(
      padding: const EdgeInsets.all(6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: isHeader ? 9 : 8,
          fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
          color: isHeader ? Colors.white : Colors.black,
        ),
      ),
    );
  }
}
