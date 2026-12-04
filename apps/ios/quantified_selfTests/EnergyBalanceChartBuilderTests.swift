import Foundation
import Testing
@testable import Quant

struct EnergyBalanceChartBuilderTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.firstWeekday = 2
        return calendar
    }

    @Test("Year chart averages evaluable balances by calendar week")
    func yearChartUsesWeeklyAverages() {
        let points = EnergyBalanceChartBuilder.makePoints(
            balances: [
                balance(on: date(2026, 11, 2), kilocalories: -500),
                balance(
                    on: date(2026, 11, 4),
                    kilocalories: 300,
                    completeness: .provisionalIntake
                ),
                balance(
                    on: date(2026, 11, 5),
                    kilocalories: 0,
                    completeness: .missingIntake
                ),
                balance(
                    on: date(2026, 11, 9),
                    kilocalories: -200,
                    isCurrentDay: true
                ),
            ],
            range: .year,
            dailyAdjustmentKilocalories: 100,
            currentDayForecastKilocalories: -100,
            calendar: calendar
        )

        #expect(points == [
            EnergyBalanceChartPoint(
                date: date(2026, 11, 2),
                averageKilocalories: -50,
                includedDayCount: 2,
                isProvisional: true
            ),
            EnergyBalanceChartPoint(
                date: date(2026, 11, 9),
                averageKilocalories: -100,
                includedDayCount: 1,
                isProvisional: true
            ),
        ])
    }

    @Test("Shorter ranges retain daily chart values")
    func shorterRangesStayDaily() {
        let points = EnergyBalanceChartBuilder.makePoints(
            balances: [
                balance(on: date(2026, 11, 2), kilocalories: -500),
                balance(on: date(2026, 11, 4), kilocalories: 300),
            ],
            range: .threeMonths,
            dailyAdjustmentKilocalories: nil,
            currentDayForecastKilocalories: nil,
            calendar: calendar
        )

        #expect(points.map(\.date) == [date(2026, 11, 2), date(2026, 11, 4)])
        #expect(points.map(\.averageKilocalories) == [-500, 300])
        #expect(points.allSatisfy { $0.includedDayCount == 1 })
        #expect(points.allSatisfy { !$0.isProvisional })
    }

    private func balance(
        on date: Date,
        kilocalories: Double,
        completeness: EnergyBalanceCompleteness = .complete,
        isCurrentDay: Bool = false
    ) -> DailyEnergyBalance {
        DailyEnergyBalance(
            date: date,
            intakeKilocalories: 2_000 + kilocalories,
            activeKilocalories: 400,
            restingKilocalories: 1_600,
            completeness: completeness,
            isCurrentDay: isCurrentDay
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
}
