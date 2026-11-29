//
//  CalendarGridView.swift
//  MygraFeatureCalendar
//
//  A month grid showing days with migraine severity indicators.
//

#if os(iOS)
import SwiftUI
import MygraCore
import MygraDesignSystem

struct CalendarGridView: View {
    let displayedMonth: Date
    @Binding var selectedDate: Date
    let migraines: [Migraine]
    /// Marks period days (Cycle Insights). Nil leaves the grid exactly as before.
    var isPeriodDay: ((Date) -> Bool)? = nil
    /// The height of one day. The folded iPhone Duo is wide and tall, so it uses a slightly
    /// shorter cell to leave the selected day's migraines more room under the month.
    var cellHeight: CGFloat = 44

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible()), count: 7)
    private let weekdaySymbols = Calendar.current.shortWeekdaySymbols

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(daysInMonth().enumerated()), id: \.offset) { _, date in
                    if let date {
                        DayCell(
                            date: date,
                            isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                            isToday: calendar.isDateInToday(date),
                            isPeriodDay: isPeriodDay?(date) ?? false,
                            migrainesForDay: MigraineStatistics.migraines(migraines, on: date, calendar: calendar),
                            height: cellHeight,
                            onTap: { selectedDate = date }
                        )
                    } else {
                        Color.clear.frame(height: cellHeight)
                    }
                }
            }
        }
    }

    /// The month's days padded to whole weeks; nil marks days of adjacent months.
    private func daysInMonth() -> [Date?] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth),
              let firstWeek = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.start) else {
            return []
        }
        var days: [Date?] = []
        var current = firstWeek.start
        for _ in 0..<42 {
            days.append(calendar.isDate(current, equalTo: displayedMonth, toGranularity: .month) ? current : nil)
            current = calendar.date(byAdding: .day, value: 1, to: current) ?? current
        }
        while days.count > 7 && days.suffix(7).allSatisfy({ $0 == nil }) {
            days.removeLast(7)
        }
        return days
    }
}

private struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let isPeriodDay: Bool
    let migrainesForDay: [Migraine]
    let height: CGFloat
    let onTap: () -> Void

    private let calendar = Calendar.current

    var body: some View {
        Button {
            Haptics.lightImpact()
            MygraMotion.withAnimation(.snappy) { onTap() }
        } label: {
            VStack(spacing: 4) {
                Text(calendar.component(.day, from: date), format: .number)
                    .font(height >= 56 ? .title3 : .body)
                    .fontWeight(isToday || isSelected ? .bold : .regular)
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? .white : (isToday ? .mygraBlueInk : .primary))

                if migrainesForDay.isEmpty {
                    Color.clear.frame(height: height >= 56 ? 8 : 6)
                } else {
                    HStack(spacing: 2) {
                        ForEach(migrainesForDay.prefix(3)) { migraine in
                            Circle()
                                .fill(migraine.severity.color)
                                .frame(width: height >= 56 ? 8 : 6, height: height >= 56 ? 8 : 6)
                        }
                        if migrainesForDay.count > 3 {
                            Text("+")
                                .font(.system(size: 8))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: Brand.Radius.chip, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(LinearGradient.mygraFill) : AnyShapeStyle(isPeriodDay ? Color.pink.opacity(0.18) : Color.clear))
            )
            .overlay(alignment: .topTrailing) {
                if isPeriodDay {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(isSelected ? .white : .pink)
                        .padding(4)
                        .accessibilityHidden(true)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: Brand.Radius.chip, style: .continuous)
                    .strokeBorder(isToday && !isSelected ? Color.mygraBlueInk : Color.clear, lineWidth: 1.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: Brand.Radius.chip, style: .continuous))
        }
        .buttonStyle(.plain)
        .hoverHighlight()
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var accessibilityLabel: String {
        let dateString = date.formatted(date: .abbreviated, time: .omitted)
        let base = migrainesForDay.isEmpty
            ? dateString
            : String(localized: "\(dateString), \(migrainesForDay.count) migraines")
        return isPeriodDay ? String(localized: "\(base), period day") : base
    }
}

#if DEBUG
#Preview("Calendar Grid") {
    CalendarGridView(displayedMonth: Date(), selectedDate: .constant(Date()), migraines: [Migraine.sample()], isPeriodDay: { Calendar.current.component(.day, from: $0) < 5 })
        .padding()
}
#endif
#endif
