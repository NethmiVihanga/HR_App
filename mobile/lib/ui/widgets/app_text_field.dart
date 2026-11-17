import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';

/// Labelled, filled text field used across the auth forms.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.icon,
    this.controller,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.validator,
    this.obscureText = false,
    this.suffix,
    this.autofillHints,
    this.onChanged,
    this.onFieldSubmitted,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.optional = false,
    this.hint,
  });

  final String label;

  /// Grey placeholder shown inside the empty box.
  final String? hint;
  final IconData icon;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final FormFieldValidator<String>? validator;
  final bool obscureText;
  final Widget? suffix;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label, optional: optional),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          validator: validator,
          obscureText: obscureText,
          autofillHints: autofillHints,
          onChanged: onChanged,
          onFieldSubmitted: onFieldSubmitted,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          style: theme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          cursorColor: AppColors.blue,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 21),
            suffixIcon: suffix,
          ),
        ),
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: AppColors.ink,
      fontWeight: FontWeight.w600,
    );
    return Text.rich(
      TextSpan(
        text: text,
        style: style,
        children: [
          if (optional)
            TextSpan(
              text: '  (optional)',
              style: style?.copyWith(
                color: AppColors.muted,
                fontWeight: FontWeight.w400,
              ),
            ),
        ],
      ),
    );
  }
}

/// Password field with a show / hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.textInputAction = TextInputAction.done,
    this.autofillHints = const [AutofillHints.password],
    this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextInputAction textInputAction;
  final Iterable<String> autofillHints;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: widget.label,
      hint: widget.hint,
      icon: AppIcons.lock,
      controller: widget.controller,
      obscureText: _obscure,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onFieldSubmitted,
      textInputAction: widget.textInputAction,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: widget.autofillHints,
      suffix: IconButton(
        tooltip: _obscure ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _obscure = !_obscure),
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (child, a) =>
              ScaleTransition(scale: a, child: child),
          child: Icon(
            _obscure ? AppIcons.hide : AppIcons.show,
            key: ValueKey(_obscure),
            size: 21,
          ),
        ),
      ),
    );
  }
}

/// Four-segment strength bar that walks through the logo colours.
class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.strength});

  /// 0 (empty) to 4 (strong).
  final int strength;

  static const _colors = [
    AppColors.magenta,
    AppColors.orange,
    AppColors.amber,
    AppColors.green,
  ];
  // Darker variants keep the label readable on white.
  static const _textColors = [
    AppColors.magenta,
    AppColors.orange,
    AppColors.amberDark,
    AppColors.greenDark,
  ];
  static const _labels = ['Weak', 'Fair', 'Good', 'Strong'];

  @override
  Widget build(BuildContext context) {
    final color = strength == 0 ? AppColors.line : _colors[strength - 1];
    final textColor = strength == 0
        ? AppColors.muted
        : _textColors[strength - 1];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  height: 5,
                  decoration: BoxDecoration(
                    color: i < strength ? color : AppColors.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (i < 3) const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            strength == 0
                ? '8+ characters with letters and numbers'
                : 'Password strength: ${_labels[strength - 1]}',
            key: ValueKey(strength),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
