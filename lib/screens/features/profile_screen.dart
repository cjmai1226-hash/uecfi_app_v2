import 'package:flutter/material.dart';
import '../../widgets/app_icon.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../../services/user_service.dart';
import '../../services/database_helper.dart';
import '../../models/user_profile.dart';
import '../../models/center_model.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/user_avatar.dart';
import 'search_screen.dart';

class ProfileScreen extends StatefulWidget {
  final bool showAppBar;
  const ProfileScreen({super.key, this.showAppBar = true});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  void _openEditProfilePage(
    BuildContext context,
    UserProfile currentProfile,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EditProfileScreen(currentProfile: currentProfile),
      ),
    );
  }

  Future<void> _pickImage(bool isAvatar) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
      );

      if (pickedFile == null) return;

      final Directory appDir = await getApplicationDocumentsDirectory();
      final String fileName =
          '${isAvatar ? "avatar" : "cover"}_${DateTime.now().millisecondsSinceEpoch}${p.extension(pickedFile.path)}';
      final File savedImage = await File(
        pickedFile.path,
      ).copy('${appDir.path}/$fileName');

      final email = UserService.instance.currentUser.email;

      if (isAvatar) {
        await UserService.instance.updateProfileImages(
          avatarPath: savedImage.path,
        );
      } else {
        await UserService.instance.updateProfileImages(
          coverPath: savedImage.path,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${isAvatar ? "Profile picture" : "Cover photo"} updated successfully!',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      // Upload to Firebase Cloud Storage and sync with Firestore in background
      if (isAvatar) {
        StorageService.instance.uploadAvatar(savedImage, email);
      } else {
        StorageService.instance.uploadCover(savedImage, email);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update image: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _handlePhotoTap(bool isAvatar, UserProfile profile) {
    final imagePath = isAvatar ? profile.avatarPath : profile.coverPath;
    final hasPhoto = imagePath.isNotEmpty;

    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAvatar ? 'Profile Photo' : 'Cover Photo',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                if (hasPhoto)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AppIcon(
                      icon: HugeIcons.strokeRoundedView,
                      color: theme.brightness == Brightness.dark
                          ? Colors.white70
                          : Colors.black87,
                    ),
                    title: const Text('View Photo'),
                    onTap: () {
                      Navigator.pop(context);
                      _viewPhotoFullScreen(isAvatar, imagePath);
                    },
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: AppIcon(
                    icon: HugeIcons.strokeRoundedImage01,
                    color: theme.brightness == Brightness.dark
                        ? Colors.white70
                        : Colors.black87,
                  ),
                  title: Text(hasPhoto ? 'Change Photo' : 'Upload Photo'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(isAvatar);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _viewPhotoFullScreen(bool isAvatar, String imagePath) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) {
          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              iconTheme: const IconThemeData(color: Colors.white),
              title: Text(
                isAvatar ? 'Profile Photo' : 'Cover Photo',
                style: const TextStyle(color: Colors.white),
              ),
            ),
            body: Center(
              child: Hero(
                tag: isAvatar ? 'avatar_hero' : 'cover_hero',
                child: Image.file(File(imagePath), fit: BoxFit.contain),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(
              title: const Text('Member Profile'),
              elevation: 0,
              actions: [
                IconButton(
                  icon: const AppIcon(
                    icon: HugeIcons.strokeRoundedSearch01,
                    size: 22,
                  ),
                  tooltip: 'Search',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const SearchScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
              ],
            )
          : null,
      body: ValueListenableBuilder<UserProfile>(
        valueListenable: UserService.instance,
        builder: (context, profile, child) {
          final nickname = profile.nickname.isNotEmpty
              ? profile.nickname
              : 'Member';
          final String middleInitial = profile.middleName.trim().isNotEmpty
              ? '${profile.middleName.trim().substring(0, 1).toUpperCase()}.'
              : '';
          final String fullNameWithInitial =
              (profile.firstName.trim().isNotEmpty ||
                  profile.lastName.trim().isNotEmpty)
              ? [
                  if (profile.firstName.trim().isNotEmpty)
                    profile.firstName.trim(),
                  if (middleInitial.isNotEmpty) middleInitial,
                  if (profile.lastName.trim().isNotEmpty)
                    profile.lastName.trim(),
                ].join(' ')
              : nickname;
          final district = profile.district.isNotEmpty
              ? (profile.district.startsWith('District')
                    ? profile.district
                    : 'District ${profile.district}')
              : '';
          final area = profile.area.isNotEmpty
              ? (profile.area.startsWith('Area')
                    ? profile.area
                    : 'Area ${profile.area}')
              : '';
          final localCenter = profile.localCenter.isNotEmpty
              ? profile.localCenter
              : 'Local Center';
          final centerAddress = profile.centerAddress;

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Facebook-style Cover & Avatar Header
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Cover photo placeholder (Facebook Blue header card or uploaded local image)
                    GestureDetector(
                      onTap: () => _handlePhotoTap(false, profile),
                      child: Hero(
                        tag: 'cover_hero',
                        child: Container(
                          height: 300,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: profile.coverPath.isEmpty
                                ? LinearGradient(
                                    colors: [
                                      theme.colorScheme.primary,
                                      theme.colorScheme.primary.withValues(
                                        alpha: 0.8,
                                      ),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                : null,
                            image: profile.coverPath.isNotEmpty
                                ? DecorationImage(
                                    image: FileImage(File(profile.coverPath)),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                    // Overlapping Profile Avatar
                    Positioned(
                      bottom: -60,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            border: Border.all(
                              color: theme.scaffoldBackgroundColor,
                              width: 4.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: GestureDetector(
                            onTap: () => _handlePhotoTap(true, profile),
                            child: Hero(
                              tag: 'avatar_hero',
                              child: UserAvatar(
                                authorName: fullNameWithInitial,
                                localAvatarPath: profile.avatarPath,
                                avatarUrl: profile.avatarUrl,
                                radius: 64,
                                borderRadius: BorderRadius.circular(28),
                                backgroundColor: isDark
                                    ? const Color(0xFF3A3B3C)
                                    : const Color(0xFFE4E6EB),
                                textStyle: TextStyle(
                                  fontSize: 48,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 70), // Spacer for overlapping avatar
                // Profile Details Name & Badge Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Centered Full Name and badges
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                fullNameWithInitial,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (nickname.toLowerCase() == 'devchristian' ||
                                fullNameWithInitial.toLowerCase().contains(
                                  'christian',
                                )) ...[
                              const SizedBox(width: 6),
                              AppIcon(
                                icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                                color: theme.colorScheme.primary,
                                size: 20,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Row of "Edit Profile" and "Lock/Public Profile" Toggle Button
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 52,
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _openEditProfilePage(context, profile),
                                icon: AppIcon(
                                  icon: HugeIcons.strokeRoundedEdit02,
                                  size: 18,
                                  color: isDark
                                      ? const Color(0xFFE4E6EB)
                                      : const Color(0xFF050505),
                                ),
                                label: const Text('Edit Profile'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isDark
                                      ? const Color(0xFF3A3B3C)
                                      : const Color(0xFFE4E6EB),
                                  foregroundColor: isDark
                                      ? const Color(0xFFE4E6EB)
                                      : const Color(0xFF050505),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 52,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: () async {
                                final newLockState = !profile.isLocked;
                                await UserService.instance.updateProfileLock(
                                  newLockState,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        newLockState
                                            ? 'Profile locked for privacy'
                                            : 'Profile is now public',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                backgroundColor: isDark
                                    ? const Color(0xFF3A3B3C)
                                    : const Color(0xFFE4E6EB),
                                foregroundColor: profile.isLocked
                                    ? Colors.amber[700]
                                    : theme.colorScheme.primary,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Tooltip(
                                message: profile.isLocked
                                    ? 'Locked Profile (Tap to make Public)'
                                    : 'Public Profile (Tap to Lock)',
                                child: AppIcon(
                                  icon: profile.isLocked
                                      ? HugeIcons.strokeRoundedLockKeyhole
                                      : HugeIcons.strokeRoundedGlobal,
                                  size: 22,
                                  color: profile.isLocked
                                      ? Colors.amber[700]
                                      : theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Divider(color: theme.dividerColor, height: 1),
                      const SizedBox(height: 20),

                      // Personal Details Section
                      Text(
                        'Personal Details',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (profile.nickname.isNotEmpty) ...[
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                title: Text(
                                  'Nickname',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    profile.nickname,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ),
                              ),
                              if (profile.email.isNotEmpty ||
                                  profile.position.isNotEmpty)
                                Divider(color: theme.dividerColor, height: 1),
                            ],
                            if (profile.email.isNotEmpty) ...[
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                title: Text(
                                  'Email',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    profile.email,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ),
                              ),
                              if (profile.position.isNotEmpty)
                                Divider(color: theme.dividerColor, height: 1),
                            ],
                            if (profile.position.isNotEmpty)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                title: Text(
                                  'Position / Role',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    profile.position,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ),
                              ),
                            if (profile.nickname.isEmpty &&
                                profile.email.isEmpty &&
                                profile.position.isEmpty)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                title: Text(
                                  'No personal details added yet.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontStyle: FontStyle.italic,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Divider(color: theme.dividerColor, height: 1),
                      const SizedBox(height: 20),

                      // Dedicated "Center" Section
                      Text(
                        'Center',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (localCenter.isNotEmpty) ...[
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                title: Text(
                                  'Local Center',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    localCenter,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ),
                              ),
                              if (district.isNotEmpty ||
                                  area.isNotEmpty ||
                                  centerAddress.isNotEmpty)
                                Divider(color: theme.dividerColor, height: 1),
                            ],
                            if (district.isNotEmpty || area.isNotEmpty) ...[
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                title: Text(
                                  'District & Area',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    [
                                      if (district.isNotEmpty) district,
                                      if (area.isNotEmpty) area,
                                    ].join(' • '),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ),
                              ),
                              if (centerAddress.isNotEmpty)
                                Divider(color: theme.dividerColor, height: 1),
                            ],
                            if (centerAddress.isNotEmpty)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                title: Text(
                                  'Worships at',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    centerAddress,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ),
                              ),
                            if (localCenter.isEmpty &&
                                district.isEmpty &&
                                area.isEmpty &&
                                centerAddress.isEmpty)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                title: Text(
                                  'No center information shared yet.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontStyle: FontStyle.italic,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  final UserProfile currentProfile;

  const EditProfileScreen({super.key, required this.currentProfile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nicknameController;
  late TextEditingController _firstNameController;
  late TextEditingController _middleNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _districtController;
  late TextEditingController _areaController;
  late TextEditingController _localCenterController;
  late TextEditingController _centerAddressController;
  late TextEditingController _emailController;
  late TextEditingController _positionController;

  List<String> _districts = [];
  List<CenterModel> _centerOptions = [];
  String? _selectedDistrict;
  CenterModel? _selectedCenter;
  String? _selectedAreaDropdown;

  final List<String> _areaDropdownOptions = [
    'Area 1',
    'Area 2',
    'Area 3',
    'Area 4',
    'Area 5',
    'Area 6',
    'Custom / Enter Manually',
  ];

  bool _isManualDistrict = false;
  bool _isManualCenter = false;
  bool _isManualArea = false;
  bool _isLoadingDb = true;

  @override
  void initState() {
    super.initState();
    _nicknameController = TextEditingController(
      text: widget.currentProfile.nickname,
    );
    _firstNameController = TextEditingController(
      text: widget.currentProfile.firstName,
    );
    _middleNameController = TextEditingController(
      text: widget.currentProfile.middleName,
    );
    _lastNameController = TextEditingController(
      text: widget.currentProfile.lastName,
    );
    _districtController = TextEditingController(
      text: widget.currentProfile.district,
    );
    _areaController = TextEditingController(text: widget.currentProfile.area);
    _localCenterController = TextEditingController(
      text: widget.currentProfile.localCenter,
    );
    _centerAddressController = TextEditingController(
      text: widget.currentProfile.centerAddress,
    );
    _emailController = TextEditingController(text: widget.currentProfile.email);
    _positionController = TextEditingController(
      text: widget.currentProfile.position,
    );

    _initAreaDropdown();
    _loadDatabaseData();
  }

  void _initAreaDropdown() {
    final areaText = widget.currentProfile.area.trim();
    final cleanNum = areaText.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanNum.isNotEmpty &&
        ['1', '2', '3', '4', '5', '6'].contains(cleanNum)) {
      _selectedAreaDropdown = 'Area $cleanNum';
    } else if (areaText.isNotEmpty) {
      _selectedAreaDropdown = 'Custom / Enter Manually';
      _isManualArea = true;
    }
  }

  Future<void> _loadDatabaseData() async {
    try {
      final districts = await DatabaseHelper.getDistricts();
      setState(() {
        _districts = districts;
        if (districts.contains(widget.currentProfile.district)) {
          _selectedDistrict = widget.currentProfile.district;
        } else if (widget.currentProfile.district.isNotEmpty) {
          _isManualDistrict = true;
        }
        _isLoadingDb = false;
      });

      if (_selectedDistrict != null) {
        final centers = await DatabaseHelper.getCentersForDistrict(
          _selectedDistrict,
        );
        setState(() {
          _centerOptions = centers;
          final matched = centers.where(
            (c) => c.name == widget.currentProfile.localCenter,
          );
          if (matched.isNotEmpty) {
            _selectedCenter = matched.first;
          } else if (widget.currentProfile.localCenter.isNotEmpty) {
            _isManualCenter = true;
          }
        });
      }
    } catch (_) {
      setState(() {
        _isLoadingDb = false;
      });
    }
  }

  Future<void> _onDistrictSelected(String? district) async {
    if (district == 'Other / Enter Manually') {
      setState(() {
        _isManualDistrict = true;
        _selectedDistrict = null;
        _districtController.clear();
        _centerOptions = [];
        _selectedCenter = null;
      });
      return;
    }

    setState(() {
      _isManualDistrict = false;
      _selectedDistrict = district;
      _districtController.text = district ?? '';
      _selectedCenter = null;
    });

    if (district != null && district.isNotEmpty) {
      final centers = await DatabaseHelper.getCentersForDistrict(district);
      setState(() {
        _centerOptions = centers;
      });
    } else {
      setState(() {
        _centerOptions = [];
      });
    }
  }

  void _onCenterSelected(CenterModel? center) {
    if (center == null) return;

    setState(() {
      _selectedCenter = center;
      _localCenterController.text = center.name;
      _centerAddressController.text = center.address;

      final rawArea = center.area.trim();
      if (rawArea.isNotEmpty) {
        final cleanNum = rawArea.replaceAll(RegExp(r'[^0-9]'), '');
        if (cleanNum.isNotEmpty &&
            ['1', '2', '3', '4', '5', '6'].contains(cleanNum)) {
          _selectedAreaDropdown = 'Area $cleanNum';
          _areaController.text = 'Area $cleanNum';
          _isManualArea = false;
        } else {
          _selectedAreaDropdown = 'Custom / Enter Manually';
          _areaController.text = rawArea;
          _isManualArea = true;
        }
      }
    });
  }

  void _saveProfile() async {
    final nickname = _nicknameController.text.trim().isEmpty
        ? 'Member'
        : _nicknameController.text.trim();

    if (nickname.length > 25) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nickname must be 25 characters or less.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.orangeAccent,
          ),
        );
      }
      return;
    }

    if (nickname != widget.currentProfile.nickname) {
      try {
        final exists = await FirestoreService().checkNicknameExists(nickname);
        if (exists) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Nickname is already taken. Please choose a different one.',
                ),
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.orangeAccent,
              ),
            );
          }
          return;
        }
      } catch (e) {
        debugPrint('Error checking nickname: $e');
      }
    }
    final firstName = _firstNameController.text.trim();
    final middleName = _middleNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final district = _districtController.text.trim();
    final area = _areaController.text.trim();
    final localCenter = _localCenterController.text.trim().toUpperCase();
    final centerAddress = _centerAddressController.text.trim();
    final email = _emailController.text.trim();
    final position = _positionController.text.trim().isEmpty
        ? 'Member'
        : _positionController.text.trim();

    UserService.instance.updateProfile(
      nickname: nickname,
      firstName: firstName,
      middleName: middleName,
      lastName: lastName,
      district: district,
      area: area,
      localCenter: localCenter,
      centerAddress: centerAddress,
      memberId: widget.currentProfile.memberId,
      email: email,
      position: position,
    );

    // Save profile online to Firestore
    try {
      await FirestoreService().saveUserProfile(
        uid: widget.currentProfile.memberId,
        email: email,
        name: nickname,
        firstName: firstName,
        middleName: middleName,
        surname: lastName,
        position: position,
        district: district,
        area: _extractDigits(area),
        centerName: localCenter,
        centerAddress: centerAddress,
      );
    } catch (e) {
      debugPrint('Error saving user profile update to Firestore: $e');
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    _districtController.dispose();
    _areaController.dispose();
    _localCenterController.dispose();
    _centerAddressController.dispose();
    _emailController.dispose();
    _positionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _saveProfile,
            child: Text(
              'Save',
              style: TextStyle(
                color: theme.brightness == Brightness.dark
                    ? Colors.white
                    : theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Preferred Nickname
            Text(
              'Preferred Nickname',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _nicknameController,
              maxLength: 25,
              decoration: const InputDecoration(
                hintText: 'e.g. Hermano. John, Hermana Mary',
                counterText: '',
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Please enter your preferred nickname';
                }
                if (val.trim().length > 25) {
                  return 'Nickname must be 25 characters or less';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // First Name
            Text(
              'First Name',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _firstNameController,
              decoration: const InputDecoration(),
            ),
            const SizedBox(height: 16),

            // Middle Name
            Text(
              'Middle Name',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _middleNameController,
              decoration: const InputDecoration(),
            ),
            const SizedBox(height: 16),

            // Last Name
            Text(
              'Last Name',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _lastNameController,
              decoration: const InputDecoration(),
            ),
            const SizedBox(height: 16),

            // Email Address
            Text(
              'Email Address',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _emailController,
              enabled: false,
              decoration: const InputDecoration(
                helperText: 'Unique Email Address cannot be changed',
              ),
            ),
            const SizedBox(height: 16),

            // Position in Church
            Text(
              'Position in Church',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _positionController,
              decoration: const InputDecoration(
                hintText: 'e.g. Member, Pastor, Deacon, Choir',
              ),
            ),
            const SizedBox(height: 16),

            // District
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'District',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _isManualDistrict = !_isManualDistrict;
                      if (_isManualDistrict) {
                        _selectedDistrict = null;
                        _districtController.clear();
                        _centerOptions = [];
                        _selectedCenter = null;
                        _localCenterController.clear();
                        _centerAddressController.clear();
                      }
                    });
                  },
                  child: Text(
                    _isManualDistrict ? 'Use Dropdown' : 'Enter Manually',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_isManualDistrict || _isLoadingDb)
              TextFormField(
                controller: _districtController,
                decoration: const InputDecoration(hintText: 'e.g. District 1'),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: _selectedDistrict,
                isExpanded: true,
                decoration: const InputDecoration(),
                items: [
                  ..._districts.map(
                    (d) => DropdownMenuItem(value: d, child: Text(d)),
                  ),
                  const DropdownMenuItem(
                    value: 'Other / Enter Manually',
                    child: Text('Other / Enter Manually...'),
                  ),
                ],
                onChanged: _onDistrictSelected,
              ),
            const SizedBox(height: 16),

            // District check helper
            Builder(
              builder: (context) {
                final bool isDistrictSelected =
                    _isManualDistrict || _selectedDistrict != null;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Local Center
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Local Center',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.bodyLarge?.color,
                          ),
                        ),
                        GestureDetector(
                          onTap: isDistrictSelected
                              ? () {
                                  setState(() {
                                    _isManualCenter = !_isManualCenter;
                                    if (_isManualCenter) {
                                      _selectedCenter = null;
                                      _localCenterController.clear();
                                      _centerAddressController.clear();
                                    }
                                  });
                                }
                              : null,
                          child: Text(
                            _isManualCenter ? 'Use Dropdown' : 'Enter Manually',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDistrictSelected
                                  ? theme.colorScheme.primary
                                  : theme.disabledColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (_isManualCenter || _centerOptions.isEmpty)
                      TextFormField(
                        controller: _localCenterController,
                        enabled: isDistrictSelected,
                        decoration: InputDecoration(
                          hintText: !isDistrictSelected
                              ? 'Select a District first or enter manually'
                              : 'e.g. Central Worship Center',
                        ),
                      )
                    else
                      DropdownButtonFormField<CenterModel>(
                        initialValue: _selectedCenter,
                        isExpanded: true,
                        decoration: const InputDecoration(),
                        items: isDistrictSelected
                            ? _centerOptions
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            c.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                          Text(
                                            c.address,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  fontSize: 11,
                                                  fontStyle: FontStyle.italic,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                  .toList()
                            : null,
                        selectedItemBuilder: isDistrictSelected
                            ? (BuildContext context) {
                                return _centerOptions.map((c) {
                                  return Text(
                                    c.name,
                                    overflow: TextOverflow.ellipsis,
                                  );
                                }).toList();
                              }
                            : null,
                        onChanged: isDistrictSelected
                            ? _onCenterSelected
                            : null,
                      ),
                    const SizedBox(height: 16),

                    // Area
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Area',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.bodyLarge?.color,
                          ),
                        ),
                        GestureDetector(
                          onTap: isDistrictSelected
                              ? () {
                                  setState(() {
                                    _isManualArea = !_isManualArea;
                                    if (_isManualArea) {
                                      _selectedAreaDropdown =
                                          'Custom / Enter Manually';
                                      _areaController.clear();
                                    }
                                  });
                                }
                              : null,
                          child: Text(
                            _isManualArea ? 'Use Dropdown' : 'Enter Manually',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDistrictSelected
                                  ? theme.colorScheme.primary
                                  : theme.disabledColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (!isDistrictSelected || !_isManualArea)
                      DropdownButtonFormField<String>(
                        initialValue: _selectedAreaDropdown,
                        isExpanded: true,
                        decoration: const InputDecoration(),
                        items: isDistrictSelected
                            ? _areaDropdownOptions
                                  .map(
                                    (opt) => DropdownMenuItem(
                                      value: opt,
                                      child: Text(opt),
                                    ),
                                  )
                                  .toList()
                            : null,
                        onChanged: isDistrictSelected
                            ? (val) {
                                if (val == 'Custom / Enter Manually') {
                                  setState(() {
                                    _selectedAreaDropdown = val;
                                    _isManualArea = true;
                                  });
                                } else if (val != null) {
                                  setState(() {
                                    _selectedAreaDropdown = val;
                                    _areaController.text = val;
                                  });
                                }
                              }
                            : null,
                      )
                    else
                      TextFormField(
                        controller: _areaController,
                        enabled: isDistrictSelected,
                        decoration: const InputDecoration(
                          hintText: 'e.g. Area 1',
                        ),
                      ),
                    const SizedBox(height: 16),

                    // Center Address
                    Text(
                      'Center Address',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: theme.textTheme.bodyLarge?.color,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _centerAddressController,
                      enabled: isDistrictSelected && _isManualCenter,
                      decoration: const InputDecoration(),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),

            // Save Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _saveProfile,
                child: const Text(
                  'Save Changes',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _extractDigits(String text) {
    final match = RegExp(r'(\d+)').firstMatch(text);
    return match != null ? match.group(0)! : text;
  }
}
