import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/focus_session.dart';
import '../services/time_format.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/event_card.dart';
import '../widgets/item_detail_sheet.dart';
import '../widgets/page_container.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/task_tile.dart';

enum CalendarViewMode { month, week, day }

/// Standalone Internal Calendar with 3 switchable views:
/// - Month: full month grid + selected day summary
/// - Week: Google Calendar-style 7-day hourly time-block grid
/// - Day: full hour-by-hour (5 AM – 11 PM) timeline with Events, Tasks, Prayers, and Now line
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarViewMode _viewMode = CalendarViewMode.month;
  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  static const int _startHour = 5; // 5 AM
  static const int _endHour = 23; // 11 PM
  static const int _totalHours = _endHour - _startHour + 1;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  DateTime _startOfWeek(DateTime d) {
    final normalized = DateTime(d.year, d.month, d.day);
    return normalized.subtract(Duration(days: normalized.weekday - 1)); // Monday
  }

  bool get _isViewingToday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (_viewMode) {
      CalendarViewMode.month => _focusedMonth.year == today.year &&
          _focusedMonth.month == today.month &&
          _selectedDay == today,
      CalendarViewMode.week || CalendarViewMode.day => _selectedDay == today,
    };
  }

  void _navigate(int delta) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      switch (_viewMode) {
        case CalendarViewMode.month:
          _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
          _selectedDay = (_focusedMonth.year == today.year &&
                  _focusedMonth.month == today.month)
              ? today
              : _focusedMonth;
          break;
        case CalendarViewMode.week:
          _selectedDay = _selectedDay.add(Duration(days: 7 * delta));
          _focusedMonth = DateTime(_selectedDay.year, _selectedDay.month, 1);
          break;
        case CalendarViewMode.day:
          _selectedDay = _selectedDay.add(Duration(days: delta));
          _focusedMonth = DateTime(_selectedDay.year, _selectedDay.month, 1);
          break;
      }
    });
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _selectedDay = DateTime(now.year, now.month, now.day);
      _focusedMonth = DateTime(now.year, now.month, 1);
    });
  }

  String _headerTitle() {
    switch (_viewMode) {
      case CalendarViewMode.month:
        return DateFormat('MMMM yyyy').format(_focusedMonth);
      case CalendarViewMode.week:
        final start = _startOfWeek(_selectedDay);
        final end = start.add(const Duration(days: 6));
        if (start.month == end.month) {
          return '${DateFormat('MMM d').format(start)} – ${DateFormat('d, yyyy').format(end)}';
        }
        return '${DateFormat('MMM d').format(start)} – ${DateFormat('MMM d').format(end)}';
      case CalendarViewMode.day:
        return DateFormat('EEEE, MMM d').format(_selectedDay);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();

    final isWideDesktop = MediaQuery.of(context).size.width >= 900;

    return ArcPageScroll(
      maxWidth: (_viewMode == CalendarViewMode.week ||
              (_viewMode == CalendarViewMode.month && isWideDesktop))
          ? 1080
          : 820,
      children: [
        // Top Header + View Switcher (Month | Week | Day)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(_headerTitle(), style: theme.textTheme.headlineMedium),
                IconButton(
                  onPressed: () => _navigate(-1),
                  tooltip: 'Previous',
                  icon: const Icon(Icons.chevron_left_rounded),
                  visualDensity: VisualDensity.compact,
                ),
                if (!_isViewingToday)
                  TextButton(
                    onPressed: _goToday,
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: const Text('Today'),
                  ),
                IconButton(
                  onPressed: () => _navigate(1),
                  tooltip: 'Next',
                  icon: const Icon(Icons.chevron_right_rounded),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            // Month | Week | Day segmented switcher
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.colorScheme.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ViewTab(
                    label: 'Month',
                    selected: _viewMode == CalendarViewMode.month,
                    onTap: () => setState(() => _viewMode = CalendarViewMode.month),
                  ),
                  _ViewTab(
                    label: 'Week',
                    selected: _viewMode == CalendarViewMode.week,
                    onTap: () => setState(() => _viewMode = CalendarViewMode.week),
                  ),
                  _ViewTab(
                    label: 'Day',
                    selected: _viewMode == CalendarViewMode.day,
                    onTap: () => setState(() => _viewMode = CalendarViewMode.day),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          child: switch (_viewMode) {
            CalendarViewMode.month => _buildMonthView(context, state),
            CalendarViewMode.week => _buildWeekView(context, state),
            CalendarViewMode.day => _buildDayView(context, state),
          },
        ),
      ],
    );
  }

  bool _isPastEvent(DateTime day, int endTimeMinutes) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(day.year, day.month, day.day);
    if (d.isBefore(today)) return true;
    if (d.isAfter(today)) return false;
    return endTimeMinutes <= (now.hour * 60 + now.minute);
  }

  // ==================== 1. MONTH VIEW (Side-by-side on Desktop so Agenda is above the fold!) ====================

  Widget _buildMonthView(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    final isWideDesktop = MediaQuery.of(context).size.width >= 900;
    final dayEvents = state.eventsForDay(_selectedDay, applyFilter: false);
    final dayTasks = state
        .tasksForDay(_selectedDay, applyFilter: false)
        .where((t) => !t.isCompleted)
        .toList();
    final daySessions = state.focusSessionsForDay(_selectedDay);
    final prayers = state.prayerTimes;

    final monthCard = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ArcSectionCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              _buildMonthGrid(context, state),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('PRAYER SCHEDULE', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: prayers.entries.map((entry) {
              return Expanded(
                child: Column(
                  children: [
                    Text(
                      entry.key,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        ArcTimeFormat.fromHHmm(entry.value),
                        maxLines: 1,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );

    final agendaColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('EEEE, MMM d').format(_selectedDay),
                style: theme.textTheme.titleLarge,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => showQuickAddSheet(
                context,
                defaultDate: _selectedDay,
                startAsEvent: true,
              ),
              icon: const Icon(Icons.event_rounded, size: 15),
              label: const Text('Event', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                side: BorderSide(color: theme.colorScheme.outline),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => showQuickAddSheet(
                context,
                defaultDate: _selectedDay,
                startAsEvent: false,
              ),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Task', style: TextStyle(fontSize: 13)),
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.onSurface,
                foregroundColor: theme.colorScheme.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        Text('EVENTS (${dayEvents.length})', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        if (dayEvents.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              'No events scheduled. Tap "Event" to add a class, room, link, or PDF.',
              style: theme.textTheme.bodySmall,
            ),
          )
        else
          ArcSectionCard(
            child: Column(
              children: dayEvents.asMap().entries.map((e) {
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    EventCard(
                      event: e.value,
                      dimmed: _isPastEvent(_selectedDay, e.value.endTimeMinutes),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 18),

        Text('TASKS (${dayTasks.length})', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        if (dayTasks.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.all(14),
            child: Text('No tasks due on this day.', style: theme.textTheme.bodySmall),
          )
        else
          ArcSectionCard(
            child: Column(
              children: dayTasks.asMap().entries.map((e) {
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    TaskTile(
                      task: e.value,
                      emphasizeHighlight: e.value.isHighlight && !e.value.isCompleted,
                    ),
                  ],
                );
              }).toList(),
            ),
          ),

        if (daySessions.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('FOCUS LOGGED (${daySessions.length})', style: theme.textTheme.labelMedium),
          const SizedBox(height: 8),
          ArcSectionCard(
            child: Column(
              children: daySessions.asMap().entries.map((e) {
                final s = e.value;
                final mins = (s.durationSeconds / 60).round().clamp(1, 999);
                final timeStr = DateFormat('h:mm a').format(s.startedAt.toLocal());
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      child: Row(
                        children: [
                          const Icon(Icons.timer_rounded, size: 17, color: ArcColors.amber),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.title, style: theme.textTheme.bodyMedium),
                                Text('$timeStr • $mins min', style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                          if (s.energyTag != null)
                            Text(
                              switch (s.energyTag!) {
                                EnergyTag.energized => '⚡ Energized',
                                EnergyTag.neutral => '😌 Neutral',
                                EnergyTag.drained => '🔋 Drained',
                              },
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );

    if (isWideDesktop) {
      return Row(
        key: const ValueKey('month_view_desktop'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 380, child: monthCard),
          const SizedBox(width: 24),
          Expanded(child: agendaColumn),
        ],
      );
    }

    return Column(
      key: const ValueKey('month_view_mobile'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        monthCard,
        const SizedBox(height: 22),
        agendaColumn,
      ],
    );
  }

  // ==================== 2. GOOGLE-STYLE WEEKLY VIEW ====================

  Widget _buildWeekView(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    final weekStart = _startOfWeek(_selectedDay);
    final weekDays = List.generate(7, (i) => weekStart.add(Duration(days: i)));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const double hourHeight = 56.0;
    const double timeColWidth = 58.0;
    final double gridHeight = _totalHours * hourHeight;

    return ArcSectionCard(
      key: const ValueKey('week_view'),
      child: Column(
        children: [
          // Day column headers (Mon..Sun)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: theme.colorScheme.outline)),
            ),
            child: Row(
              children: [
                const SizedBox(width: timeColWidth),
                ...weekDays.map((day) {
                  final isToday = day == today;
                  final isSelected = day == _selectedDay;
                  return Expanded(
                    child: InkWell(
                      onTap: () => setState(() {
                        _selectedDay = day;
                        _viewMode = CalendarViewMode.day;
                      }),
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        children: [
                          Text(
                            DateFormat('EEE').format(day).toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isToday ? ArcColors.sky : theme.textTheme.bodySmall?.color,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isToday
                                  ? ArcColors.sky
                                  : isSelected
                                      ? theme.colorScheme.onSurface.withValues(alpha: 0.12)
                                      : Colors.transparent,
                            ),
                            child: Text(
                              '${day.day}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isToday ? Colors.white : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          // Scrollable 7-column hourly grid
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: MediaQuery.of(context).size.width < 700 ? 740 : 940,
              height: gridHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Time labels (5 AM .. 11 PM)
                  SizedBox(
                    width: timeColWidth,
                    child: Stack(
                      children: List.generate(_totalHours, (i) {
                        final hour = _startHour + i;
                        return Positioned(
                          top: i * hourHeight - 7,
                          left: 6,
                          right: 6,
                          child: Text(
                            ArcTimeFormat.hourLabel(hour),
                            textAlign: TextAlign.right,
                            style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                          ),
                        );
                      }),
                    ),
                  ),
                  // 7 Day Columns
                  ...weekDays.map((day) {
                    final events = state.eventsForDay(day, applyFilter: false);
                    final tasks = state.tasksForDay(day, applyFilter: false)
                        .where((t) => t.dueTimeMinutes != null)
                        .toList();
                    return Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(left: BorderSide(color: theme.colorScheme.outline)),
                        ),
                        child: Stack(
                          children: [
                            // Hour gridlines + 1-tap time-slot scheduling
                            ...List.generate(_totalHours, (i) {
                              final hour = _startHour + i;
                              return Positioned(
                                top: i * hourHeight,
                                left: 0,
                                right: 0,
                                height: hourHeight,
                                child: InkWell(
                                  onTap: () => showQuickAddSheet(
                                    context,
                                    defaultDate: day,
                                    defaultStartMinutes: hour * 60,
                                    startAsEvent: true,
                                  ),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: Divider(
                                      height: 1,
                                      color: theme.colorScheme.outline.withValues(alpha: 0.55),
                                    ),
                                  ),
                                ),
                              );
                            }),

                            // Subtle Prayer markers
                            ...state.prayerTimes.entries.map((p) {
                              final mins = ArcTimeFormat.parseHHmmToMinutes(p.value);
                              if (mins == null) return const SizedBox.shrink();
                              final top = ((mins - _startHour * 60) / 60.0) * hourHeight;
                              if (top < 0 || top > gridHeight) return const SizedBox.shrink();
                              return Positioned(
                                top: top,
                                left: 0,
                                right: 0,
                                child: Container(
                                  height: 1.5,
                                  color: ArcColors.emerald.withValues(alpha: 0.35),
                                ),
                              );
                            }),

                            // Scheduled Tasks
                            ...tasks.map((task) {
                              final top = ((task.dueTimeMinutes! - _startHour * 60) / 60.0) * hourHeight;
                              if (top < 0 || top > gridHeight - 20) return const SizedBox.shrink();
                              final color = state.projectColor(task.project);
                              return Positioned(
                                top: top,
                                left: 3,
                                right: 3,
                                child: InkWell(
                                  onTap: () => showTaskDetailSheet(context, task),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: color.withValues(alpha: 0.45)),
                                    ),
                                    child: Text(
                                      task.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),

                            // Calendar Events (scaled by duration!)
                            ...events.map((event) {
                              final top = ((event.startTimeMinutes - _startHour * 60) / 60.0) * hourHeight;
                              final durationHrs = ((event.endTimeMinutes - event.startTimeMinutes) / 60.0).clamp(0.5, 12.0);
                              final height = (durationHrs * hourHeight).clamp(32.0, gridHeight);
                              if (top < 0 || top > gridHeight) return const SizedBox.shrink();
                              final color = state.projectColor(event.project);
                              return Positioned(
                                top: top,
                                left: 3,
                                right: 3,
                                height: height,
                                child: InkWell(
                                  onTap: () => showEventDetailSheet(context, event),
                                  borderRadius: BorderRadius.circular(7),
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border(left: BorderSide(color: color, width: 3)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          event.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                        ),
                                        if (event.location.isNotEmpty && height >= 42)
                                          Text(
                                            event.location,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: theme.textTheme.bodySmall?.color,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 3. HOUR-BY-HOUR DAY VIEW ====================

  Widget _buildDayView(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    final dayEvents = state.eventsForDay(_selectedDay, applyFilter: false);
    final allDayTasks = state
        .tasksForDay(_selectedDay, applyFilter: false)
        .where((t) => !t.isCompleted)
        .toList();
    final timedTasks = allDayTasks.where((t) => t.dueTimeMinutes != null).toList();
    final untimedTasks = allDayTasks.where((t) => t.dueTimeMinutes == null).toList();
    final now = DateTime.now();
    final isToday = _selectedDay == DateTime(now.year, now.month, now.day);
    final nowMinutes = now.hour * 60 + now.minute;

    const double hourHeight = 68.0;
    const double timeColWidth = 66.0;
    final double gridHeight = _totalHours * hourHeight;

    return Column(
      key: const ValueKey('day_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Quick action row
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text('TIMELINE', style: theme.textTheme.labelMedium),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () => showQuickAddSheet(
                    context,
                    defaultDate: _selectedDay,
                    startAsEvent: true,
                  ),
                  icon: const Icon(Icons.event_rounded, size: 15),
                  label: const Text('Event', style: TextStyle(fontSize: 12.5)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurface,
                    side: BorderSide(color: theme.colorScheme.outline),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => showQuickAddSheet(
                    context,
                    defaultDate: _selectedDay,
                    startAsEvent: false,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 15),
                  label: const Text('Task', style: TextStyle(fontSize: 12.5)),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.onSurface,
                    foregroundColor: theme.colorScheme.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Unscheduled / All-day tasks strip if any
        if (untimedTasks.isNotEmpty) ...[
          ArcSectionCard(
            child: Column(
              children: untimedTasks.asMap().entries.map((e) {
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    TaskTile(task: e.value),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Full Hourly Timeline Card (5 AM -> 11 PM)
        ArcSectionCard(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: SizedBox(
            height: gridHeight,
            child: Stack(
              children: [
                // Hour rows (tap any slot to schedule at that exact hour)
                ...List.generate(_totalHours, (i) {
                  final hour = _startHour + i;
                  return Positioned(
                    top: i * hourHeight,
                    left: 0,
                    right: 0,
                    height: hourHeight,
                    child: InkWell(
                      onTap: () => showQuickAddSheet(
                        context,
                        defaultDate: _selectedDay,
                        defaultStartMinutes: hour * 60,
                        startAsEvent: true,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: timeColWidth,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Text(
                                ArcTimeFormat.hourLabel(hour),
                                textAlign: TextAlign.right,
                                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 7),
                              child: Divider(
                                height: 1,
                                color: theme.colorScheme.outline.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),

                // Prayer Time Markers (12-hour format!)
                ...state.prayerTimes.entries.map((entry) {
                  final mins = ArcTimeFormat.parseHHmmToMinutes(entry.value);
                  if (mins == null) return const SizedBox.shrink();
                  final top = ((mins - _startHour * 60) / 60.0) * hourHeight;
                  if (top < 0 || top > gridHeight - 16) return const SizedBox.shrink();
                  return Positioned(
                    top: top,
                    left: timeColWidth + 8,
                    right: 14,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: ArcColors.emerald.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${entry.key} • ${ArcTimeFormat.fromHHmm(entry.value)}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: ArcColors.emerald,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 1,
                            color: ArcColors.emerald.withValues(alpha: 0.30),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                // Scheduled Tasks at their exact hour
                ...timedTasks.map((task) {
                  final top = ((task.dueTimeMinutes! - _startHour * 60) / 60.0) * hourHeight + 6;
                  if (top < 0 || top > gridHeight - 28) return const SizedBox.shrink();
                  final color = state.projectColor(task.project);
                  return Positioned(
                    top: top,
                    left: timeColWidth + 8,
                    right: 14,
                    child: InkWell(
                      onTap: () => showTaskDetailSheet(context, task),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: color.withValues(alpha: 0.40)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              task.isCompleted
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 15,
                              color: color,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                task.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                                ),
                              ),
                            ),
                            Text(task.formattedTime ?? '', style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                  );
                }),

                // Calendar Events (full duration blocks!)
                ...dayEvents.map((event) {
                  final top = ((event.startTimeMinutes - _startHour * 60) / 60.0) * hourHeight + 6;
                  final durationHrs = ((event.endTimeMinutes - event.startTimeMinutes) / 60.0).clamp(0.65, 12.0);
                  final height = (durationHrs * hourHeight).clamp(48.0, gridHeight);
                  if (top < 0 || top > gridHeight) return const SizedBox.shrink();
                  final color = state.projectColor(event.project);
                  return Positioned(
                    top: top,
                    left: timeColWidth + 8,
                    right: 14,
                    height: height,
                    child: InkWell(
                      onTap: () => showEventDetailSheet(context, event),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(10),
                          border: Border(left: BorderSide(color: color, width: 4)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    event.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                Text(
                                  event.formattedTimeRange,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                            if (event.location.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.place_outlined,
                                      size: 12, color: ArcColors.teal),
                                  const SizedBox(width: 3),
                                  Text(
                                    event.location,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: ArcColors.teal,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),

                // Live "Now" indicator line
                if (isToday && nowMinutes >= _startHour * 60 && nowMinutes <= _endHour * 60 + 59)
                  Positioned(
                    top: ((nowMinutes - _startHour * 60) / 60.0) * hourHeight + 6,
                    left: timeColWidth - 4,
                    right: 8,
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: ArcColors.coral,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Container(height: 1.5, color: ArcColors.coral),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthGrid(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    final firstDay = _focusedMonth;
    final daysInMonth = DateUtils.getDaysInMonth(firstDay.year, firstDay.month);
    final leadingBlanks = firstDay.weekday - 1;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final scaledDayHeight = MediaQuery.textScalerOf(context).scale(14);
    final cellExtent = (scaledDayHeight + 24).clamp(40.0, 64.0);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        mainAxisExtent: cellExtent,
      ),
      itemCount: totalCells,
      itemBuilder: (context, index) {
        final dayNum = index - leadingBlanks + 1;
        if (dayNum < 1 || dayNum > daysInMonth) return const SizedBox.shrink();
        final date = DateTime(firstDay.year, firstDay.month, dayNum);
        final isSelected = date == _selectedDay;
        final isToday = date == today;
        final hasEvents = state.eventsForDay(date, applyFilter: false).isNotEmpty;
        final hasTasks = state.tasksForDay(date, applyFilter: false).isNotEmpty;
        final hasFocus = state.focusSessionsForDay(date).isNotEmpty;
        final hasJournal = state.hasJournalEntryOnDay(date);

        return InkWell(
          onTap: () => setState(() => _selectedDay = date),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.colorScheme.onSurface
                  : isToday
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: isToday && !isSelected
                  ? Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.3))
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$dayNum',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected || isToday ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? theme.colorScheme.surface : theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (hasEvents)
                      Container(
                        width: 4.5,
                        height: 4.5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.2),
                        decoration: BoxDecoration(
                          color: isSelected ? theme.colorScheme.surface : ArcColors.sky,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (hasTasks)
                      Container(
                        width: 4.5,
                        height: 4.5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.2),
                        decoration: BoxDecoration(
                          color: isSelected ? theme.colorScheme.surface : ArcColors.emerald,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (hasFocus)
                      Container(
                        width: 4.5,
                        height: 4.5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.2),
                        decoration: BoxDecoration(
                          color: isSelected ? theme.colorScheme.surface : ArcColors.amber,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (hasJournal)
                      Container(
                        width: 4.5,
                        height: 4.5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.2),
                        decoration: BoxDecoration(
                          color: isSelected ? theme.colorScheme.surface : ArcColors.violet,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ViewTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ViewTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.onSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? theme.colorScheme.surface : theme.textTheme.bodySmall?.color,
          ),
        ),
      ),
    );
  }
}
