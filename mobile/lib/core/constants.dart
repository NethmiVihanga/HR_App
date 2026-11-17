import 'package:flutter/material.dart';

import 'theme/app_colors.dart';
import 'theme/app_icons.dart';

/// Keep in sync with DEPARTMENTS in backend/src/validation/schemas.js.
abstract final class Departments {
  static const all = [
    'Software Engineering',
    'Mobile App Development',
    'Quality Assurance',
    'DevOps & Cloud',
    'UI/UX Design',
    'Data & AI',
    'Project Management',
    'Business Analysis',
    'IT Support',
    'Human Resources',
    'Finance & Admin',
    'Sales & Marketing',
    'Other',
  ];
}

abstract final class LeaveTypes {
  static const all = ['annual', 'casual', 'sick', 'unpaid'];

  static String label(String type) => switch (type) {
    'annual' => 'Annual',
    'casual' => 'Casual',
    'sick' => 'Sick',
    'unpaid' => 'Unpaid',
    _ => type,
  };

  static Color color(String type) => switch (type) {
    'annual' => AppColors.blue,
    'casual' => AppColors.green,
    'sick' => AppColors.magenta,
    _ => AppColors.orange,
  };

  static IconData icon(String type) => switch (type) {
    'annual' => AppIcons.annualLeave,
    'casual' => AppIcons.casualLeave,
    'sick' => AppIcons.sickLeave,
    _ => AppIcons.unpaidLeave,
  };
}

const weekdayLabels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
