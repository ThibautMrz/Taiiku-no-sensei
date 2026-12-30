/// When a sequence is assessed. The raw values are stored: they never change.
public enum AssessmentMoment: String, Codable, CaseIterable, Sendable {
    case diagnostic, formative, final
}
