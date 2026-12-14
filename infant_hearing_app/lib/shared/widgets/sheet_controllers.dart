import 'package:flutter/widgets.dart';

/// Owns the controllers of a bottom sheet or dialog that is built inline
/// (`showModalBottomSheet(builder: …)`) and disposes them only when the sheet
/// has really left the screen.
///
/// The Future of `showModalBottomSheet` / `showDialog` completes as soon as
/// the sheet is popped, while it is still sliding out. Its text fields
/// rebuild during that animation (the keyboard closes, focus moves), so
/// disposing their controllers right after the `await` throws "A
/// TextEditingController was used after being disposed". Wrap the sheet in
/// this widget instead, and read the controllers' text right after the
/// `await`, before awaiting anything else.
class SheetControllers extends StatefulWidget {
  final List<ChangeNotifier> controllers;
  final Widget child;

  const SheetControllers({super.key, required this.controllers, required this.child});

  @override
  State<SheetControllers> createState() => _SheetControllersState();
}

class _SheetControllersState extends State<SheetControllers> {
  @override
  void dispose() {
    for (final c in widget.controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
