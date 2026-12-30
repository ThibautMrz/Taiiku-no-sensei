import SenseiCore
import SwiftData
import SwiftUI

/// What the teacher keeps of a session. It never validates the attendance.
struct SessionReportView: View {
    private let session: ClassSession

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var report: SessionReport
    @State private var saveFailed = false

    init(session: ClassSession) {
        self.session = session
        _report = State(initialValue: session.report)
    }

    var body: some View {
        NavigationStack {
            Form {
                if !session.isGone { attendance }
                Section {
                    if !session.objective.isEmpty { Text(session.objective) }
                    ChoiceButtons(
                        SessionOutcome.allCases.map {
                            Choice(value: Optional($0), title: $0.title, id: "outcome-\($0.rawValue)")
                        }, selected: report.outcome
                    ) { report.outcome = report.outcome == $0 ? nil : $0 }
                    .listRowInsets(ChoiceButtons<SessionOutcome?>.rowInsets)
                } header: {
                    SectionTitle("Objectif du jour")
                }
                Section {
                    TextField("Ce qui a marché, ce qui reste difficile", text: $report.observations, axis: .vertical)
                        .lineLimit(3...)
                        .accessibilityIdentifier("report-observations")
                } header: {
                    SectionTitle("Observations")
                } footer: {
                    Text("N’écris pas de motif médical.").foregroundStyle(Theme.quietText.color)
                }
                Section {
                    TextField("Consigne ou exercice", text: $report.followUp, axis: .vertical)
                        .accessibilityIdentifier("report-follow-up")
                } header: {
                    SectionTitle("À reprendre à la prochaine séance")
                } footer: {
                    Text("L’appli le propose dans la prochaine séance. Elle ne change pas sa préparation.")
                        .foregroundStyle(Theme.quietText.color)
                }
                Section {
                    Toggle("Matériel rangé", isOn: $report.isTidy).accessibilityIdentifier("report-tidy")
                }
            }
            .navigationTitle("Bilan de séance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: "Enregistrer", isDisabled: false, id: "save-report", cancel: { dismiss() }, action: save)
            }
        }
        .interactiveDismissDisabled(!session.isGone && report != session.report)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var attendance: some View {
        let store = SenseiStore(context: context)
        let marks = (session.sequence.map { store.rows(for: $0) } ?? []).compactMap { store.mark(for: $0, in: session) }
        func count(_ status: AttendanceStatus) -> String { "\(marks.count { $0.status == status })" }
        return Section {
            LabeledContent("Présents", value: count(.present))
            LabeledContent("Absents", value: count(.absent))
            LabeledContent("Dispensés", value: count(.exempt))
            LabeledContent("Oublis de matériel", value: "\(marks.count { $0.forgotKit })")
        } header: {
            SectionTitle("Suivi du jour")
        } footer: {
            Text(session.isValidated ? "Le suivi est validé." : "Le suivi est encore à valider, dans la classe.")
                .foregroundStyle(Theme.quietText.color)
                .accessibilityIdentifier("report-attendance")
        }
    }

    private func save() {
        let saved = attempt($saveFailed) {
            try SenseiStore(context: context).setReport(report, of: session)
        }
        if saved { dismiss() }
    }
}
