import 'package:material_ui/material_ui.dart';

import '../model/base.dart';
import 'example_detail_view.dart';
import 'side_nav.dart';

class MobileNavBar extends StatelessWidget {
  final String title;
  final VoidCallback onMenuTap;

  const MobileNavBar({super.key, required this.title, required this.onMenuTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xffe5e8ef))),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu, size: 20),
            onPressed: onMenuTap,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class MobileLayout extends StatefulWidget {
  final List<ExampleCatalog> catalogs;
  final ExampleCatalog selectedCatalog;
  final ExampleGroup selectedGroup;
  final ExampleItem? selectedItem;
  final String query;
  final ExampleSelectionChanged onSelectItem;

  const MobileLayout({
    super.key,
    required this.catalogs,
    required this.selectedCatalog,
    required this.selectedGroup,
    required this.selectedItem,
    required this.query,
    required this.onSelectItem,
  });

  @override
  State<MobileLayout> createState() => _MobileLayoutState();
}

class _MobileLayoutState extends State<MobileLayout> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _sideNavExpansionState = SideNavExpansionState();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        child: SafeArea(
          child: SideNav(
            catalogs: widget.catalogs,
            selectedCatalog: widget.selectedCatalog,
            selectedGroup: widget.selectedGroup,
            selectedItem: widget.selectedItem,
            query: widget.query,
            expansionState: _sideNavExpansionState,
            onSelectedItem: (catalogIndex, groupIndex, itemIndex) {
              widget.onSelectItem(catalogIndex, groupIndex, itemIndex);
              Navigator.of(context).maybePop();
            },
          ),
        ),
      ),
      body: Column(
        children: [
          MobileNavBar(
            title: widget.selectedItem?.title ?? widget.selectedGroup.title,
            onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          Expanded(
            child: ExampleDetailView(
              catalog: widget.selectedCatalog,
              group: widget.selectedGroup,
              item: widget.selectedItem,
            ),
          ),
        ],
      ),
    );
  }
}
