import 'package:material_ui/material_ui.dart';

import '../utils.dart';
import 'examples/index.dart';
import 'model/base.dart';
import 'widgets/desktop_layout.dart';
import 'widgets/mobile_layout.dart';
import 'widgets/top_bar.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final List<ExampleCatalog> catalogs;
  int selectedCatalogIndex = 0;
  int selectedGroupIndex = 0;
  int selectedItemIndex = 0;
  String query = '';

  @override
  void initState() {
    super.initState();
    catalogs = buildExamples();
  }

  @override
  Widget build(BuildContext context) {
    final selectedCatalog = catalogs[selectedCatalogIndex];
    final selectedGroup = selectedCatalog.groups[selectedGroupIndex];
    final currentItemIndex = selectedItemIndex < selectedGroup.items.length ? selectedItemIndex : 0;
    final selectedItem = selectedGroup.items.isEmpty ? null : selectedGroup.items[currentItemIndex];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            TopBar(
              query: query,
              onQueryChanged: (value) => setState(() {
                query = value;
              }),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (isCompact(constraints.maxWidth)) {
                    return MobileLayout(
                      catalogs: catalogs,
                      selectedCatalog: selectedCatalog,
                      selectedGroup: selectedGroup,
                      selectedItem: selectedItem,
                      query: query,
                      onSelectItem: _selectItem,
                    );
                  }
                  return DesktopLayout(
                    catalogs: catalogs,
                    selectedCatalog: selectedCatalog,
                    selectedGroup: selectedGroup,
                    selectedItem: selectedItem,
                    query: query,
                    onSelectItem: _selectItem,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _selectItem(int catalogIndex, int groupIndex, int itemIndex) {
    setState(() {
      selectedCatalogIndex = catalogIndex;
      selectedGroupIndex = groupIndex;
      selectedItemIndex = itemIndex;
    });
  }
}
