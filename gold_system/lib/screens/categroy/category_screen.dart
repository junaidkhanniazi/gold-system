import 'package:assan_jewel/sync/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/category_model.dart';
import '../../providers/category_provider.dart';
import '../widgets/permission_guard.dart';
import 'add_category_modal.dart';
import 'edit_category_modal.dart';

/// Modern Atelier Categories list. Preserves all CategoryProvider hooks
/// (init / loadCategories / syncFromServer / syncUnsyncedCategories /
///  setSearchQuery / deleteCategory) and the same PermissionGuard modules.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<CategoryProvider>();
      await provider.init();
      await provider.loadCategories();
      await provider.syncFromServer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CategoryProvider>();
    final categories = provider.filteredCategories;
    final total = provider.categories.length;
    final unsynced = provider.categories.where((c) => c.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Categories',
          subtitle: total == 0
              ? 'No categories yet'
              : '$total categor${total == 1 ? 'y' : 'ies'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.categories,
            PermissionGuard(
              module: 'Inventory',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: provider.isLoading,
                onPressed: provider.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await provider.loadCategories();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Inventory',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Add category',
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddCategoryModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search categories…',
          onChanged: provider.setSearchQuery,
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<CategoryModel>(
            rows: categories,
            isLoading: provider.isLoading,
            initialSortColumn: 0,
            pageSize: 25,
            rowAccent: (c) => c.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.category_outlined,
              title: 'No categories yet',
              body: 'Add a category so you can group inventory items by type.',
            ),
            columns: [
              AppTableColumn<CategoryModel>(
                label: 'Name',
                flex: 2,
                sortBy: (c) => c.name.toLowerCase(),
                cell: (c) => Text(
                  c.name.isEmpty ? '—' : c.name,
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppTableColumn<CategoryModel>(
                label: 'Description',
                flex: 4,
                sortBy: (c) => c.description.toLowerCase(),
                cell: (c) => Text(
                  c.description.isEmpty ? '—' : c.description,
                  style: c.description.isEmpty
                      ? DsType.body(color: DsColors.textSecondary)
                      : DsType.body(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppTableColumn<CategoryModel>(
                label: 'Status',
                width: 110,
                cell: (c) => AppChip(
                  label: c.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: c.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<CategoryModel>(
                label: '',
                width: 110,
                align: TextAlign.right,
                cell: (c) => _Actions(category: c, provider: provider),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.category, required this.provider});

  final CategoryModel category;
  final CategoryProvider provider;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        PermissionGuard(
          module: 'Inventory',
          action: PermissionAction.update,
          child: RowIconAction(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onTap: () => showDialog(
              context: context,
              builder: (_) => EditCategoryModal(category: category),
            ),
          ),
        ),
        PermissionGuard(
          module: 'Inventory',
          action: PermissionAction.delete,
          child: RowIconAction(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete',
            tone: DsColors.danger,
            onTap: () async {
              final ok = await confirmDelete(
                context,
                title: 'Delete category?',
                body:
                    'This will remove the category. Categories still used by items cannot be deleted.',
              );
              if (!ok || !context.mounted) return;
              final messenger = ScaffoldMessenger.of(context);
              final deleted = await provider.deleteCategory(category.id!);
              if (!deleted) {
                messenger.showSnackBar(SnackBar(
                  content: Text(provider.errorMessage ?? 'Delete failed.'),
                ));
              }
            },
          ),
        ),
      ],
    );
  }
}
