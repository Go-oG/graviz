import 'package:material_ui/material_ui.dart';

import '../model/base.dart';

typedef ExampleSelectionChanged = void Function(int catalogIndex, int groupIndex, int itemIndex);

class SideNavExpansionState {
  final Set<int> _expandedCatalogIndexes = {};
  final Set<(int, int)> _expandedGroupIndexes = {};
}

class SideNav extends StatefulWidget {
  final List<ExampleCatalog> catalogs;
  final ExampleCatalog selectedCatalog;
  final ExampleGroup selectedGroup;
  final ExampleItem? selectedItem;
  final String query;
  final ExampleSelectionChanged onSelectedItem;
  final SideNavExpansionState? expansionState;

  const SideNav({
    super.key,
    required this.catalogs,
    required this.selectedCatalog,
    required this.selectedGroup,
    required this.selectedItem,
    required this.query,
    required this.onSelectedItem,
    this.expansionState,
  });

  @override
  State<SideNav> createState() => _SideNavState();
}

class _SideNavState extends State<SideNav> {
  final SideNavExpansionState _localExpansionState = SideNavExpansionState();

  ///空查询时所有目录都完整可见，缓存一次避免每次重建都生成全部索引
  final Map<ExampleCatalog, List<_VisibleGroup>> _allVisibleGroups =
      Map<ExampleCatalog, List<_VisibleGroup>>.identity();

  SideNavExpansionState get _expansionState => widget.expansionState ?? _localExpansionState;

  @override
  Widget build(BuildContext context) {
    final keyword = widget.query.trim().toLowerCase();

    return ColoredBox(
      color: Colors.white,
      child: ListView.builder(
        key: const PageStorageKey('example-side-nav'),
        padding: EdgeInsets.zero,
        itemCount: widget.catalogs.length,
        itemBuilder: (context, index) {
          final catalog = widget.catalogs[index];
          final visibleGroups = _visibleGroups(catalog, keyword);
          if (keyword.isNotEmpty && visibleGroups.isEmpty) {
            return const SizedBox.shrink();
          }
          return _CatalogNavSection(
            catalogIndex: index,
            catalog: catalog,
            visibleGroups: visibleGroups,
            selectedCatalog: widget.selectedCatalog,
            selectedGroup: widget.selectedGroup,
            selectedItem: widget.selectedItem,
            expanded: _expansionState._expandedCatalogIndexes.contains(index),
            expandedGroupIndexes: _expansionState._expandedGroupIndexes,
            onToggle: () => _toggleCatalog(index),
            onToggleGroup: _toggleGroup,
            onSelectedItem: widget.onSelectedItem,
          );
        },
      ),
    );
  }

  List<_VisibleGroup> _visibleGroups(ExampleCatalog catalog, String keyword) {
    if (keyword.isEmpty) {
      return _allVisibleGroups[catalog] ??= _filterGroups(catalog, keyword);
    }
    return _filterGroups(catalog, keyword);
  }

  List<_VisibleGroup> _filterGroups(ExampleCatalog catalog, String keyword) {
    final visibleGroups = <_VisibleGroup>[];
    final catalogMatched = keyword.isNotEmpty && catalog.title.toLowerCase().contains(keyword);

    for (var groupIndex = 0; groupIndex < catalog.groups.length; groupIndex++) {
      final group = catalog.groups[groupIndex];
      final groupMatched = keyword.isNotEmpty && group.title.toLowerCase().contains(keyword);
      final itemIndexes = <int>[];

      for (var itemIndex = 0; itemIndex < group.items.length; itemIndex++) {
        final itemMatched = group.items[itemIndex].title.toLowerCase().contains(keyword);
        if (keyword.isEmpty || catalogMatched || groupMatched || itemMatched) {
          itemIndexes.add(itemIndex);
        }
      }

      if (keyword.isEmpty || itemIndexes.isNotEmpty || groupMatched) {
        visibleGroups.add(_VisibleGroup(groupIndex, itemIndexes));
      }
    }

    return visibleGroups;
  }

  void _toggleCatalog(int catalogIndex) {
    setState(() {
      if (!_expansionState._expandedCatalogIndexes.remove(catalogIndex)) {
        _expansionState._expandedCatalogIndexes.add(catalogIndex);
      }
    });
  }

  void _toggleGroup(int catalogIndex, int groupIndex) {
    final path = (catalogIndex, groupIndex);
    setState(() {
      if (!_expansionState._expandedGroupIndexes.remove(path)) {
        _expansionState._expandedGroupIndexes.add(path);
      }
    });
  }
}

class _CatalogNavSection extends StatelessWidget {
  final int catalogIndex;
  final ExampleCatalog catalog;
  final ExampleCatalog selectedCatalog;
  final ExampleGroup selectedGroup;
  final ExampleItem? selectedItem;
  final bool expanded;
  final Set<(int, int)> expandedGroupIndexes;
  final List<_VisibleGroup> visibleGroups;
  final VoidCallback onToggle;
  final void Function(int catalogIndex, int groupIndex) onToggleGroup;
  final ExampleSelectionChanged onSelectedItem;

  const _CatalogNavSection({
    required this.catalogIndex,
    required this.catalog,
    required this.visibleGroups,
    required this.selectedCatalog,
    required this.selectedGroup,
    required this.selectedItem,
    required this.expanded,
    required this.expandedGroupIndexes,
    required this.onToggle,
    required this.onToggleGroup,
    required this.onSelectedItem,
  });

