import SwiftUI

@Observable
final class MistakeReporter {
    enum Failure {
        case notRegistered
        case underReview
        case notSent

        var title: String {
            switch self {
            case .notRegistered: tr("Пристрій ще не зареєстрований")
            case .underReview: tr("Повідомлення вже перевіряють")
            case .notSent: tr("Не вдалося надіслати")
            }
        }

        var message: String {
            switch self {
            case .notRegistered: tr("Увімкніть сповіщення й спробуйте ще раз.")
            case .underReview: tr("Скасувати його вже не можна.")
            case .notSent: tr("Перевірте з’єднання й спробуйте ще раз.")
            }
        }
    }

    fileprivate(set) var failure: Failure?
    private(set) var completedCount = 0
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
    }

    func report(_ alert: ThreatAlert, as verdict: Verdict) {
        Task { finish(with: await model.mark(alert, as: verdict)) }
    }

    func undo(_ alert: ThreatAlert) {
        Task { finish(with: await model.unmark(alert)) }
    }

    private func finish(with outcome: AppModel.MarkOutcome) {
        switch outcome {
        case .done: completedCount += 1
        case .notRegistered: failure = .notRegistered
        case .underReview: failure = .underReview
        case .failed: failure = .notSent
        case .inProgress: break
        }
    }
}

extension View {
    func reportsMistakes(to model: AppModel) -> some View {
        modifier(MistakeReporting(reporter: MistakeReporter(model: model)))
    }
}

private struct MistakeReporting: ViewModifier {
    @State var reporter: MistakeReporter

    func body(content: Content) -> some View {
        content
            .environment(reporter)
            .sensoryFeedback(.success, trigger: reporter.completedCount)
            .sensoryFeedback(trigger: reporter.failure) { _, failure in failure == nil ? nil : .error }
            .alert(
                reporter.failure?.title ?? "",
                isPresented: Binding(
                    get: { reporter.failure != nil },
                    set: { if !$0 { reporter.failure = nil } }
                ),
                presenting: reporter.failure
            ) { _ in
            } message: { failure in
                Text(failure.message)
            }
    }
}
