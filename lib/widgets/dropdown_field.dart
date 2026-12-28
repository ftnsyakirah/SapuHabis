import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Same look as LabeledField (label on top, hint text underneath),
/// but the user picks one option from a list instead of typing.
class DropdownField extends StatelessWidget {
  final String label;
  final String helper;
  final String hint;
  final List<String> options;
  final ValueChanged<String?> onChanged;
  final String? Function(String?)? validator;

  const DropdownField({
    super.key,
    required this.label,
    required this.helper,
    required this.options,
    required this.onChanged,
    this.hint = 'Select one',
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            hint: Text(
              hint,
              style: const TextStyle(color: AppColors.hint, fontSize: 14),
            ),
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textGrey,
            ),
            dropdownColor: Colors.white,
            borderRadius: BorderRadius.circular(14),
            style: const TextStyle(fontSize: 14, color: AppColors.dark),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validator,
            onChanged: onChanged,
            items: [
              for (final option in options)
                DropdownMenuItem<String>(
                  value: option,
                  child: Text(option, overflow: TextOverflow.ellipsis),
                ),
            ],
            decoration: InputDecoration(
              helperText: helper,
              helperMaxLines: 3,
              helperStyle: const TextStyle(
                fontSize: 11.5,
                height: 1.3,
                color: AppColors.textGrey,
              ),
              errorMaxLines: 3,
              errorStyle: const TextStyle(fontSize: 11.5, height: 1.3),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              enabledBorder: border(AppColors.border),
              focusedBorder: border(AppColors.green),
              errorBorder: border(Colors.red.shade400),
              focusedErrorBorder: border(Colors.red.shade400),
            ),
          ),
        ],
      ),
    );
  }
}
