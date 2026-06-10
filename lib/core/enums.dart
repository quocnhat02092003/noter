import 'package:flutter/material.dart';

/// The three life contexts that organize every task and note in Noter.
///
/// This is the product's core concept: separating work from personal life so
/// "after-hours" work can be deliberately contained.
enum TaskContext {
  personal,
  afterHours,
  company;

  String get label {
    switch (this) {
      case TaskContext.personal:
        return 'Cá nhân';
      case TaskContext.afterHours:
        return 'Ngoài giờ';
      case TaskContext.company:
        return 'Công ty';
    }
  }

  IconData get icon {
    switch (this) {
      case TaskContext.personal:
        return Icons.person_outline;
      case TaskContext.afterHours:
        return Icons.nightlight_outlined;
      case TaskContext.company:
        return Icons.business_center_outlined;
    }
  }

  /// Distinct accent color per context, used across chips, badges and borders.
  Color get color {
    switch (this) {
      case TaskContext.personal:
        return const Color(0xFF2E7D6B); // teal
      case TaskContext.afterHours:
        return const Color(0xFF6A4C93); // violet
      case TaskContext.company:
        return const Color(0xFF1565C0); // blue
    }
  }
}

enum TaskStatus {
  todo,
  inProgress,
  done;

  String get label {
    switch (this) {
      case TaskStatus.todo:
        return 'Cần làm';
      case TaskStatus.inProgress:
        return 'Đang làm';
      case TaskStatus.done:
        return 'Hoàn thành';
    }
  }

  bool get isDone => this == TaskStatus.done;
}

enum Priority {
  low,
  medium,
  high,
  urgent;

  String get label {
    switch (this) {
      case Priority.low:
        return 'Thấp';
      case Priority.medium:
        return 'Trung bình';
      case Priority.high:
        return 'Cao';
      case Priority.urgent:
        return 'Khẩn';
    }
  }

  Color get color {
    switch (this) {
      case Priority.low:
        return const Color(0xFF9E9E9E);
      case Priority.medium:
        return const Color(0xFF2E7D32);
      case Priority.high:
        return const Color(0xFFEF6C00);
      case Priority.urgent:
        return const Color(0xFFC62828);
    }
  }
}

enum NoteType {
  text,
  ink,
  mixed;

  String get label {
    switch (this) {
      case NoteType.text:
        return 'Ghi chú chữ';
      case NoteType.ink:
        return 'Vẽ tay';
      case NoteType.mixed:
        return 'Kết hợp';
    }
  }

  IconData get icon {
    switch (this) {
      case NoteType.text:
        return Icons.notes_outlined;
      case NoteType.ink:
        return Icons.draw_outlined;
      case NoteType.mixed:
        return Icons.dashboard_customize_outlined;
    }
  }
}
