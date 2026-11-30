import 'package:flutter/material.dart';

import '../../../domain/domain.dart';

/// Categories for organizing built-in spreadsheet templates.
enum TemplateCategory {
  all('All Templates'),
  finance('Finance & Accounting'),
  business('Business & Sales'),
  operations('Operations & Tracking'),
  personal('Personal & Planning');

  final String label;
  const TemplateCategory(this.label);
}

/// Metadata and factory specification for a built-in spreadsheet template.
class SpreadsheetTemplate {
  final String id;
  final String title;
  final TemplateCategory category;
  final String description;
  final IconData icon;
  final Color accentColor;
  final Workbook Function() factory;

  const SpreadsheetTemplate({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.factory,
  });

  Workbook createWorkbook() => factory();
}
