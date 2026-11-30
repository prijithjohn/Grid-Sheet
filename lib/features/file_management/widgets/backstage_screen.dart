import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/persistence/file_persistence_service.dart';
import '../../../data/persistence/recent_files_service.dart';
import '../../../domain/domain.dart';
import '../../print/dialogs/print_preview_dialog.dart';
import '../../templates/templates.dart';
import '../../history/dialogs/version_history_dialog.dart';

/// Full-screen Grid Sheet Backstage view (File / Home screen overlay)
/// with clean document workflows and without account/upgrade UI.
class BackstageScreen extends StatefulWidget {
  const BackstageScreen({
    super.key,
    required this.state,
    required this.onBack,
    required this.onNew,
    required this.onOpen,
    this.onImportXlsx,
    this.onImportCsv,
    required this.onSave,
    required this.onSaveAs,
    this.onDownloadGsheet,
    this.onDownloadXlsx,
    this.onExportXlsx,
    this.onExportPdf,
    required this.onExportCsv,
    required this.onExportTsv,
    required this.onClose,
    this.onOpenPath,
    this.recentFilesService,
  });

  final WorkbookState state;
  final VoidCallback onBack;
  final VoidCallback onNew;
  final VoidCallback onOpen;
  final VoidCallback? onImportXlsx;
  final VoidCallback? onImportCsv;
  final VoidCallback onSave;
  final VoidCallback onSaveAs;
  final VoidCallback? onDownloadGsheet;
  final VoidCallback? onDownloadXlsx;
  final VoidCallback? onExportXlsx;
  final VoidCallback? onExportPdf;
  final VoidCallback onExportCsv;
  final VoidCallback onExportTsv;
  final VoidCallback onClose;
  final void Function(String path)? onOpenPath;
  final RecentFilesService? recentFilesService;

  @override
  State<BackstageScreen> createState() => _BackstageScreenState();
}

class _BackstageScreenState extends State<BackstageScreen> {
  String _activeNav =
      'Home'; // Home, New, Open, Info, Save, Save As, Export, Close
  int _activeListTab = 0; // 0: Recent, 1: Pinned
  List<String> _recentFiles = [];
  Set<String> _pinnedFiles = {};
  bool _isLoadingRecents = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadRecents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecents() async {
    final service = widget.recentFilesService ?? RecentFilesService();
    try {
      final list = await service.getRecentFiles();
      final pinned = await service.getPinnedFiles();
      if (mounted) {
        setState(() {
          _recentFiles = list;
          _pinnedFiles = Set.from(pinned);
          _isLoadingRecents = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _recentFiles = [];
          _pinnedFiles = {};
          _isLoadingRecents = false;
        });
      }
    }
  }

