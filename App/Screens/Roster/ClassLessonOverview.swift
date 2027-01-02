import SenseiCore
import SwiftUI

/// A preview must not switch the attendance board without an explicit choice.
struct ClassLessonOverview: View {
    let sequence: TeachingSequence
    let showBoard: () -> Void
    @State private var notebookLesson: FieldSession?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if sequence.isGone {
                    ContentUnavailableView("Séquence indisponible", systemImage: "calendar")
                } else {
                    let lessons = (sequence.sessions ?? []).filter { !$0.isGone }.inOrder()
                    List {
                        Section {
                            if !sequence.title.isEmpty && sequence.title != sequence.activity {
                                Text(sequence.title).font(.headline)
                            }
                            if !sequence.objective.isEmpty {
                                Text(sequence.objective)
                            }
                            Button("Afficher le suivi", action: showBoard)
                                .accessibilityIdentifier("class-show-board")
                        }
                        Section("Déroulé des leçons") {
                            ForEach(Array(lessons.enumerated()), id: \.element.id) { index, session in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Leçon \(index + 1)").font(.headline)
                                        .accessibilityIdentifier("lesson-number-\(index + 1)")
                                    Text(fullDayText(session.day.start(in: .current), calendar: .current))
                                        .font(.subheadline)
                                        .accessibilityIdentifier("lesson-day-\(index + 1)")
                                    if session.isCancelled {
                                        Label("Annulée", systemImage: "xmark.circle")
                                    }
                                    Text(session.objective.isEmpty ? "Objectif à préciser" : session.objective)
                                        .accessibilityIdentifier("lesson-goal-\(index + 1)")
                                    Button {
                                        notebookLesson = FieldSession(id: session.id)
                                    } label: {
                                        Label("Carnet de la séance", systemImage: "pencil.and.list.clipboard")
                                            .frame(minHeight: 44)
                                    }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("Carnet de la leçon \(index + 1)")
                                    .accessibilityIdentifier("lesson-notebook-\(index + 1)")
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                    .navigationTitle(sequence.activity)
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                        .accessibilityIdentifier("close-class-lessons")
                }
            }
        }
        .fullScreenCover(item: $notebookLesson) { lesson in
            NotebookPageView(sessionID: lesson.id)
        }
    }
}

/// A page belongs to its session. Count only those in the deleted sequences,
/// not pages belonging to other groups that share students with this class.
@MainActor
func erasedNotebookText(_ sequences: [TeachingSequence]) -> String? {
    let count = sequences.filter { !$0.isGone }.flatMap { $0.sessions ?? [] }
        .filter { !$0.isGone && $0.notebookPage != nil }.count
    switch count {
    case 0: return nil
    case 1: return "1 page du carnet sera aussi supprimée, dessin compris."
    default: return "\(count) pages du carnet seront aussi supprimées, dessins compris."
    }
}
