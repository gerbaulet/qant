import Foundation

struct EnergyBalanceChartPoint: Identifiable, Sendable, Equatable {
    let date: Date
    let averageKilocalories: Double
    let includedDayCount: Int
    let isProvisional: Bool

    var id: Date { date }
}

enum EnergyBalanceChartBuilder {
    private struct DailyValue {
        let balance: DailyEnergyBalance
        let kilocalories: Double
    }

    static func makePoints(
        balances: [DailyEnergyBalance],
        range: NutritionTrendRange,
        dailyAdjustmentKilocalories: Double?,
        currentDayForecastKilocalories: Double?,
        calendar: Calendar
    ) -> [EnergyBalanceChartPoint] {
        let values = balances.compactMap { balance -> DailyValue? in
            guard balance.canDescribeBalance,
                  let kilocalories = PersonalEnergyBalanceCalculator.balanceKilocalories(
                    for: balance,
                    dailyAdjustmentKilocalories: dailyAdjustmentKilocalories,
                    currentDayForecastKilocalories: currentDayForecastKilocalories
                  ) else {
                return nil
            }
            return DailyValue(balance: balance, kilocalories: kilocalories)
        }

        guard range == .year else {
            return values.map { value in
                EnergyBalanceChartPoint(
                    date: value.balance.date,
                    averageKilocalories: value.kilocalories,
                    includedDayCount: 1,
                    isProvisional: isProvisional(value.balance)
                )
            }
        }

        let valuesByWeek = Dictionary(grouping: values) { value in
            calendar.dateInterval(of: .weekOfYear, for: value.balance.date)?.start
                ?? calendar.startOfDay(for: value.balance.date)
        }
        return valuesByWeek.map { week, values in
            EnergyBalanceChartPoint(
                date: week,
                averageKilocalories: values.map(\.kilocalories).reduce(0, +)
                    / Double(values.count),
                includedDayCount: values.count,
                isProvisional: values.contains { isProvisional($0.balance) }
            )
        }
        .sorted { $0.date < $1.date }
    }

    private static func isProvisional(_ balance: DailyEnergyBalance) -> Bool {
        balance.isCurrentDay || balance.completeness != .complete
    }
}
