import 'package:flutter/material.dart';

/// User-customizable Project / Area tag (e.g. Personal, Study, Work, Home, Social, Deen, + user-created).
class ProjectTag {
  final String id;
  final String name;
  final int colorValue;

  const ProjectTag({
    required this.id,
    required this.name,
    required this.colorValue,
  });

  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorValue': colorValue,
      };

  factory ProjectTag.fromJson(Map<String, dynamic> json) => ProjectTag(
        id: json['id'] as String,
        name: json['name'] as String,
        colorValue: json['colorValue'] as int? ?? 0xFFF59E0B,
      );

  static const List<ProjectTag> defaults = [
    ProjectTag(id: 'personal', name: 'Personal', colorValue: 0xFFF59E0B),
    ProjectTag(id: 'study', name: 'Study', colorValue: 0xFF0EA5E9),
    ProjectTag(id: 'work', name: 'Work', colorValue: 0xFF8B5CF6),
    ProjectTag(id: 'home', name: 'Home', colorValue: 0xFF14B8A6),
    ProjectTag(id: 'social', name: 'Social', colorValue: 0xFFF43F5E),
    ProjectTag(id: 'deen', name: 'Deen', colorValue: 0xFF10B981),
  ];

  static const List<int> paletteChoices = [
    0xFF10B981, // Emerald
    0xFF0EA5E9, // Sky
    0xFFF59E0B, // Amber
    0xFF8B5CF6, // Violet
    0xFFF43F5E, // Coral
    0xFF14B8A6, // Teal
    0xFFEC4899, // Pink
    0xFF6366F1, // Indigo
  ];
}
