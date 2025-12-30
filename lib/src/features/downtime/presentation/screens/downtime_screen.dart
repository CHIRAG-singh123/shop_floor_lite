import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'dart:io' if (dart.library.html) '../../../../core/storage/local_image_storage_stub.dart' as io;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers/providers.dart';
import '../../../../core/storage/firebase_storage_service.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/services/image_service.dart';
import '../../../../core/utils/date_utils.dart' as date_utils;
import '../../../../core/utils/responsive_utils.dart';
import '../../../../core/widgets/responsive_image.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/downtime_event.dart';
import '../../domain/entities/reason_tree.dart';

class DowntimeScreen extends ConsumerStatefulWidget {
  final String machineId;

  const DowntimeScreen({super.key, required this.machineId});

  @override
  ConsumerState<DowntimeScreen> createState() => _DowntimeScreenState();
}

class _DowntimeScreenState extends ConsumerState<DowntimeScreen> {
  DowntimeEvent? _activeDowntime;
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  String? _compressedImageBase64;
  String? _localImagePath;

  @override
  void initState() {
    super.initState();
    _loadActiveDowntime();
  }

  Future<void> _loadActiveDowntime() async {
    final user = await ref.read(currentUserProvider.future);
    if (user == null) return;

    try {
      final downtimeRepo = ref.read(downtimeRepositoryProvider);
      final active = await downtimeRepo.getActiveDowntime(widget.machineId, user.tenantId);
      setState(() {
        _activeDowntime = active;
        _elapsed = active?.duration ?? Duration.zero;
      });
      _startTimer();
    } catch (e) {
      // No active downtime
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_activeDowntime != null) {
        setState(() {
          _elapsed = _activeDowntime!.duration;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startDowntime() async {
    final user = await ref.read(currentUserProvider.future);
    if (user == null) return;

    try {
      final downtimeRepo = ref.read(downtimeRepositoryProvider);
      // Only set operatorEmail if user is an operator
      final operatorEmail = user.role == UserRole.operator ? user.email : null;
      final event = await downtimeRepo.startDowntime(
        widget.machineId,
        user.tenantId,
        operatorEmail: operatorEmail,
      );
      setState(() {
        _activeDowntime = event;
        _elapsed = Duration.zero;
      });
      _startTimer();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _endDowntime() async {
    final reason = await _showReasonSelector();
    if (reason == null) return;

    final user = await ref.read(currentUserProvider.future);
    if (user == null || _activeDowntime == null) return;

    try {
      final downtimeRepo = ref.read(downtimeRepositoryProvider);
      // Only set operatorEmail if user is an operator
      final operatorEmail = user.role == UserRole.operator ? user.email : null;
      await downtimeRepo.endDowntime(
        eventId: _activeDowntime!.id,
        reasonCode: reason['code'] as String,
        reasonLabel: reason['label'] as String,
        subReasonCode: reason['subCode'] as String?,
        subReasonLabel: reason['subLabel'] as String?,
        photoBase64: null, // No longer using Base64 - images stored locally only
        localImagePath: _localImagePath,
        operatorEmail: operatorEmail,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.downtimeSaved)),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  Future<Map<String, dynamic>?> _showReasonSelector() async {
    final downtimeRepo = ref.read(downtimeRepositoryProvider);
    final reasonTree = await downtimeRepo.getReasonTree();

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _ReasonSelector(
        reasonTree: reasonTree,
      ),
    );
  }

  Future<void> _pickImage() async {
    if (_activeDowntime == null) return;
    
    try {
      final picker = ImagePicker();
      // On web, use gallery (file picker) since camera may not be available
      // On mobile, prefer camera but allow gallery as fallback
      final image = await picker.pickImage(
        source: kIsWeb ? ImageSource.gallery : ImageSource.camera,
      );
      if (image == null) return;

      final file = io.File(image.path);
      
      // Show loading indicator
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Processing image...'),
            duration: Duration(seconds: 2),
          ),
        );
      }

      // Get user and Firebase Storage service for web compatibility
      final user = await ref.read(currentUserProvider.future);
      final firebaseStorageService = kIsWeb 
          ? ref.read(firebaseStorageServiceProvider)
          : null;
      
      // Use ImageService to compress and save image
      // On web: uploads to Firebase Storage
      // On mobile: saves locally
      final localImagePath = await ImageService.compressAndSaveImage(
        file,
        _activeDowntime!.id,
        firebaseStorageService: firebaseStorageService,
        tenantId: user?.tenantId,
      );
      
      if (localImagePath != null) {
        setState(() {
          _localImagePath = localImagePath;
          _compressedImageBase64 = null; // No longer using Base64
        });
        
        if (mounted) {
          final sizeInKB = await ImageService.getImageSizeInKB(localImagePath);
          final sizeText = sizeInKB != null 
              ? '${sizeInKB.toStringAsFixed(1)} KB'
              : 'unknown size';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Image saved locally: $sizeText'),
              backgroundColor: sizeInKB != null && sizeInKB <= AppConstants.maxImageSizeKB 
                  ? Colors.green 
                  : Colors.orange,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to process and save image'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error picking image: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveUtils.isMobile(context);
    final padding = ResponsiveUtils.responsivePadding(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.downtime),
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_activeDowntime == null) ...[
                  Icon(
                    Icons.timer_off,
                    size: ResponsiveUtils.responsiveFontSize(context, mobile: 64, tablet: 80, desktop: 96),
                    color: Colors.grey,
                  ),
                  SizedBox(height: isMobile ? 16 : 24),
                  Text(
                    'No active downtime',
                    style: TextStyle(
                      fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 24),
                    ),
                  ),
                  SizedBox(height: isMobile ? 24 : 32),
                  ElevatedButton.icon(
                    onPressed: _startDowntime,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text(AppStrings.startDowntime),
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 24 : 32,
                        vertical: isMobile ? 12 : 16,
                      ),
                    ),
                  ),
                ] else ...[
                  Icon(
                    Icons.timer,
                    size: ResponsiveUtils.responsiveFontSize(context, mobile: 64, tablet: 80, desktop: 96),
                    color: Colors.orange,
                  ),
                  SizedBox(height: isMobile ? 16 : 24),
                  Text(
                    date_utils.DateUtils.formatDuration(_elapsed),
                    style: Theme.of(context).textTheme.displayLarge?.copyWith(
                      fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 32, tablet: 48, desktop: 64),
                    ),
                  ),
                  SizedBox(height: isMobile ? 24 : 32),
                  if (_localImagePath != null) ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final imageSize = isMobile 
                            ? constraints.maxWidth * 0.85
                            : 200.0;
                        return ResponsiveImage(
                          base64: null, // No longer using Base64
                          localPath: _localImagePath ?? _activeDowntime?.localImagePath,
                          imageUrl: _activeDowntime?.imageUrl,
                          width: imageSize,
                          height: imageSize,
                        );
                      },
                    ),
                    SizedBox(height: isMobile ? 12 : 16),
                    SizedBox(
                      width: isMobile ? double.infinity : null,
                      child: ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _localImagePath = null;
                      });
                    },
                        icon: const Icon(Icons.delete),
                        label: const Text('Remove Photo'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 16 : 24,
                            vertical: isMobile ? 12 : 16,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: isMobile ? 16 : 24),
                  ],
                  if (isMobile) ...[
                    // Mobile: Stack buttons vertically
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.camera_alt),
                        label: const Text(AppStrings.addPhoto),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _endDowntime,
                        icon: const Icon(Icons.stop),
                        label: const Text(AppStrings.endDowntime),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ] else ...[
                    // Desktop/Tablet: Side by side
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.camera_alt),
                          label: const Text(AppStrings.addPhoto),
                        ),
                        const SizedBox(width: 16),
                        ElevatedButton.icon(
                          onPressed: _endDowntime,
                          icon: const Icon(Icons.stop),
                          label: const Text(AppStrings.endDowntime),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReasonSelector extends StatefulWidget {
  final List<ReasonTree> reasonTree;

  const _ReasonSelector({required this.reasonTree});

  @override
  State<_ReasonSelector> createState() => _ReasonSelectorState();
}

class _ReasonSelectorState extends State<_ReasonSelector> {
  ReasonTree? _selectedParent;
  ReasonTree? _selectedChild;

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveUtils.isMobile(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final bottomSheetHeight = isMobile ? screenHeight * 0.75 : screenHeight * 0.6;
    
    return Container(
      padding: ResponsiveUtils.responsivePadding(context),
      height: bottomSheetHeight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.selectReason,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 24),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              itemCount: widget.reasonTree.length,
              itemBuilder: (context, index) {
                final parent = widget.reasonTree[index];
                return ExpansionTile(
                  title: Text(
                    parent.label,
                    style: TextStyle(
                      fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 14, tablet: 16, desktop: 18),
                    ),
                  ),
                  onExpansionChanged: (expanded) {
                    if (expanded) {
                      setState(() {
                        _selectedParent = parent;
                        _selectedChild = null;
                      });
                    }
                  },
                  children: parent.children.map((child) {
                    return ListTile(
                      title: Text(
                        child.label,
                        style: TextStyle(
                          fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 13, tablet: 15, desktop: 16),
                        ),
                      ),
                      selected: _selectedChild?.code == child.code,
                      onTap: () {
                        setState(() {
                          _selectedChild = child;
                        });
                      },
                    );
                  }).toList(),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          if (isMobile) ...[
            // Mobile: Stack buttons vertically
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text(AppStrings.cancel),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _selectedParent != null && _selectedChild != null
                    ? () {
                        Navigator.pop(
                          context,
                          {
                            'code': _selectedParent!.code,
                            'label': _selectedParent!.label,
                            'subCode': _selectedChild!.code,
                            'subLabel': _selectedChild!.label,
                          },
                        );
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text(AppStrings.save),
              ),
            ),
          ] else ...[
            // Desktop/Tablet: Side by side
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(AppStrings.cancel),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _selectedParent != null && _selectedChild != null
                        ? () {
                            Navigator.pop(
                              context,
                              {
                                'code': _selectedParent!.code,
                                'label': _selectedParent!.label,
                                'subCode': _selectedChild!.code,
                                'subLabel': _selectedChild!.label,
                              },
                            );
                          }
                        : null,
                    child: const Text(AppStrings.save),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
