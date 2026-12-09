import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_svg/flutter_svg.dart';
import '../../services/company_profile_service.dart';
import '../../providers/session_provider.dart';
import '../../widgets/custom_dialog.dart';
import '../../utils/app_paths.dart';

class CompanyProfileScreen extends StatefulWidget {
  const CompanyProfileScreen({super.key});

  @override
  State<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends State<CompanyProfileScreen> {
  bool _isLoading = true;
  bool _isEditing = false;
  bool _isSaving = false;

  // Controllers
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _zipCodeController = TextEditingController();
  final _countryController = TextEditingController();
  final _websiteController = TextEditingController();
  final _taxIdController = TextEditingController();
  final _registrationNumberController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _logoPath;
  File? _logoFile;

  @override
  void initState() {
    super.initState();
    _loadCompanyProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _zipCodeController.dispose();
    _countryController.dispose();
    _websiteController.dispose();
    _taxIdController.dispose();
    _registrationNumberController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadCompanyProfile() async {
    setState(() {
      _isLoading = true;
    });
    try {
      // Always refresh from server/files on each load
      await CompanyProfileService.refreshFromFiles();
      // Ensure initialized if refresh didn't load data
      await CompanyProfileService.initialize();
      final profile = CompanyProfileService.getCompanyProfile();

      if (profile != null && mounted) {
        _nameController.text = profile.name;
        _emailController.text = profile.email ?? '';
        _phoneController.text = profile.phone ?? '';
        _addressController.text = profile.address ?? '';
        _cityController.text = profile.city ?? '';
        _stateController.text = profile.state ?? '';
        _zipCodeController.text = profile.zipCode ?? '';
        _countryController.text = profile.country ?? '';
        _websiteController.text = profile.website ?? '';
        _taxIdController.text = profile.taxId ?? '';
        _registrationNumberController.text = profile.registrationNumber ?? '';
        _descriptionController.text = profile.description ?? '';
        _logoPath = profile.logoPath;
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to load company profile: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickLogo() async {
    await _showFilePickerDialog(
      title: 'Select Company Logo',
      onFileSelected: (file) async {
        // Process image for transparency if needed
        final processedFile = await _processImageForTransparency(file);
        setState(() {
          _logoFile = processedFile ?? file;
        });
      },
    );
  }

  Future<File?> _processImageForTransparency(File originalFile) async {
    try {
      // Read the image file
      final imageBytes = await originalFile.readAsBytes();
      final originalImage = img.decodeImage(imageBytes);

      if (originalImage == null) {
        return null;
      }

      // Show dialog to ask if user wants to remove background
      final shouldProcess = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final theme = Theme.of(dialogContext);
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.auto_fix_high, color: theme.primaryColor),
                const SizedBox(width: 12),
                const Text('Remove Background?'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Would you like to remove the background and make it transparent?',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Options:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 8),
                const Text('• Remove white/light background'),
                const Text('• Remove specific color'),
                const Text('• Keep original (no processing)'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 18, color: theme.primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Image will be saved as PNG to preserve transparency',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Keep Original'),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: const Text('Remove Background'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
        },
      );

      if (shouldProcess != true) {
        return null; // User chose to keep original
      }

      // Show color picker or use automatic white background removal
      final processedImage = await _removeBackground(originalImage);

      if (processedImage == null) {
        return null;
      }

      // Convert to PNG and save to temporary file
      final pngBytes = img.encodePng(processedImage);
      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final tempFile = File('${tempDir.path}/logo_processed_$timestamp.png');
      await tempFile.writeAsBytes(pngBytes);

      return tempFile;
    } catch (e) {
      debugPrint('Error processing image: $e');
      return null;
    }
  }

  Future<img.Image?> _removeBackground(img.Image originalImage) async {
    try {
      // Create a copy of the image with alpha channel
      final processed = img.Image.from(originalImage);
      // Ensure it has alpha channel
      if (!processed.hasAlpha) {
        processed.convert(numChannels: 4);
      }

      // Show color picker dialog for background color selection
      final bgColor = await showDialog<Color>(
        context: context,
        builder: (dialogContext) {
          Color selectedColor = Colors.white;

          return StatefulBuilder(
            builder: (context, setState) {
              return AlertDialog(
                title: const Text('Select Background Color to Remove'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Select a color preset or use custom color:',
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    // Color presets
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildColorOption(
                          Colors.white,
                          'White',
                          selectedColor,
                          () => setState(() => selectedColor = Colors.white),
                        ),
                        _buildColorOption(
                          Colors.black,
                          'Black',
                          selectedColor,
                          () => setState(() => selectedColor = Colors.black),
                        ),
                        _buildColorOption(
                          const Color(0xFFF5F5F5),
                          'Light Gray',
                          selectedColor,
                          () => setState(
                              () => selectedColor = const Color(0xFFF5F5F5)),
                        ),
                        _buildColorOption(
                          const Color(0xFFE0E0E0),
                          'Gray',
                          selectedColor,
                          () => setState(
                              () => selectedColor = const Color(0xFFE0E0E0)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Custom color picker
                    ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: selectedColor,
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      title: const Text('Custom Color'),
                      trailing: IconButton(
                        icon: const Icon(Icons.colorize),
                        onPressed: () async {
                          final color = await showDialog<Color>(
                            context: context,
                            builder: (ctx) => _SimpleColorPicker(
                              initialColor: selectedColor,
                            ),
                          );
                          if (color != null) {
                            setState(() => selectedColor = color);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(null),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () =>
                        Navigator.of(dialogContext).pop(selectedColor),
                    child: const Text('Remove This Color'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (bgColor == null) {
        return null; // User cancelled
      }

      // Remove the selected background color with tolerance
      final targetR = bgColor.red;
      final targetG = bgColor.green;
      final targetB = bgColor.blue;
      const tolerance = 30; // Color matching tolerance

      for (int y = 0; y < processed.height; y++) {
        for (int x = 0; x < processed.width; x++) {
          final pixel = processed.getPixel(x, y);
          final r = pixel.r.toInt();
          final g = pixel.g.toInt();
          final b = pixel.b.toInt();

          // Check if pixel color is close to background color
          if ((r - targetR).abs() < tolerance &&
              (g - targetG).abs() < tolerance &&
              (b - targetB).abs() < tolerance) {
            // Make pixel transparent
            processed.setPixelRgba(x, y, 0, 0, 0, 0);
          }
        }
      }

      return processed;
    } catch (e) {
      debugPrint('Error removing background: $e');
      return null;
    }
  }

  Widget _buildColorOption(
    Color color,
    String label,
    Color selectedColor,
    VoidCallback onTap,
  ) {
    final isSelected = color.toARGB32() == selectedColor.toARGB32();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.grey,
            width: isSelected ? 3 : 1,
          ),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? Colors.blue : Colors.black87,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showFilePickerDialog({
    required String title,
    required Function(File) onFileSelected,
  }) async {
    final pathController = TextEditingController();
    String? selectedPath;
    File? pickedFile;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.image, color: theme.primaryColor),
                  const SizedBox(width: 12),
                  Text(title),
                ],
              ),
              content: SizedBox(
                width: 500,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Browse Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          try {
                            final result = await FilePicker.platform.pickFiles(
                              type: FileType.image,
                              allowMultiple: false,
                            );

                            if (result != null &&
                                result.files.single.path != null) {
                              final filePath = result.files.single.path!;
                              final file = File(filePath);

                              // Check if it's an image file
                              final extension =
                                  filePath.split('.').last.toLowerCase();
                              if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp']
                                  .contains(extension)) {
                                if (await file.exists()) {
                                  setDialogState(() {
                                    pickedFile = file;
                                    pathController.text = filePath;
                                    selectedPath = filePath;
                                  });
                                } else {
                                  ScaffoldMessenger.of(dialogContext)
                                      .showSnackBar(
                                    const SnackBar(
                                      content:
                                          Text('Selected file does not exist'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              } else {
                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'Please select a valid image file (jpg, png, gif, bmp, webp)'),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                              }
                            }
                          } catch (e) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text('Error selecting file: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.folder_open, size: 18),
                        label: const Text('Browse and Select Image'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Divider with "OR"
                    Row(
                      children: [
                        Expanded(child: Divider(color: theme.dividerColor)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.6),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: theme.dividerColor)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Path Input
                    Text(
                      'Enter the full path to the image file:',
                      style: TextStyle(
                        fontSize: 14,
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pathController,
                      decoration: InputDecoration(
                        labelText: 'Image File Path',
                        hintText:
                            'C:\\Users\\...\\image.png or /path/to/image.png',
                        prefixIcon: const Icon(Icons.folder),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      onChanged: (value) {
                        selectedPath = value.trim();
                        pickedFile =
                            null; // Clear picked file when path is manually entered
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline,
                              size: 18, color: theme.primaryColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Supported formats: JPG, PNG, GIF, BMP, WEBP',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Show selected file preview if available
                    if (pickedFile != null ||
                        (selectedPath != null && selectedPath!.isNotEmpty))
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: theme.primaryColor.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(2),
                            border: Border.all(
                              color: theme.primaryColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                color: theme.primaryColor,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  pickedFile != null
                                      ? 'File selected: ${pickedFile!.path.split('/').last}'
                                      : 'Path entered: ${selectedPath!.split('/').last}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.textTheme.bodyMedium?.color,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    bool canProceed = false;
                    if (pickedFile != null) {
                      canProceed = await pickedFile!.exists();
                    } else if (selectedPath != null &&
                        selectedPath!.isNotEmpty) {
                      canProceed = true;
                    }
                    if (canProceed) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: const Text('Select'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == true) {
      try {
        File? fileToUse;

        // Use picked file if available, otherwise use path
        if (pickedFile != null && await pickedFile!.exists()) {
          fileToUse = pickedFile!;
        } else if (selectedPath != null && selectedPath!.isNotEmpty) {
          fileToUse = File(selectedPath!);
          if (!await fileToUse.exists()) {
            if (mounted) {
              ErrorDialog.show(
                context: context,
                title: 'File Not Found',
                message:
                    'The specified file does not exist. Please check the path.',
              );
            }
            return;
          }
        } else {
          return;
        }

        // Check if it's an image file
        final extension = fileToUse.path.split('.').last.toLowerCase();
        if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(extension)) {
          onFileSelected(fileToUse);
        } else {
          if (mounted) {
            ErrorDialog.show(
              context: context,
              title: 'Invalid File',
              message:
                  'Please select a valid image file (jpg, png, gif, bmp, webp)',
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to load file: $e',
          );
        }
      }
    }
  }

  Future<void> _saveProfile() async {
    if (_nameController.text.trim().isEmpty) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message: 'Company name is required',
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      // Get current profile first
      var profile = CompanyProfileService.getCompanyProfile();
      if (profile == null) {
        throw Exception('Company profile not initialized');
      }

      // Update logo if new one selected (this saves the logo file and updates the profile)
      String? newLogoPath;
      if (_logoFile != null) {
        // Save the logo file and get the saved path
        newLogoPath = await CompanyProfileService.updateCompanyLogo(
          _logoFile!.path,
          userId: currentUser?.id,
        );
        // updateCompanyLogo already saves the profile with the new logo path
        // So we can use the returned path directly without refreshing
      }

      // Update profile data - use newLogoPath if logo was updated, otherwise keep existing
      // updateCompanyLogo already updated the profile, so we should refresh to get the latest
      await CompanyProfileService.refreshFromFiles();
      profile = CompanyProfileService.getCompanyProfile();
      if (profile == null) {
        throw Exception('Company profile not initialized');
      }

      // Use the logo path: newLogoPath if available (from updateCompanyLogo), otherwise current profile's logoPath
      final logoPathToUse = (newLogoPath != null && newLogoPath.isNotEmpty)
          ? newLogoPath
          : (profile.logoPath != null && profile.logoPath!.isNotEmpty
              ? profile.logoPath
              : null);

      final updatedProfile = profile.copyWith(
        logoPath: logoPathToUse, // Use new logo path if available and not empty
        name: _nameController.text.trim(),
        email: _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        city: _cityController.text.trim().isEmpty
            ? null
            : _cityController.text.trim(),
        state: _stateController.text.trim().isEmpty
            ? null
            : _stateController.text.trim(),
        zipCode: _zipCodeController.text.trim().isEmpty
            ? null
            : _zipCodeController.text.trim(),
        country: _countryController.text.trim().isEmpty
            ? null
            : _countryController.text.trim(),
        website: _websiteController.text.trim().isEmpty
            ? null
            : _websiteController.text.trim(),
        taxId: _taxIdController.text.trim().isEmpty
            ? null
            : _taxIdController.text.trim(),
        registrationNumber: _registrationNumberController.text.trim().isEmpty
            ? null
            : _registrationNumberController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        updatedAt: DateTime.now(),
      );

      await CompanyProfileService.updateCompanyProfile(
        updatedProfile,
        userId: currentUser?.id,
      );

      // Refresh from files to ensure latest data is loaded
      await CompanyProfileService.refreshFromFiles();

      // Reload to get updated paths
      await _loadCompanyProfile();

      if (mounted) {
        setState(() {
          _isEditing = false;
          _isSaving = false;
          _logoFile = null; // Clear temporary file, use saved path instead
        });
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Company profile updated successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to save company profile: $e',
        );
      }
    }
  }

  void _cancelEdit() {
    _loadCompanyProfile();
    setState(() {
      _isEditing = false;
      _logoFile = null;
    });
  }

  Widget _buildLogoWidget({
    required File? file,
    required String? existingPath,
    required VoidCallback onPick,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: _isEditing ? onPick : null,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        width: 140,
        height: 90,
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: theme.dividerColor,
            width: 2,
          ),
        ),
        child: file != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: Image.file(
                  file,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildImagePlaceholder(theme, 'Logo');
                  },
                ),
              )
            : existingPath != null
                ? FutureBuilder<File?>(
                    key: ValueKey(
                        existingPath), // Force rebuild when path changes
                    future: _getImageFile(existingPath),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.primaryColor,
                          ),
                        );
                      }
                      if (snapshot.hasData && snapshot.data != null) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: Image.file(
                            snapshot.data!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              debugPrint('Error loading logo image: $error');
                              return _buildImagePlaceholder(theme, 'Logo');
                            },
                          ),
                        );
                      }
                      return _buildImagePlaceholder(theme, 'Logo');
                    },
                  )
                : _buildImagePlaceholder(theme, 'Logo'),
      ),
    );
  }

  Widget _buildImagePlaceholder(ThemeData theme, String title) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.business,
            size: 40,
            color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 4),
          Text(
            _isEditing ? 'Tap to select' : 'No Logo',
            style: TextStyle(
              fontSize: 10,
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<File?> _getImageFile(String? path) async {
    if (path == null) return null;
    try {
      String cleanPath = path.startsWith('/') ? path.substring(1) : path;
      var file = File(cleanPath);
      final fileName = cleanPath.split('/').last;
      file = File('${AppPaths.root.path}/assets/images/company/$fileName');
      if (await file.exists()) {
        return file;
      }
    } catch (e) {
      // Ignore errors
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(builder: (context, constraints) {
              final isMobile = MediaQuery.of(context).size.width < 600;
              return SingleChildScrollView(
                padding: EdgeInsets.all(isMobile ? 12 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.business,
                          size: isMobile ? 24 : 28,
                          color: theme.primaryColor,
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        Expanded(
                          child: Text(
                            'Company Profile',
                            style: TextStyle(
                              fontSize: isMobile ? 18 : 24,
                              fontWeight: FontWeight.w600,
                              color: theme.textTheme.titleLarge?.color,
                            ),
                          ),
                        ),
                        if (isMobile)
                          IconButton(
                            icon: Icon(_isEditing ? Icons.close : Icons.edit),
                            onPressed: _isEditing
                                ? _cancelEdit
                                : () {
                                    setState(() {
                                      _isEditing = true;
                                    });
                                  },
                            tooltip: _isEditing ? 'Cancel' : 'Edit',
                          )
                        else if (!_isEditing)
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                _isEditing = true;
                              });
                            },
                            icon: const Icon(Icons.edit, size: 16),
                            label: const Text('Edit Profile'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                          )
                        else
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: _isSaving ? null : _cancelEdit,
                                icon: const Icon(Icons.cancel, size: 16),
                                label: const Text('Cancel'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton.icon(
                                onPressed: _isSaving ? null : _saveProfile,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.save, size: 16),
                                label: Text(
                                    _isSaving ? 'Saving...' : 'Save Changes'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.primaryColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    SizedBox(height: isMobile ? 12 : 20),
                    // Single Container with Logo at top right
                    Container(
                      padding: EdgeInsets.all(isMobile ? 12 : 20),
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(2),
                        // border: Border.all(color: theme.dividerColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icons Row - Responsive
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildIconImage(
                                iconPath: 'assets/images/app_icon.svg',
                                size: isMobile ? 48.0 : 64.0,
                              ),
                              SizedBox(width: isMobile ? 8.0 : 16.0),
                              _buildIconImage(
                                iconPath: 'assets/images/logo.svg',
                                size: isMobile ? 48.0 : 64.0,
                              ),
                              SizedBox(width: isMobile ? 8.0 : 16.0),
                              _buildIconImage(
                                iconPath: 'assets/images/logo_simple.svg',
                                size: isMobile ? 48.0 : 64.0,
                              ),
                            ],
                          ),
                          const SizedBox(height: 34),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // First Column - Fields
                              Expanded(
                                child: Column(
                                  children: [
                                    // First Row: Company Name and Email
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _buildTextField(
                                            theme,
                                            controller: _nameController,
                                            label: 'Company Name *',
                                            icon: Icons.business,
                                            enabled: _isEditing,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _buildTextField(
                                            theme,
                                            controller: _emailController,
                                            label: 'Email',
                                            icon: Icons.email,
                                            keyboardType:
                                                TextInputType.emailAddress,
                                            enabled: _isEditing,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    // Second Row: Phone and Website
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _buildTextField(
                                            theme,
                                            controller: _phoneController,
                                            label: 'Phone',
                                            icon: Icons.phone,
                                            keyboardType: TextInputType.phone,
                                            enabled: _isEditing,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _buildTextField(
                                            theme,
                                            controller: _websiteController,
                                            label: 'Website',
                                            icon: Icons.language,
                                            keyboardType: TextInputType.url,
                                            enabled: _isEditing,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              // Second Column - Logo (spanning both rows)
                              _buildLogoWidget(
                                file: _logoFile,
                                existingPath: _logoPath,
                                onPick: _pickLogo,
                              ),
                            ],
                          ),
                          const SizedBox(height: 34),
                          // First Row: Address, City, State
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  theme,
                                  controller: _addressController,
                                  label: 'Address',
                                  icon: Icons.location_on,
                                  enabled: _isEditing,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  theme,
                                  controller: _cityController,
                                  label: 'City',
                                  icon: Icons.location_city,
                                  enabled: _isEditing,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  theme,
                                  controller: _stateController,
                                  label: 'State/Province',
                                  icon: Icons.map,
                                  enabled: _isEditing,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Second Row: Zip Code and Country
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  theme,
                                  controller: _zipCodeController,
                                  label: 'Zip/Postal Code',
                                  icon: Icons.markunread_mailbox,
                                  enabled: _isEditing,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  theme,
                                  controller: _countryController,
                                  label: 'Country',
                                  icon: Icons.public,
                                  enabled: _isEditing,
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Empty space to maintain alignment
                              const Expanded(child: SizedBox()),
                            ],
                          ),
                          const SizedBox(height: 34),
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  theme,
                                  controller: _taxIdController,
                                  label: 'Tax ID',
                                  icon: Icons.receipt,
                                  enabled: _isEditing,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  theme,
                                  controller: _registrationNumberController,
                                  label: 'Registration Number',
                                  icon: Icons.badge,
                                  enabled: _isEditing,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 34),
                          _buildTextField(
                            theme,
                            controller: _descriptionController,
                            label: 'Company Description',
                            icon: Icons.description,
                            maxLines: 4,
                            enabled: _isEditing,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
    );
  }

  Widget _buildTextField(
    ThemeData theme, {
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    bool enabled = true,
  }) {
    return Container(
      height: maxLines > 1 ? null : 40,
      constraints: maxLines > 1 ? const BoxConstraints(minHeight: 100) : null,
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(2),
            borderSide: BorderSide(color: theme.dividerColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(2),
            borderSide: BorderSide(color: theme.dividerColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(2),
            borderSide: BorderSide(color: theme.primaryColor, width: 2),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(2),
            borderSide:
                BorderSide(color: theme.dividerColor.withValues(alpha: 0.5)),
          ),
          filled: !enabled,
          fillColor: enabled ? null : theme.cardColor.withValues(alpha: 0.5),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        style: TextStyle(
          fontSize: 14,
          color: enabled
              ? theme.textTheme.bodyLarge?.color
              : theme.textTheme.bodyMedium?.color,
        ),
      ),
    );
  }

  Widget _buildIconImage({
    required String iconPath,
    required double size,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.asset(
        iconPath,
        fit: BoxFit.contain,
        // In dark theme, invert colors to light (SVG is dark by default)
        colorFilter: isDark
            ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
            : null,
      ),
    );
  }
}

// Simple Color Picker Widget
class _SimpleColorPicker extends StatefulWidget {
  final Color initialColor;

  const _SimpleColorPicker({required this.initialColor});

  @override
  State<_SimpleColorPicker> createState() => _SimpleColorPickerState();
}

class _SimpleColorPickerState extends State<_SimpleColorPicker> {
  late Color _selectedColor;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.initialColor;
  }

  @override
  Widget build(BuildContext context) {
    final colors = [
      Colors.white,
      Colors.black,
      Colors.red,
      Colors.green,
      Colors.blue,
      Colors.yellow,
      Colors.orange,
      Colors.purple,
      Colors.pink,
      Colors.brown,
      Colors.grey,
      const Color(0xFFF5F5F5),
      const Color(0xFFE0E0E0),
      const Color(0xFFCCCCCC),
    ];

    return AlertDialog(
      title: const Text('Select Color'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: _selectedColor,
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: colors.map((color) {
                return InkWell(
                  onTap: () => setState(() => _selectedColor = color),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color,
                      border: Border.all(
                        color: _selectedColor.toARGB32() == color.toARGB32()
                            ? Colors.blue
                            : Colors.grey,
                        width: _selectedColor.toARGB32() == color.toARGB32()
                            ? 3
                            : 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_selectedColor),
          child: const Text('Select'),
        ),
      ],
    );
  }
}
