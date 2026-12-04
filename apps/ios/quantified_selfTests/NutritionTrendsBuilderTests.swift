import Foundation
import Testing
@testable import Quant

@MainActor
struct NutritionTrendsBuilderTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "de_DE")
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }

    @Test("Trend points include provisional meals and combine each local day")
    func dailyPointsIncludeProvisionalValues() {
        let first = meal(at: date(2026, 8, 5, 8), state: .confirmed, energy: 500, protein: 25)
        let second = meal(at: date(2026, 8, 5, 19), state: .confirmed, energy: 700, protein: 35)
        let provisional = meal(at: date(2026, 8, 6, 12), state: .needsClarification, energy: 900, protein: 50)

        let snapshot = NutritionTrendsBuilder.makeSnapshot(
            for: date(2026, 8, 23, 12),
            range: .month,
            nutrient: .energy,
            meals: [first, second, provisional],
            goals: [],
            calendar: calendar
        )

        #expect(snapshot.points.count == 2)
        #expect(snapshot.points.first?.value == 1_200)
        #expect(snapshot.points.last?.value == 900)
        #expect(snapshot.points.last?.isProvisional == true)
    }

    @Test("Period trends use validated call calories when persisted nutrients are missing")
    func periodTrendCallMetadataFallback() {
        let revision = MealAnalysisRevision(
            modelIdentifier: "test/model",
            providerMetadata: InitialAnalysisRunMetadata.encodeCalls([
                AnalysisCallSummary(
                    callNumber: 1,
                    sampleNumber: nil,
                    attemptNumber: 1,
                    status: .succeeded,
                    modelIdentifier: "test/model",
                    providerIdentifier: "Test",
                    energyKilocalories: 483,
                    errorMessage: nil
                ),
            ]),
            trigger: .initial,
            status: .confirmed,
            mealName: "Testmahlzeit",
            confidence: .medium
        )
        let meal = Meal(
            timestamp: date(2026, 8, 22, 12),
            analysisState: .confirmed,
            activeRevisionID: revision.id,
            analysisRevisions: [revision]
        )

        let snapshot = NutritionTrendsBuilder.makeSnapshot(
            for: date(2026, 8, 23, 12),
            range: .week,
            nutrient: .energy,
            meals: [meal],
            goals: [],
            calendar: calendar
        )

        #expect(snapshot.points.count == 1)
        #expect(snapshot.points.first?.date == date(2026, 8, 22))
        #expect(snapshot.points.first?.value == 483)
        #expect(snapshot.periodComparison.current.trackedDayCount == 1)
        #expect(snapshot.periodComparison.current.average(for: .energy) == 483)
    }

    @Test("Month, three months, and year use rolling calendar-day windows")
    func rollingRangeIntervals() {
        let reference = date(2026, 8, 23, 12)

        let month = snapshot(for: reference, range: .month)
        #expect(month.interval.start == date(2026, 7, 25))
        #expect(month.interval.end == date(2026, 8, 24))

        let threeMonths = snapshot(for: reference, range: .threeMonths)
        #expect(threeMonths.interval.start == date(2026, 5, 26))
        #expect(threeMonths.interval.end == date(2026, 8, 24))

        let year = snapshot(for: reference, range: .year)
        #expect(year.interval.start == date(2025, 8, 24))
        #expect(year.interval.end == date(2026, 8, 24))
    }

    @Test("Period comparison uses completed days and excludes today")
    func completedDayPeriodComparison() {
        let currentOne = meal(at: date(2026, 8, 18, 12), state: .confirmed, energy: 2_000, protein: 100)
        let today = meal(at: date(2026, 8, 23, 12), state: .confirmed, energy: 2_200, protein: 120)
        let previousIncluded = meal(at: date(2026, 8, 12, 12), state: .confirmed, energy: 1_800, protein: 90)
        let beforePrevious = meal(at: date(2026, 8, 8, 12), state: .confirmed, energy: 5_000, protein: 200)

        let comparison = NutritionTrendsBuilder.makeSnapshot(
            for: date(2026, 8, 23, 12),
            range: .week,
            nutrient: .energy,
            meals: [currentOne, today, previousIncluded, beforePrevious],
            goals: [],
            calendar: calendar
        ).periodComparison

        #expect(comparison.current.interval.start == date(2026, 8, 16))
        #expect(comparison.current.interval.end == date(2026, 8, 23))
        #expect(comparison.previous.interval.start == date(2026, 8, 9))
        #expect(comparison.previous.interval.end == date(2026, 8, 16))
        #expect(comparison.current.calendarDayCount == 7)
        #expect(comparison.previous.calendarDayCount == 7)
        #expect(comparison.current.trackedDayCount == 1)
        #expect(comparison.previous.trackedDayCount == 1)
        #expect(comparison.current.average(for: .energy) == 2_000)
        #expect(comparison.previous.average(for: .energy) == 1_800)
        #expect(abs((comparison.percentChange(for: .energy) ?? 0) - 11.1111) < 0.001)
    }

    @Test("Day comparison compares yesterday with the day before")
    func completedDayComparison() {
        let yesterday = meal(at: date(2026, 8, 22, 12), state: .confirmed, energy: 2_000, protein: 100)
        let today = meal(at: date(2026, 8, 23, 12), state: .confirmed, energy: 4_000, protein: 200)

        let comparison = NutritionTrendsBuilder.makeSnapshot(
            for: date(2026, 8, 23, 12),
            range: .day,
            nutrient: .energy,
            meals: [yesterday, today],
            goals: [],
            calendar: calendar
        ).periodComparison

        #expect(comparison.current.interval.start == date(2026, 8, 22))
        #expect(comparison.current.interval.end == date(2026, 8, 23))
        #expect(comparison.current.average(for: .energy) == 2_000)
    }

    @Test("Unlogged days are coverage gaps rather than zero-calorie days")
    func missingDaysDoNotDiluteAverage() {
        let tracked = meal(at: date(2026, 8, 10, 12), state: .confirmed, energy: 2_000, protein: 100)
        let goal = NutritionGoalPeriod(
            validFrom: date(2026, 1, 1),
            nutrientIdentifier: .energy,
            targetValue: 2_200,
            unit: .kilocalorie
        )

        let current = NutritionTrendsBuilder.makeSnapshot(
            for: date(2026, 8, 23, 12),
            range: .month,
            nutrient: .energy,
            meals: [tracked],
            goals: [goal],
            calendar: calendar
        ).periodComparison.current

        #expect(current.trackedDayCount == 1)
        #expect(current.calendarDayCount == 30)
        #expect(current.average(for: .energy) == 2_000)
        #expect(current.daysAtOrBelowEnergyTarget == 1)
    }

    private func snapshot(
        for reference: Date,
        range: NutritionTrendRange
    ) -> NutritionTrendsSnapshot {
        NutritionTrendsBuilder.makeSnapshot(
            for: reference,
            range: range,
            nutrient: .energy,
            meals: [],
            goals: [],
            calendar: calendar
        )
    }

    @Test("Daily trend accumulates meals at their local time")
    func dailyCumulativeTrend() {
        let breakfast = meal(at: date(2026, 8, 23, 8, 30), state: .confirmed, energy: 500, protein: 25)
        let lunch = meal(at: date(2026, 8, 23, 12, 15), state: .confirmed, energy: 700, protein: 35)

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 23, 14),
            nutrient: .energy,
            meals: [breakfast, lunch],
            calendar: calendar
        )

        #expect(trend.hasActualData)
        #expect(trend.actualPoints.map(\.hour) == [0, 8.5, 12.25, 14])
        #expect(trend.actualPoints.map(\.value) == [0, 500, 1_200, 1_200])
    }

    @Test("Daily trend uses validated call calories when persisted nutrients are missing")
    func dailyTrendCallMetadataFallback() {
        let revision = MealAnalysisRevision(
            modelIdentifier: "test/model",
            providerMetadata: InitialAnalysisRunMetadata.encodeCalls([
                AnalysisCallSummary(
                    callNumber: 1,
                    sampleNumber: nil,
                    attemptNumber: 1,
                    status: .succeeded,
                    modelIdentifier: "test/model",
                    providerIdentifier: "Test",
                    energyKilocalories: 483,
                    errorMessage: nil
                ),
            ]),
            trigger: .correction,
            status: .confirmed,
            mealName: "Kuchenstücke mit Schlagsahne",
            confidence: .medium
        )
        let meal = Meal(
            timestamp: date(2026, 8, 23, 12),
            analysisState: .confirmed,
            activeRevisionID: revision.id,
            analysisRevisions: [revision]
        )

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 23, 14),
            nutrient: .energy,
            meals: [meal],
            calendar: calendar
        )

        #expect(trend.actualPoints.map(\.value) == [0, 483, 483])
    }

    @Test("Cumulative chart point identities are stable and unique")
    func cumulativePointIdentitiesAreStable() {
        let meals = [
            meal(at: date(2026, 8, 23, 8, 30), state: .confirmed, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 12, 15), state: .confirmed, energy: 700, protein: 35),
        ]
        let first = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 23, 14),
            nutrient: .energy,
            meals: meals,
            calendar: calendar
        )
        let second = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 23, 14),
            nutrient: .energy,
            meals: meals,
            calendar: calendar
        )

        #expect(first.actualPoints.map(\.id) == second.actualPoints.map(\.id))
        #expect(Set(first.actualPoints.map(\.id)).count == first.actualPoints.count)

        let midnightWithoutMeals = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24),
            nutrient: .energy,
            meals: [],
            calendar: calendar
        )
        #expect(Set(midnightWithoutMeals.actualPoints.map(\.id)).count == midnightWithoutMeals.actualPoints.count)
    }

    @Test("Daily average weights each recorded day equally and ignores missing days")
    func dailyAverageUsesRecordedDays() {
        let firstBreakfast = meal(at: date(2026, 8, 20, 8), state: .confirmed, energy: 600, protein: 30)
        let firstDinner = meal(at: date(2026, 8, 20, 18), state: .confirmed, energy: 400, protein: 20)
        let secondLunch = meal(at: date(2026, 8, 22, 10), state: .confirmed, energy: 300, protein: 15)

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 23, 14),
            nutrient: .energy,
            meals: [firstBreakfast, firstDinner, secondLunch],
            calendar: calendar
        )

        #expect(trend.averageDayCount == 2)
        #expect(trend.averagePoints.map(\.hour) == [0, 8, 10, 18, 24])
        #expect(trend.averagePoints.map(\.value) == [0, 300, 450, 650, 650])
    }

    @Test("Daily average gives the selected weekday double weight")
    func dailyAverageWeightsSelectedWeekday() {
        let today = date(2026, 8, 24, 14)
        let priorMonday = meal(
            at: date(2026, 8, 17, 8),
            state: .confirmed,
            energy: 600,
            protein: 30
        )
        let sunday = meal(
            at: date(2026, 8, 23, 10),
            state: .confirmed,
            energy: 300,
            protein: 15
        )
        let saturday = meal(
            at: date(2026, 8, 22, 18),
            state: .confirmed,
            energy: 300,
            protein: 15
        )

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: today,
            nutrient: .energy,
            meals: [priorMonday, sunday, saturday],
            calendar: calendar
        )

        #expect(trend.averageDayCount == 3)
        #expect(trend.averagePoints.map(\.hour) == [0, 8, 10, 18, 24])
        #expect(trend.averagePoints.map(\.value) == [0, 300, 375, 450, 450])
    }

    @Test("Daily average includes only the latest 90 recorded days")
    func dailyAverageLimitsRecordedDays() {
        let reference = date(2026, 8, 23, 14)
        let meals = (1...91).map { offset in
            let timestamp = calendar.date(byAdding: .day, value: -offset, to: reference)!
            return meal(
                at: timestamp,
                state: .confirmed,
                energy: offset == 91 ? 9_000 : 1,
                protein: 1
            )
        }

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: reference,
            nutrient: .energy,
            meals: meals,
            calendar: calendar
        )

        #expect(trend.averageDayCount == 90)
        #expect(abs((trend.averagePoints.last?.value ?? 0) - 1) < 0.000_001)
    }

    @Test("Forecast adds the weekday-weighted historical remainder to today's actual value")
    func forecastUsesWeightedHistoricalRemainder() {
        let today = date(2026, 8, 24, 14)
        let currentBreakfast = meal(at: date(2026, 8, 24, 8), state: .confirmed, energy: 500, protein: 25)
        let priorMondayDinner = meal(at: date(2026, 8, 17, 18), state: .confirmed, energy: 600, protein: 30)
        let sundayDinner = meal(at: date(2026, 8, 23, 18), state: .confirmed, energy: 300, protein: 15)
        let saturdayDinner = meal(at: date(2026, 8, 22, 18), state: .confirmed, energy: 300, protein: 15)

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: today,
            nutrient: .energy,
            meals: [currentBreakfast, priorMondayDinner, sundayDinner, saturdayDinner],
            calendar: calendar
        )

        #expect(trend.forecastDayCount == 3)
        #expect(trend.forecastPoints.map(\.hour) == [14, 18, 24])
        #expect(trend.forecastPoints.map(\.value) == [500, 950, 950])
    }

    @Test("Meal-aware forecast does not count an early dinner twice")
    func mealAwareForecastMatchesEarlyDinner() {
        let history = historicalMainMeals()
        let today = [
            meal(at: date(2026, 8, 24, 8), state: .confirmed, energy: 450, protein: 22),
            meal(at: date(2026, 8, 24, 13), state: .confirmed, energy: 600, protein: 30),
            meal(at: date(2026, 8, 24, 17), state: .confirmed, energy: 780, protein: 39),
        ]

        let legacy = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 18),
            nutrient: .energy,
            meals: history + today,
            calendar: calendar
        )
        let mealAware = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 18),
            nutrient: .energy,
            meals: history + today,
            calendar: calendar,
            forecastStrategy: .mealAware
        )

        #expect((legacy.forecastPoints.last?.value ?? 0) > 2_500)
        #expect(mealAware.forecastPoints.last?.value == 1_830)
    }

    @Test("Meal-aware forecast keeps an overdue dinner in the projection")
    func mealAwareForecastRetainsLateDinner() {
        let history = historicalMainMeals()
        let today = [
            meal(at: date(2026, 8, 24, 8), state: .confirmed, energy: 450, protein: 22),
            meal(at: date(2026, 8, 24, 13), state: .confirmed, energy: 600, protein: 30),
        ]

        let legacy = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 21),
            nutrient: .energy,
            meals: history + today,
            calendar: calendar
        )
        let mealAware = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 21),
            nutrient: .energy,
            meals: history + today,
            calendar: calendar,
            forecastStrategy: .mealAware
        )

        #expect(legacy.forecastPoints.last?.value == 1_050)
        #expect((mealAware.forecastPoints.last?.value ?? 0) > 1_250)
        #expect(mealAware.forecastPoints.dropFirst().contains { $0.hour > 21 && $0.value > 1_050 })
    }

    @Test("Meal-aware forecast does not mistake a small snack for dinner")
    func mealAwareForecastKeepsDinnerAfterSnack() {
        let history = historicalMainMeals()
        let today = [
            meal(at: date(2026, 8, 24, 8), state: .confirmed, energy: 450, protein: 22),
            meal(at: date(2026, 8, 24, 13), state: .confirmed, energy: 600, protein: 30),
            meal(at: date(2026, 8, 24, 17), state: .confirmed, energy: 120, protein: 4),
        ]

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 18),
            nutrient: .energy,
            meals: history + today,
            calendar: calendar,
            forecastStrategy: .mealAware
        )

        #expect((trend.forecastPoints.last?.value ?? 0) > 1_650)
    }

    @Test("Forecast is available before the first meal and never falls below actual intake")
    func forecastBeforeFirstMealAndActualFloor() {
        let previousMeals = [
            meal(at: date(2026, 8, 21, 8), state: .confirmed, energy: 400, protein: 20),
            meal(at: date(2026, 8, 22, 9), state: .confirmed, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 10), state: .confirmed, energy: 600, protein: 30),
        ]

        let morning = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 7),
            nutrient: .energy,
            meals: previousMeals,
            calendar: calendar
        )
        #expect(morning.actualPoints.map(\.value) == [0, 0])
        #expect(morning.forecastPoints.first?.value == 0)
        #expect(morning.forecastPoints.last?.value == 500)

        let largeLunch = meal(at: date(2026, 8, 24, 12), state: .confirmed, energy: 2_000, protein: 100)
        let evening = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 20),
            nutrient: .energy,
            meals: previousMeals + [largeLunch],
            calendar: calendar
        )
        #expect(evening.forecastPoints.last?.value == 2_000)
    }

    @Test("Forecast requires at least three prior recorded days")
    func forecastRequiresThreeDays() {
        let meals = [
            meal(at: date(2026, 8, 22, 18), state: .confirmed, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 18), state: .confirmed, energy: 600, protein: 30),
        ]

        let trend = NutritionTrendsBuilder.makeDailyCumulativeTrend(
            for: date(2026, 8, 24, 14),
            nutrient: .energy,
            meals: meals,
            calendar: calendar
        )

        #expect(trend.forecastDayCount == 2)
        #expect(trend.forecastPoints.isEmpty)
    }

    @Test("Forecast comparison uses today's meals for both strategies")
    func forecastComparisonUsesTodayForBothStrategies() {
        let today = [
            meal(at: date(2026, 8, 24, 8), state: .confirmed, energy: 450, protein: 22),
            meal(at: date(2026, 8, 24, 13), state: .confirmed, energy: 600, protein: 30),
            meal(at: date(2026, 8, 24, 17), state: .confirmed, energy: 780, protein: 39),
        ]

        let comparison = IntakeForecastComparisonBuilder.makeComparison(
            for: date(2026, 8, 24, 18),
            meals: historicalMainMeals() + today,
            calendar: calendar
        )

        #expect(comparison.actualEnergyKilocalories == 1_830)
        #expect(comparison.mealAwareEnergyKilocalories == 1_830)
        #expect(comparison.historicalRemainderEnergyKilocalories == 2_630)
        #expect(comparison.historicalDayCount == 3)
        #expect(comparison.difference == .mealAwareLower(800))
    }

    @Test("Forecast comparison reports equal projections")
    func forecastComparisonReportsEqualProjections() {
        let history = [
            meal(at: date(2026, 8, 21, 8), state: .confirmed, energy: 400, protein: 20),
            meal(at: date(2026, 8, 22, 9), state: .confirmed, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 10), state: .confirmed, energy: 600, protein: 30),
        ]

        let comparison = IntakeForecastComparisonBuilder.makeComparison(
            for: date(2026, 8, 24, 7),
            meals: history,
            calendar: calendar
        )

        #expect(comparison.actualEnergyKilocalories == 0)
        #expect(comparison.mealAwareEnergyKilocalories == 500)
        #expect(comparison.historicalRemainderEnergyKilocalories == 500)
        #expect(comparison.difference == .equal)
    }

    @Test("Forecast comparison remains unavailable with fewer than three historical days")
    func forecastComparisonRequiresThreeDays() {
        let history = [
            meal(at: date(2026, 8, 22, 18), state: .confirmed, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 18), state: .confirmed, energy: 600, protein: 30),
        ]

        let comparison = IntakeForecastComparisonBuilder.makeComparison(
            for: date(2026, 8, 24, 14),
            meals: history,
            calendar: calendar
        )

        #expect(comparison.historicalDayCount == 2)
        #expect(comparison.mealAwareEnergyKilocalories == nil)
        #expect(comparison.historicalRemainderEnergyKilocalories == nil)
        #expect(comparison.difference == nil)
    }

    @Test("Forecast comparison distinguishes provisional history from today's intake")
    func forecastComparisonProvisionalMarkers() {
        let history = [
            meal(at: date(2026, 8, 21, 18), state: .confirmed, energy: 400, protein: 20),
            meal(at: date(2026, 8, 22, 18), state: .needsClarification, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 18), state: .confirmed, energy: 600, protein: 30),
        ]
        let today = meal(
            at: date(2026, 8, 24, 8),
            state: .confirmed,
            energy: 700,
            protein: 35
        )

        let comparison = IntakeForecastComparisonBuilder.makeComparison(
            for: date(2026, 8, 24, 14),
            meals: history + [today],
            calendar: calendar
        )

        #expect(comparison.actualHasProvisionalValues == false)
        #expect(comparison.forecastHasProvisionalValues == true)
    }

    @Test("Period chart replaces today's partial value with the forecast")
    func periodChartUsesForecastForToday() {
        let meals = [
            meal(at: date(2026, 8, 21, 18), state: .confirmed, energy: 400, protein: 20),
            meal(at: date(2026, 8, 22, 18), state: .confirmed, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 18), state: .confirmed, energy: 600, protein: 30),
            meal(at: date(2026, 8, 24, 8), state: .confirmed, energy: 700, protein: 35),
        ]

        let snapshot = NutritionTrendsBuilder.makeSnapshot(
            for: date(2026, 8, 24, 14),
            range: .week,
            nutrient: .energy,
            meals: meals,
            goals: [],
            calendar: calendar
        )

        let today = snapshot.points.last
        #expect(today?.date == date(2026, 8, 24))
        #expect(today?.value == 1_200)
        #expect(today?.isForecast == true)
    }

    private func meal(
        at timestamp: Date,
        state: AnalysisState,
        energy: Double,
        protein: Double
    ) -> Meal {
        let revision = MealAnalysisRevision(
            modelIdentifier: "test/model",
            status: state,
            mealName: "Testmahlzeit",
            confidence: .medium,
            nutrients: [
                nutrient(.energy, energy, .kilocalorie),
                nutrient(.protein, protein, .gram),
            ]
        )
        return Meal(
            timestamp: timestamp,
            analysisState: state,
            activeRevisionID: revision.id,
            analysisRevisions: [revision]
        )
    }

    private func historicalMainMeals() -> [Meal] {
        [
            meal(at: date(2026, 8, 21, 8), state: .confirmed, energy: 400, protein: 20),
            meal(at: date(2026, 8, 21, 13), state: .confirmed, energy: 600, protein: 30),
            meal(at: date(2026, 8, 21, 19), state: .confirmed, energy: 800, protein: 40),
            meal(at: date(2026, 8, 22, 8, 30), state: .confirmed, energy: 450, protein: 22),
            meal(at: date(2026, 8, 22, 13, 30), state: .confirmed, energy: 650, protein: 32),
            meal(at: date(2026, 8, 22, 19, 30), state: .confirmed, energy: 750, protein: 37),
            meal(at: date(2026, 8, 23, 9), state: .confirmed, energy: 500, protein: 25),
            meal(at: date(2026, 8, 23, 12, 30), state: .confirmed, energy: 550, protein: 27),
            meal(at: date(2026, 8, 23, 20, 30), state: .confirmed, energy: 850, protein: 42),
        ]
    }

    private func nutrient(
        _ identifier: NutrientIdentifier,
        _ value: Double,
        _ unit: NutrientUnit
    ) -> NutrientValue {
        NutrientValue(
            identifier: identifier,
            value: value,
            unit: unit,
            confidence: .medium,
            provenance: .visualEstimate
        )
    }

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 0,
        _ minute: Int = 0
    ) -> Date {
        calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        ))!
    }
}
