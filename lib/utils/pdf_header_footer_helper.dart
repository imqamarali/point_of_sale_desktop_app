import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../services/company_profile_service.dart';
import 'company_logo_helper.dart';

class PdfHeaderFooterHelper {
  /// Build invoice-style header with logo on left, company details, and title on right
  static Future<pw.Widget> buildInvoiceHeader({
    required String documentTitle,
    String? documentNumber,
    String? documentDate,
  }) async {
    // Always refresh from files/API to get latest profile data including logo
    await CompanyProfileService.refreshFromFiles();
    await CompanyProfileService.initialize();
    final profile = CompanyProfileService.getCompanyProfile();

    // Increase logo size
    final companyLogo =
        await CompanyLogoHelper.getCompanyLogoPdfWidget(width: 60, height: 60);

    // Build company address string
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

    // Get print date (current date)
    String printDate = '';
    if (documentDate != null) {
      printDate = documentDate;
    } else {
      final now = DateTime.now();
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
      printDate = 'Date: ${two(now.day)} ${months[now.month - 1]}, ${now.year}';
    }

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // ================= LEFT BLOCK =================
              pw.Container(
                width: 350, // 🔒 FIXED WIDTH (adjust as needed)
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Logo
                    companyLogo,

                    pw.SizedBox(width: 12),

                    // Company Details (Expandable inside fixed block)
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            profile?.name ?? 'Company Name',
                            maxLines: 2,
                            style: pw.TextStyle(
                              fontSize: 18,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 6),
                          pw.Wrap(
                            spacing: 16,
                            runSpacing: 4,
                            children: [
                              if (profile?.email?.isNotEmpty ?? false)
                                pw.Text(
                                  profile!.email!,
                                  style: const pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                              if (profile?.phone?.isNotEmpty ?? false)
                                pw.Text(
                                  profile!.phone!,
                                  style: const pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                            ],
                          ),
                          pw.SizedBox(height: 4),
                          if (companyAddress.isNotEmpty)
                            pw.Text(
                              companyAddress,
                              maxLines: 2,
                              style: const pw.TextStyle(
                                fontSize: 10,
                                color: PdfColors.grey700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              pw.Spacer(),

              // ================= RIGHT BLOCK =================
              pw.Container(
                width: 170, // 🔒 FIXED WIDTH
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      documentTitle,
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      printDate,
                      style: const pw.TextStyle(
                        fontSize: 11,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Divider(
            thickness: 1,
            color: PdfColors.grey400,
          ),
        ],
      ),
    );
  }

  /// Build fixed header with company details (legacy - kept for compatibility)
  static Future<pw.Widget> buildHeader() async {
    return await buildInvoiceHeader(
      documentTitle: 'INVOICE',
      documentNumber: null,
      documentDate: null,
    );
  }

  /// Build invoice-style footer with Payment Info, Terms, and Authorized Sign
  static Future<pw.Widget> buildInvoiceFooter({
    required DateTime timestamp,
    String? paymentTerms,
  }) async {
    // Always refresh from files/API to get latest profile data
    await CompanyProfileService.refreshFromFiles();
    await CompanyProfileService.initialize();
    final profile = CompanyProfileService.getCompanyProfile();

    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 20),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              // Left: Payment Info and Terms
              pw.Expanded(
                flex: 2,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Payment Info
                    pw.Text(
                      'Payment Info :',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    if (profile?.phone != null && profile!.phone!.isNotEmpty)
                      pw.Text(
                        'Phone Number : ${profile.phone!}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    if (profile?.website != null &&
                        profile!.website!.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Website : ${profile.website!}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                    if (profile?.email != null &&
                        profile!.email!.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Email Address : ${profile.email!}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                    _buildAddressText(profile),
                    // Terms and Conditions
                    pw.SizedBox(height: 16),
                    pw.Text(
                      'Terms and Condition',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      paymentTerms ??
                          'Payment is 30 days net upon delivery. Safe storage of the products is necessary to ensure their quality. We will not be held accountable in case of unsafe storage of the products.',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              ),
              // Right: Authorized Sign
              pw.SizedBox(width: 20),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Authorized Sign',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 40),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAddressText(dynamic profile) {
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
    if (companyFullAddress.isNotEmpty) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(height: 2),
          pw.Text(
            'Address : $companyFullAddress',
            style: const pw.TextStyle(fontSize: 10),
          ),
        ],
      );
    }
    return pw.SizedBox();
  }

  /// Build fixed footer with timestamp, amount, signature, and disclaimer (legacy)
  static pw.Widget buildFooter({
    required DateTime timestamp,
    required String amount,
    String? currencySymbol,
  }) {
    String fmtDateTime(DateTime dt) {
      String two(int n) => n.toString().padLeft(2, '0');
      return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
    }

    pw.TextStyle labelStyle = pw.TextStyle(
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.grey700,
    );

    pw.TextStyle valueStyle = const pw.TextStyle(
      fontSize: 9,
      color: PdfColors.grey800,
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Divider(color: PdfColors.grey300, height: 1),
        pw.SizedBox(height: 8),
        // Timestamp, Amount, and Signature row
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Timestamp
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Timestamp', style: labelStyle),
                pw.SizedBox(height: 2),
                pw.Text(fmtDateTime(timestamp), style: valueStyle),
              ],
            ),
            // Amount
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text('Amount', style: labelStyle),
                pw.SizedBox(height: 2),
                pw.Text(amount, style: valueStyle),
              ],
            ),
            // Signature
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Signature', style: labelStyle),
                pw.SizedBox(height: 8),
                pw.Container(
                  width: 180,
                  height: 12,
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(
                        color: PdfColors.grey600,
                        width: 0.8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(color: PdfColors.grey300, height: 1),
        pw.SizedBox(height: 4),
        pw.Text(
          'This print is computer generated. It may contain mistakes. Please verify amounts and details before use.',
          style: const pw.TextStyle(
            fontSize: 8,
            color: PdfColors.grey700,
          ),
          textAlign: pw.TextAlign.center,
        ),
      ],
    );
  }
}