  Future<void> _togglePin(String filePath) async {
    setState(() {
      if (_pinnedFiles.contains(filePath)) {
        _pinnedFiles.remove(filePath);
      } else {
        _pinnedFiles.add(filePath);
      }
    });
    final service = widget.recentFilesService ?? RecentFilesService();
    await service.togglePin(filePath);
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _openTemplateGallery() {
    TemplateGalleryDialog.show(
      context,
      onSelectTemplate: (template) {
        widget.state.loadWorkbook(template.createWorkbook());
        widget.onBack();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 650;

    if (isMobile) {
      return Scaffold(
        backgroundColor: AppColors.canvasWhite,
        body: SafeArea(
          child: Column(
            children: [
              // Top Bar with back button to active workbook
              _buildMobileHeader(),

              // Horizontal navigation for categories and quick actions
              _buildMobileNavStrip(),

              // Active Content Panel
              Expanded(child: _buildMainPanel(isMobile: true)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.canvasWhite,
      body: Row(
        children: [
          // 1. Left Navigation Sidebar
          _buildSidebar(),

          // 2. Main Content Area
          Expanded(child: _buildMainPanel()),
        ],
      ),
    );
  }

  Widget _buildMobileHeader() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: AppColors.primaryContainer,
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        children: [
          // Top Return to Document Button
          Tooltip(
            message: 'Return to workbook',
            child: InkWell(
              key: const Key('backstage_back_button'),
              onTap: widget.onBack,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.canvasWhite.withValues(alpha: 0.4),
                    width: 1,
                  ),
                  color: AppColors.deepGreen,
                ),
                child: const Icon(
                  Icons.arrow_back,
                  color: AppColors.canvasWhite,
                  size: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.grid_on_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _activeNav == 'Home' ? 'File' : 'File: $_activeNav',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.save_outlined,
              color: Colors.white,
              size: 20,
            ),
            tooltip: 'Save',
            onPressed: widget.onSave,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileNavStrip() {
    return Container(
      height: 42,
      color: AppColors.primary,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            _buildMobileNavItem(
              id: 'Home',
              icon: Icons.home_outlined,
              label: 'Home',
              onTap: () => setState(() => _activeNav = 'Home'),
            ),
            _buildMobileNavItem(
              key: const Key('ribbon_file_new_button'),
              id: 'New',
              icon: Icons.add_circle_outline,
              label: 'New',
              onTap: () {
                setState(() => _activeNav = 'New');
                widget.onNew();
              },
            ),
            _buildMobileNavItem(
              key: const Key('ribbon_file_open_button'),
              id: 'Open',
              icon: Icons.folder_open_outlined,
              label: 'Open',
              onTap: widget.onOpen,
            ),
            _buildMobileNavItem(
              key: const Key('ribbon_file_save_button'),
              id: 'Save',
              icon: Icons.save_outlined,
              label: 'Save',
              onTap: widget.onSave,
            ),
            _buildMobileNavItem(
              key: const Key('ribbon_file_save_as_button'),
              id: 'Save As',
              icon: Icons.save_as_outlined,
              label: 'Save As',
              onTap: widget.onSaveAs,
            ),
            _buildMobileNavItem(
              key: const Key('ribbon_file_download_button'),
              id: 'Download',
              icon: Icons.download_outlined,
              label: 'Download',
              onTap: () => setState(() => _activeNav = 'Download'),
            ),
            _buildMobileNavItem(
              id: 'Export',
              icon: Icons.upload_file_outlined,
              label: 'Export',
              onTap: () => setState(() => _activeNav = 'Export'),
            ),
            _buildMobileNavItem(
              key: const Key('ribbon_file_import_button'),
              id: 'Import',
              icon: Icons.file_download_outlined,
              label: 'Import',
              onTap: () => setState(() => _activeNav = 'Import'),
            ),
            _buildMobileNavItem(
              id: 'Print',
              icon: Icons.print_outlined,
              label: 'Print',
              onTap: () {
                widget.onBack();
                PrintPreviewDialog.show(context, widget.state);
              },
            ),
            _buildMobileNavItem(
              id: 'Info',
              icon: Icons.info_outline,
              label: 'Info',
              onTap: () => setState(() => _activeNav = 'Info'),
            ),
            _buildMobileNavItem(
              id: 'Close',
              icon: Icons.close,
              label: 'Close',
              onTap: widget.onClose,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileNavItem({
    Key? key,
    required String id,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final isActive = _activeNav == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isActive ? AppColors.deepGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isActive
                  ? AppColors.canvasWhite.withValues(alpha: 0.3)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: Colors.white),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 170,
      color: AppColors.primary,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Return to Document Button
          Padding(
            padding: const EdgeInsets.only(left: 14, bottom: 16),
            child: Tooltip(
              message: 'Return to workbook',
              child: InkWell(
                key: const Key('backstage_back_button'),
                onTap: widget.onBack,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.canvasWhite.withValues(alpha: 0.4),
                      width: 1,
                    ),
                    color: AppColors.deepGreen,
                  ),
                  child: const Icon(
                    Icons.arrow_back,
                    color: AppColors.canvasWhite,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),

          // Primary Navigation Items
          _buildNavItem(
            id: 'Home',
            icon: Icons.home_outlined,
            label: 'Home',
            onTap: () => setState(() => _activeNav = 'Home'),
          ),
          _buildNavItem(
            key: const Key('ribbon_file_new_button'),
            id: 'New',
            icon: Icons.add_circle_outline,
            label: 'New',
            onTap: () {
              setState(() => _activeNav = 'New');
              widget.onNew();
            },
          ),
          _buildNavItem(
            key: const Key('ribbon_file_open_button'),
            id: 'Open',
            icon: Icons.folder_open_outlined,
            label: 'Open',
            onTap: widget.onOpen,
          ),
          _buildNavItem(
            key: const Key('ribbon_file_import_button'),
            id: 'Import',
            icon: Icons.file_download_outlined,
            label: 'Import',
            onTap: () => setState(() => _activeNav = 'Import'),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Divider(
              color: AppColors.canvasWhite.withValues(alpha: 0.2),
              height: 1,
            ),
          ),

          _buildNavItem(
            id: 'Info',
            icon: Icons.info_outline,
            label: 'Info',
            onTap: () => setState(() => _activeNav = 'Info'),
          ),
          _buildNavItem(
            key: const Key('ribbon_file_version_history_button'),
            id: 'History',
            icon: Icons.history,
            label: 'Version History',
            onTap: () {
              widget.onBack();
              VersionHistoryDialog.show(context, widget.state);
            },
          ),
          _buildNavItem(
            key: const Key('ribbon_file_save_button'),
            id: 'Save',
            icon: Icons.save_outlined,
            label: 'Save',
            onTap: widget.onSave,
          ),
          _buildNavItem(
            key: const Key('ribbon_file_save_as_button'),
            id: 'Save As',
            icon: Icons.save_as_outlined,
            label: 'Save As',
            onTap: widget.onSaveAs,
          ),
          _buildNavItem(
            key: const Key('ribbon_file_download_button'),
            id: 'Download',
            icon: Icons.download_outlined,
            label: 'Download',
            onTap: () => setState(() => _activeNav = 'Download'),
          ),
          _buildNavItem(
            id: 'Export',
            icon: Icons.upload_file_outlined,
            label: 'Export',
            onTap: () => setState(() => _activeNav = 'Export'),
          ),
          _buildNavItem(
            id: 'Print',
            icon: Icons.print_outlined,
            label: 'Print',
            onTap: () {
              widget.onBack();
              PrintPreviewDialog.show(context, widget.state);
            },
          ),
          _buildNavItem(
            id: 'Close',
            icon: Icons.close,
            label: 'Close',
            onTap: widget.onClose,
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    Key? key,
    required String id,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final isActive = _activeNav == id;

    return InkWell(
      key: key,
      onTap: onTap,
      child: Container(
        height: 38,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? AppColors.deepGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.canvasWhite),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  color: AppColors.canvasWhite,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainPanel({bool isMobile = false}) {
    switch (_activeNav) {
      case 'Info':
        return _buildInfoPanel(isMobile: isMobile);
      case 'Import':
        return _buildImportPanel(isMobile: isMobile);
      case 'Download':
        return _buildDownloadPanel(isMobile: isMobile);
      case 'Export':
        return _buildExportPanel(isMobile: isMobile);
      default:
        return _buildHomePanel(isMobile: isMobile);
    }
  }

  Widget _buildHomePanel({bool isMobile = false}) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 36,
        vertical: isMobile ? 16 : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting Heading
          Text(
            _getGreeting(),
            style: TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: isMobile ? 22 : 26,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: isMobile ? 16 : 24),

          // Mobile Quick Actions
          if (isMobile) _buildMobileQuickActionsGrid(),

          // New Workbook Templates Section
          Row(
            children: [
              const Text(
                'New',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              InkWell(
                key: const Key('backstage_more_templates_button'),
                onTap: _openTemplateGallery,
                child: const Row(
                  children: [
                    Text(
                      'More templates',
                      style: TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward,
                      size: 12,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Template Cards Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildTemplateCard(
                  title: 'Blank workbook',
                  subtitle: '',
                  icon: Icons.grid_on,
                  isPrimary: true,
                  onTap: widget.onNew,
                ),
                const SizedBox(width: 14),
                _buildTemplateCard(
                  title: 'Welcome to Grid Sheet',
                  subtitle: 'Take a tour',
                  icon: Icons.explore_outlined,
                  onTap: () {
                    if (widget.onOpenPath != null) {
                      widget.onOpenPath!('Welcome to Grid Sheet.gsheet');
                    } else {
                      widget.onNew();
                    }
                  },
                ),
                const SizedBox(width: 14),
                _buildTemplateCard(
                  title: 'Formula tutorial',
                  subtitle: 'Get started with Formulas',
                  icon: Icons.functions,
                  onTap: () {
                    widget.onNew();
                    widget.state.editCellAt(const CellCoordinate(0, 0), '10');
                    widget.state.editCellAt(const CellCoordinate(1, 0), '20');
                    widget.state.editCellAt(
                      const CellCoordinate(2, 0),
                      '=SUM(A1:A2)',
                    );
                  },
                ),
                const SizedBox(width: 14),
                _buildTemplateCard(
                  title: 'Monthly Budget',
                  subtitle: 'Personal Finance',
                  icon: Icons.attach_money,
                  onTap: () {
                    if (widget.onOpenPath != null) {
                      widget.onOpenPath!('Monthly Budget.gsheet');
                    } else {
                      widget.onNew();
                    }
                  },
                ),
                const SizedBox(width: 14),
                _buildTemplateCard(
                  title: 'Sales Pipeline',
                  subtitle: 'Business Tracking',
                  icon: Icons.trending_up,
                  onTap: () {
                    if (widget.onOpenPath != null) {
                      widget.onOpenPath!('Sales Pipeline.gsheet');
                    } else {
                      widget.onNew();
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // Search Box for files
          Container(
            constraints: const BoxConstraints(maxWidth: 380),
            width: double.infinity,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.recessedChrome,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.neutralBorder, width: 1),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.search,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('file_search_field'),
                    controller: _searchController,
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Search for a file',
                      hintStyle: TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  InkWell(
                    onTap: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    child: const Icon(
                      Icons.clear,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // File List Tabs
          Row(
            children: [
              _buildListTab('Recent', 0),
              const SizedBox(width: 20),
              _buildListTab('Pinned', 1),
            ],
          ),
          const Divider(color: AppColors.neutralBorder, height: 1),

          const SizedBox(height: 14),

          // File List Table Header
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Name',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Date modified',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Recent Files Rows
          _buildRecentFilesList(),
        ],
      ),
    );
  }

  Widget _buildMobileQuickActionsGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Actions',
          style: TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildQuickActionTile(
              key: const Key('mobile_action_new'),
              icon: Icons.add_circle_outline,
              label: 'New',
              onTap: widget.onNew,
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_open'),
              icon: Icons.folder_open_outlined,
              label: 'Open',
              onTap: widget.onOpen,
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_save'),
              icon: Icons.save_outlined,
              label: 'Save',
              onTap: widget.onSave,
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_save_as'),
              icon: Icons.save_as_outlined,
              label: 'Save As',
              onTap: widget.onSaveAs,
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_download'),
              icon: Icons.download_outlined,
              label: 'Download',
              onTap: () => setState(() => _activeNav = 'Download'),
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_export'),
              icon: Icons.upload_file_outlined,
              label: 'Export',
              onTap: () => setState(() => _activeNav = 'Export'),
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_import'),
              icon: Icons.file_download_outlined,
              label: 'Import',
              onTap: () => setState(() => _activeNav = 'Import'),
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_print'),
              icon: Icons.print_outlined,
              label: 'Print',
              onTap: () {
                widget.onBack();
                PrintPreviewDialog.show(context, widget.state);
              },
            ),
            _buildQuickActionTile(
              key: const Key('mobile_action_close'),
              icon: Icons.close_rounded,
              label: 'Close',
              isDestructive: true,
              onTap: widget.onClose,
            ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _buildQuickActionTile({
    Key? key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 68,
        height: 58,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: isDestructive
              ? const Color(0xFFFEE2E2)
              : AppColors.recessedChrome,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isDestructive
                ? const Color(0xFFFCA5A5)
                : AppColors.neutralBorder,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isDestructive ? AppColors.errorRed : AppColors.primary,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isDestructive
                    ? AppColors.errorRed
                    : AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTemplateCard({
    required String title,
    required String subtitle,
    required IconData icon,
    bool isPrimary = false,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        width: 140,
        height: 130,
        decoration: BoxDecoration(
          color: AppColors.recessedChrome,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isPrimary ? AppColors.primary : AppColors.neutralBorder,
            width: isPrimary ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            // Preview thumbnail
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.canvasWhite,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: AppColors.neutralBorder,
                    width: 0.5,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _MiniGridPainter()),
                    ),
                    Center(
                      child: Icon(icon, size: 28, color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
            // Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 9,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListTab(String title, int index) {
    final isActive = _activeListTab == index;
    return InkWell(
      onTap: () => setState(() => _activeListTab = index),
      child: Container(
        padding: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isActive ? AppColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildRecentFilesList() {
    if (_isLoadingRecents) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'Loading...',
            style: TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
    }

    final isPinnedTab = _activeListTab == 1;
    final query = _searchController.text.trim().toLowerCase();

    if (_recentFiles.isNotEmpty) {
      var list = isPinnedTab
          ? _recentFiles.where((f) => _pinnedFiles.contains(f)).toList()
          : _recentFiles;
      if (query.isNotEmpty) {
        list = list.where((f) => f.toLowerCase().contains(query)).toList();
      }

      if (list.isEmpty) {
        if (isPinnedTab) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            child: Center(
              child: Column(
                children: [
                  Icon(
                    Icons.push_pin_outlined,
                    size: 36,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No pinned files',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Tap the pin icon on any file to keep it at the top of your list.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Center(
            child: Text(
              'No matching files found.',
              style: TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        );
      }

      return Column(
        children: [
          for (final filePath in list)
            _buildFileRow(
              name: p.basename(filePath),
              path: p.dirname(filePath),
              date: 'Recently opened',
              isPinned: _pinnedFiles.contains(filePath),
              onTogglePin: () => _togglePin(filePath),
              onTap: () {
                if (widget.onOpenPath != null) {
                  widget.onOpenPath!(filePath);
                } else {
                  widget.onOpen();
                }
              },
            ),
        ],
      );
    }

    final defaultSamples = [
      {
        'name': 'Expenses 2026.gsheet',
        'path': 'Downloads',
        'date': 'Today at 10:47 AM',
      },
      {
        'name': 'Q3 Financial Report.gsheet',
        'path': 'Documents » GridSheet',
        'date': 'Yesterday at 3:15 PM',
      },
      {
        'name': 'Inventory Matrix.csv',
        'path': 'Project » Raw Invoices',
        'date': '24 October',
      },
      {
        'name': 'Annual Forecast 2026.gsheet',
        'path': 'Desktop',
        'date': '20 October',
      },
    ];

    var sampleList = isPinnedTab
        ? defaultSamples
              .where((item) => _pinnedFiles.contains(item['name']))
              .toList()
        : defaultSamples;

    if (query.isNotEmpty) {
      sampleList = sampleList
          .where((item) => item['name']!.toLowerCase().contains(query))
          .toList();
    }

    if (sampleList.isEmpty) {
      if (isPinnedTab) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Center(
            child: Column(
              children: [
                Icon(
                  Icons.push_pin_outlined,
                  size: 36,
                  color: AppColors.textSecondary,
                ),
                SizedBox(height: 10),
                Text(
                  'No pinned files',
                  style: TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Tap the pin icon on any file to keep it at the top of your list.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Center(
          child: Text(
            'No matching files found.',
            style: TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final item in sampleList)
          _buildFileRow(
            name: item['name']!,
            path: item['path']!,
            date: item['date']!,
            isPinned: _pinnedFiles.contains(item['name']!),
            onTogglePin: () => _togglePin(item['name']!),
            onTap: () {
              final sampleName = item['name']!;
              if (widget.onOpenPath != null) {
                widget.onOpenPath!(sampleName);
              } else {
                widget.onOpen();
              }
            },
          ),
      ],
    );
  }

  Widget _buildFileRow({
    required String name,
    required String path,
    required String date,
    bool isPinned = false,
    VoidCallback? onTogglePin,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(3),
              ),
              alignment: Alignment.center,
              child: const Text(
                'G',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    path,
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                date,
                style: const TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            IconButton(
              key: Key('pin_file_$name'),
              icon: Icon(
                isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                size: 16,
                color: isPinned ? AppColors.primary : AppColors.textSecondary,
              ),
              tooltip: isPinned ? 'Unpin file' : 'Pin file',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: onTogglePin,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoPanel({bool isMobile = false}) {
    final sheet = widget.state.activeWorksheet;
    final totalCells = sheet.populatedCells.length;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Workbook Information',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 20),
          _buildInfoRow(
            'Document Title',
            widget.state.title.isNotEmpty ? widget.state.title : 'Untitled',
          ),
          _buildInfoRow(
            'File Location',
            widget.state.filePath ?? 'Not saved yet',
          ),
          _buildInfoRow(
            'Dirty Status',
            widget.state.isDirty
                ? 'Unsaved edits present'
                : 'All changes saved',
          ),
          _buildInfoRow(
            'Worksheets',
            '${widget.state.sheets.length} sheets (${sheet.name} active)',
          ),
          _buildInfoRow(
            'Populated Cells',
            '$totalCells cells with values or formulas',
          ),
          _buildInfoRow(
            'Formula Engine',
            'Grid Sheet AST Dependency Recalculation Engine',
          ),
          _buildInfoRow(
            'Storage Format',
            'Grid Sheet JSON Schema (.gsheet) / UTF-8 CSV',
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              widget.onBack();
              VersionHistoryDialog.show(context, widget.state);
            },
            icon: const Icon(Icons.history, size: 18),
            label: const Text('Manage Version History & Rollback'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImportPanel({bool isMobile = false}) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Import Spreadsheet',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Load external spreadsheet workbooks into Grid Sheet. Supported formats: .xlsx, .csv, .tsv.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _buildExportOptionCard(
                title: 'Import Excel (.xlsx)',
                description: 'Import all worksheets, formulas, cell styles, column widths, and merged ranges from Microsoft Excel.',
                icon: Icons.table_view_outlined,
                isMobile: isMobile,
                onTap: () {
                  widget.onImportXlsx?.call();
                },
              ),
              _buildExportOptionCard(
                title: 'Import Delimited Text (.csv / .tsv)',
                description: 'Import structured tabular data into the active worksheet or a new sheet tab.',
                icon: Icons.file_upload_outlined,
                isMobile: isMobile,
                onTap: () {
                  widget.onImportCsv?.call();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadPanel({bool isMobile = false}) {
    final baseTitle = widget.state.title.isNotEmpty
        ? widget.state.title
        : 'Workbook';
    final gsheetName = formatWorkbookFileName(
      baseTitle,
      targetFormat: 'gsheet',
    );
    final xlsxName = formatWorkbookFileName(baseTitle, targetFormat: 'xlsx');

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Download Workbook',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Choose the download format that best matches your workflow.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 20,
            runSpacing: 20,
            children: [
              _buildDownloadOptionCard(
                key: const Key('backstage_download_xlsx_button'),
                title: 'Microsoft Excel Workbook (.xlsx)',
                extensionBadge: '.xlsx',
                description:
                    'Standard Excel Open XML format. Compatible with Microsoft Excel, '
                    'Google Sheets, and LibreOffice Calc.',
                recommendedFor:
                    'Sharing, external reporting, and opening in Excel.',
                previewFileName: xlsxName,
                icon: Icons.table_view_outlined,
                accentColor: const Color(0xFF107C41),
                isRecommended: true,
                buttonLabel: 'Download .xlsx',
                isMobile: isMobile,
                onTap: () {
                  widget.onBack();
                  widget.onDownloadXlsx?.call();
                },
              ),
              _buildDownloadOptionCard(
                key: const Key('backstage_download_gsheet_button'),
                title: 'Grid Sheet Workbook (.gsheet)',
                extensionBadge: '.gsheet',
                description:
                    'Native Grid Sheet format. Preserves all Grid Sheet-specific '
                    'features, formatting, and metadata.',
                recommendedFor:
                    'Continuing work in Grid Sheet with 100% fidelity.',
                previewFileName: gsheetName,
                icon: Icons.grid_on_outlined,
                accentColor: AppColors.primary,
                isRecommended: false,
                buttonLabel: 'Download .gsheet',
                isMobile: isMobile,
                onTap: () {
                  widget.onBack();
                  widget.onDownloadGsheet?.call();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadOptionCard({
    Key? key,
    required String title,
    required String extensionBadge,
    required String description,
    required String recommendedFor,
    required String previewFileName,
    required IconData icon,
    required Color accentColor,
    required bool isRecommended,
    required String buttonLabel,
    required VoidCallback onTap,
    bool isMobile = false,
  }) {
    return Container(
      constraints: BoxConstraints(maxWidth: isMobile ? double.infinity : 340),
      width: isMobile ? double.infinity : 340,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: AppColors.recessedChrome,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isRecommended
              ? accentColor.withValues(alpha: 0.5)
              : AppColors.neutralBorder,
          width: isRecommended ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: accentColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        extensionBadge,
                        style: TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            description,
            style: const TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Best for: ',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Expanded(
                child: Text(
                  recommendedFor,
                  style: const TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Filename: $previewFileName',
            style: const TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: 11,
              fontStyle: FontStyle.italic,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            key: key,
            onPressed: onTap,
            icon: const Icon(Icons.download, size: 16),
            label: Text(
              buttonLabel,
              style: const TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: AppColors.canvasWhite,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportPanel({bool isMobile = false}) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Export Workbook',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Export your spreadsheet data to standard external formats.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _buildExportOptionCard(
                title: 'Create PDF Document',
                description: 'Export worksheets, ranges, or the entire workbook to a high-fidelity PDF report with custom layouts and scaling.',
                icon: Icons.picture_as_pdf_outlined,
                isMobile: isMobile,
                onTap: () {
                  widget.onExportPdf?.call();
                  widget.onBack();
                },
              ),
              _buildExportOptionCard(
                title: 'Export to Excel (.xlsx)',
                description: 'Genuine Microsoft Excel workbook containing all sheets, formulas, formatting, and dimensions.',
                icon: Icons.description_outlined,
                isMobile: isMobile,
                onTap: () {
                  widget.onExportXlsx?.call();
                  widget.onBack();
                },
              ),
              _buildExportOptionCard(
                title: 'Export Active Sheet as CSV',
                description: 'Standard comma-separated format compatible with spreadsheet software and data tools.',
                icon: Icons.table_chart_outlined,
                isMobile: isMobile,
                onTap: () {
                  widget.onExportCsv();
                  widget.onBack();
                },
              ),
              _buildExportOptionCard(
                title: 'Export Active Sheet as TSV',
                description: 'Tab-delimited text suitable for pasting directly into tables and spreadsheets.',
                icon: Icons.table_rows_outlined,
                isMobile: isMobile,
                onTap: () {
                  widget.onExportTsv();
                  widget.onBack();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExportOptionCard({
    required String title,
    required String description,
    required IconData icon,
    required VoidCallback onTap,
    bool isMobile = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        constraints: BoxConstraints(maxWidth: isMobile ? double.infinity : 240),
        width: isMobile ? double.infinity : 240,
        height: 130,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.recessedChrome,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.neutralBorder, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 24, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.gridline
      ..strokeWidth = 0.5;

    for (double y = 8; y < size.height; y += 8) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    for (double x = 12; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
