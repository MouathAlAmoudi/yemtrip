import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import 'app_icon.dart';

/// Figma "حقل إدخال": 315x49 white field, #E8E8E8 stroke, radius 14.8,
/// with the grey label sitting on the top border.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.isPassword = false,
    this.keyboardType,
    this.textDirection,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final bool isPassword;
  final TextInputType? keyboardType;
  final TextDirection? textDirection;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscure = widget.isPassword;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 49,
      child: TextFormField(
        controller: widget.controller,
        initialValue: widget.controller == null ? widget.initialValue : null,
        obscureText: _obscure,
        obscuringCharacter: '●',
        keyboardType: widget.keyboardType,
        textDirection: widget.textDirection,
        textAlign: TextAlign.start,
        style: _obscure ? context.text.fieldValue.copyWith(letterSpacing: 2.5) : context.text.fieldValue,
        cursorColor: context.palette.primary,
        decoration: InputDecoration(
          labelText: widget.label,
          suffixIcon: widget.isPassword
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: IconButton(
                    icon: _obscure
                        ? AppIcon(AppIcons.eyeSlash, color: context.palette.ink)
                        : Icon(Icons.visibility_outlined, color: context.palette.ink, size: 24),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
