import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/helpers/theme.dart';

/// A field narrowing the list under it as the user types: a magnifier, what
/// it finds as its hint, and a cross to empty it.
class FilterField extends StatefulWidget {
  final String hintText;
  final ValueChanged<String> onChanged;

  const FilterField(
      {required this.hintText, required this.onChanged, super.key});

  @override
  State<FilterField> createState() => _FilterFieldState();
}

class _FilterFieldState extends State<FilterField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.homl.ink;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) => TextField(
        controller: _controller,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        // Mobile platforms keep the focus by default: a tap on the list
        // gives the screen back.
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hintText,
          hintStyle: TextStyle(fontSize: 15, color: ink.withValues(alpha: 0.6)),
          // A bare glyph: centered by hand in the slot (see TagInput).
          prefixIcon: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: FaIcon(FontAwesomeIcons.magnifyingGlass,
                size: 16, color: ink.withValues(alpha: 0.45)),
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                  icon: FaIcon(FontAwesomeIcons.solidCircleXmark,
                      size: 18, color: ink.withValues(alpha: 0.35)),
                  onPressed: () {
                    _controller.clear();
                    widget.onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}
