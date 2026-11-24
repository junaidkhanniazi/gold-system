import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/category_model.dart';
import '../../providers/category_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_add_category_modal.dart';
import 'mobile_edit_category_modal.dart';

/// Modern Atelier mobile categories list. Searchable, refreshable list
/// of categories with edit / delete actions (guarded).
class MobileCategoryScreens extends StatefulWidget {
  const MobileCategoryScreens({super.key});

  @override
  State<MobileCategoryScreens> createState() => _MobileCategoryScreensState();
}

class _MobileCategoryScreensState extends State<MobileCategoryScreens> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<CategoryProvider>();
      if (provider.categories.isEmpty) provider.loadCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CategoryProvider>();
    final categories = provider.filteredCategories;

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Categories'),
      title: 'Categories',
      subtitle: '${categories.length} entries',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      fab: PermissionGuard(
        module: 'Inventory',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddCategoryModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('Add category', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: provider.setSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Search categories…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadCategories(),
                    child: categories.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.category_outlined,
                                title: 'No categories yet',
                                body: 'Tap "Add category" to create one.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              DsSpacing.md,
                              0,
                              DsSpacing.md,
                              DsSpacing.xxl + 56,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: categories.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              final c = categories[index];
                              return _CategoryCard(
                                category: c,
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileEditCategoryModal(category: c),
                                ),
                                onDelete: () =>
                                    _confirmDelete(c.id!, provider),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, CategoryProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete category', style: DsType.h3()),
        content: Text(
          'Are you sure? This action cannot be undone.',
          style: DsType.body(),
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
          ),
          AppButton.danger(
            label: 'Delete',
            icon: Icons.delete_outline_rounded,
            onPressed: () async {
              Navigator.pop(context);
              final messenger = ScaffoldMessenger.of(context);
              final deleted = await provider.deleteCategory(id);
              if (!deleted) {
                messenger.showSnackBar(SnackBar(
                  content: Text(provider.errorMessage ?? 'Delete failed.'),
                ));
              }
            },
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.onEdit,
    required this.onDelete,
  });
  final CategoryModel category;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: DsColors.gold500.withValues(alpha: .14),
                  borderRadius: DsRadius.smR,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.category_outlined,
                  color: DsColors.gold700,
                  size: 18,
                ),
              ),
              const SizedBox(width: DsSpacing.sm + 2),
              Expanded(
                child: Text(
                  category.name,
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          Text(
            category.description.isEmpty
                ? 'No description provided'
                : category.description,
            style: DsType.small(color: DsColors.textSecondary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PermissionGuard(
                module: 'Inventory',
                action: PermissionAction.update,
                child: _ActionIcon(
                  icon: Icons.edit_outlined,
                  tone: DsColors.gold700,
                  onTap: onEdit,
                ),
              ),
              const SizedBox(width: 6),
              PermissionGuard(
                module: 'Inventory',
                action: PermissionAction.delete,
                child: _ActionIcon(
                  icon: Icons.delete_outline_rounded,
                  tone: DsColors.danger,
                  onTap: onDelete,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.tone,
    required this.onTap,
  });
  final IconData icon;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: tone, size: 18),
      ),
    );
  }
}
