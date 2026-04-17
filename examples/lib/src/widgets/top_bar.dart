import 'package:material_ui/material_ui.dart' hide Animation;

import '../../utils.dart';

class TopBar extends StatefulWidget {
  final String query;
  final ValueChanged<String> onQueryChanged;

  const TopBar({super.key, required this.query, required this.onQueryChanged});

  @override
  State<TopBar> createState() => _TopBarState();
}

class _TopBarState extends State<TopBar> {
  late final  _searchController = TextEditingController(text: widget.query);

  @override
  void didUpdateWidget(covariant TopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query && _searchController.text != widget.query) {
      _searchController.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = isMobile(MediaQuery.of(context).size.width);
    return Container(
      height: compact ? 52 : 64,
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xffe5e8ef))),
      ),
      child: Row(
        children: [
          _buildLogo(),
          const SizedBox(width: 10),
          if (!compact) ...[_buildTitle(), const SizedBox(width: 20)],
          _buildSubtitle(),
          const Spacer(),
          _buildSearch(compact),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: const Color(0xff1677ff), borderRadius: BorderRadius.circular(6)),
      alignment: Alignment.center,
      child: const Text(
        'G',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildTitle() {
    return const Text(
      'Graviz',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xff111827)),
    );
  }

  Widget _buildSubtitle() {
    return const Text(
      'Examples',
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xff1677ff)),
    );
  }

  Widget _buildSearch(bool compact) {
    return SizedBox(
      width: compact ? 180 : 260,
      child: TextField(
        controller: _searchController,
        onChanged: widget.onQueryChanged,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Search...',
          prefixIcon: const Icon(Icons.search, size: 18),
          filled: true,
          fillColor: const Color(0xfff4f6fb),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xffdde3ee)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xffdde3ee)),
          ),
        ),
      ),
    );
  }
}