  @override
  Widget build(BuildContext context) {
    final selected = identical(catalog, selectedCatalog);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TreeNavHeader(
          level: 0,
          title: catalog.title,
          count: catalog.itemCount,
          selected: selected,
          expanded: expanded,
          onTap: onToggle,
          fontSize: 13,
        ),
        if (expanded)
          for (final visibleGroup in visibleGroups)
            _GroupNavSection(
              catalogIndex: catalogIndex,
              catalog: catalog,
              groupIndex: visibleGroup.groupIndex,
              group: catalog.groups[visibleGroup.groupIndex],
              itemIndexes: visibleGroup.itemIndexes,
              selectedCatalog: selectedCatalog,
              selectedGroup: selectedGroup,
              selectedItem: selectedItem,
              expanded: expandedGroupIndexes.contains((catalogIndex, visibleGroup.groupIndex)),
              onToggle: () => onToggleGroup(catalogIndex, visibleGroup.groupIndex),
              onSelectedItem: onSelectedItem,
            ),
      ],
    );
  }
}

class _GroupNavSection extends StatelessWidget {
  final int catalogIndex;
  final ExampleCatalog catalog;
  final int groupIndex;
  final ExampleGroup group;
  final ExampleCatalog selectedCatalog;
  final ExampleGroup selectedGroup;
  final ExampleItem? selectedItem;
  final bool expanded;
  final List<int> itemIndexes;
  final VoidCallback onToggle;
  final ExampleSelectionChanged onSelectedItem;

  const _GroupNavSection({
    required this.catalogIndex,
    required this.catalog,
    required this.groupIndex,
    required this.group,
    required this.itemIndexes,
    required this.selectedCatalog,
    required this.selectedGroup,
    required this.selectedItem,
    required this.expanded,
    required this.onToggle,
    required this.onSelectedItem,
  });

  @override
  Widget build(BuildContext context) {
    final selected = identical(catalog, selectedCatalog) && identical(group, selectedGroup);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TreeNavHeader(
          level: 1,
          title: group.title,
          count: group.items.length,
          selected: selected,
          expanded: expanded,
          onTap: onToggle,
          fontSize: 12.5,
        ),
        if (expanded && itemIndexes.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(58, 2, 18, 8),
            child: Text('暂无示例', style: TextStyle(fontSize: 12, color: Color(0xff98a2b3))),
          )
        else if (expanded)
          for (final itemIndex in itemIndexes)
            _ExampleNavItem(
              item: group.items[itemIndex],
              selected: selected && identical(group.items[itemIndex], selectedItem),
              onTap: () => onSelectedItem(catalogIndex, groupIndex, itemIndex),
            ),
      ],
    );
  }
}

class _ExampleNavItem extends StatelessWidget {
  final ExampleItem item;
  final bool selected;
  final VoidCallback onTap;

  const _ExampleNavItem({required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final w = 116.0;
    final h = 80.0;
    Widget itemWidget;
    if (item.imgPath.isEmpty) {
      itemWidget = SizedBox(
        width: w,
        height: h,
        child: ColoredBox(color: Colors.grey.shade500),
      );
    } else {
      itemWidget = Image.asset(item.assetsImage, width: w, fit: BoxFit.contain);
    }

    itemWidget = DecoratedBox(
      decoration: BoxDecoration(
        border: selected ? BoxBorder.all(color: Colors.purple, strokeAlign: BorderSide.strokeAlignInside) : null,
        color: Colors.white,
      ),
      child: itemWidget,
    );

    return GestureDetector(
      onTap: onTap,
      child: Container(
        color: const Color(0xFFF5F5F5),
        padding: EdgeInsets.only(top: 8, left: 32),
        width: double.infinity,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: w,
            child: Stack(
              fit: StackFit.loose,
              children: [
                itemWidget,
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 9, color: selected ? const Color(0xff0958d9) : Colors.black87),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TreeNavHeader extends StatelessWidget {
  final int level;
  final String title;
  final int count;
  final bool selected;
  final bool expanded;
  final VoidCallback? onTap;
  final double fontSize;

  const _TreeNavHeader({
    required this.level,
    required this.title,
    required this.count,
    required this.selected,
    required this.expanded,
    required this.onTap,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final left = level == 0 ? 14.0 : 30.0;
    final height = 56.0;
    final color = level == 0 ? Colors.white : const Color(0xffFAFAFA);
    return Container(
      color: color,
      height: height,
      padding: EdgeInsets.fromLTRB(left, 0, 12, 0),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w500, color: Colors.black87),
              ),
            ),
            _CountBadge(count: count, selected: selected),
            const SizedBox(width: 4),
            Icon(expanded ? Icons.expand_more : Icons.chevron_right, size: 18, color: Colors.black87),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  final bool selected;

  const _CountBadge({required this.count, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: selected ? const Color(0xffd6e7ff) : const Color(0xfff2f4f7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: selected ? const Color(0xff1677ff) : const Color(0xff98a2b3),
        ),
      ),
    );
  }
}

class _VisibleGroup {
  final int groupIndex;
  final List<int> itemIndexes;

  const _VisibleGroup(this.groupIndex, this.itemIndexes);
}
