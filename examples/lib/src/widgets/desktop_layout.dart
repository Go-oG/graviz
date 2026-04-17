import 'package:material_ui/material_ui.dart';

import '../model/base.dart';
import 'example_detail_view.dart';
import 'side_nav.dart';

class DesktopLayout extends StatelessWidget {
  final List<ExampleCatalog> catalogs;
  final ExampleCatalog selectedCatalog;
  final ExampleGroup selectedGroup;
  final ExampleItem? selectedItem;
  final String query;
  final ExampleSelectionChanged onSelectItem;

  const DesktopLayout({
    super.key,
    required this.catalogs,
    required this.selectedCatalog,
    required this.selectedGroup,
    required this.selectedItem,
    required this.query,
    required this.onSelectItem,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 280,
          child: SideNav(
            catalogs: catalogs,
            selectedCatalog: selectedCatalog,
            selectedGroup: selectedGroup,
            selectedItem: selectedItem,
            query: query,
            onSelectedItem: onSelectItem,
          ),
        ),
        const VerticalDivider(width: 1, color: Color(0xffe5e8ef)),
        Expanded(
          child: ExampleDetailView(
            catalog: selectedCatalog,
            group: selectedGroup,
            item: selectedItem,
          ),
        ),
      ],
    );
  }
}
