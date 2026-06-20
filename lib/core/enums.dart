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

/// How often a task regenerates itself after being completed.
enum Recurrence {
  none,
  daily,
  weekly,
  monthly;

  String get label {
    switch (this) {
      case Recurrence.none:
        return 'Không lặp';
      case Recurrence.daily:
        return 'Hằng ngày';
      case Recurrence.weekly:
        return 'Hằng tuần';
      case Recurrence.monthly:
        return 'Hằng tháng';
    }
  }

  IconData get icon {
    switch (this) {
      case Recurrence.none:
        return Icons.block_rounded;
      case Recurrence.daily:
        return Icons.today_rounded;
      case Recurrence.weekly:
        return Icons.view_week_rounded;
      case Recurrence.monthly:
        return Icons.calendar_month_rounded;
    }
  }

  /// Next due date after [from], or null for [Recurrence.none].
  DateTime? next(DateTime from) {
    switch (this) {
      case Recurrence.none:
        return null;
      case Recurrence.daily:
        return DateTime(from.year, from.month, from.day + 1, from.hour, from.minute);
      case Recurrence.weekly:
        return DateTime(from.year, from.month, from.day + 7, from.hour, from.minute);
      case Recurrence.monthly:
        return DateTime(from.year, from.month + 1, from.day, from.hour, from.minute);
    }
  }
}

/// Background ruling drawn behind ink on the handwriting canvas.
enum PaperStyle {
  plain,
  grid,
  lined,
  dotted;

  String get label {
    switch (this) {
      case PaperStyle.plain:
        return 'Trắng';
      case PaperStyle.grid:
        return 'Caro';
      case PaperStyle.lined:
        return 'Kẻ dòng';
      case PaperStyle.dotted:
        return 'Chấm bi';
    }
  }

  IconData get icon {
    switch (this) {
      case PaperStyle.plain:
        return Icons.crop_portrait_rounded;
      case PaperStyle.grid:
        return Icons.grid_4x4_rounded;
      case PaperStyle.lined:
        return Icons.notes_rounded;
      case PaperStyle.dotted:
        return Icons.more_horiz_rounded;
    }
  }
}

/// Writing instrument for an ink stroke. Drives rendering (opacity/blend) and
/// the perfect_freehand options used to build the outline.
enum InkTool {
  pen,
  highlighter,
  pencil;

  String get label {
    switch (this) {
      case InkTool.pen:
        return 'Bút mực';
      case InkTool.highlighter:
        return 'Dạ quang';
      case InkTool.pencil:
        return 'Bút chì';
    }
  }

  IconData get icon {
    switch (this) {
      case InkTool.pen:
        return Icons.edit_rounded;
      case InkTool.highlighter:
        return Icons.brush_rounded;
      case InkTool.pencil:
        return Icons.create_outlined;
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
