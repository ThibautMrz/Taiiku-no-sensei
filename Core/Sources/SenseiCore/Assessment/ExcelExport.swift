import Foundation

/// A one-sheet workbook. Strings are inline, never formulas; numbers retain their
/// underlying values even on a device with a decimal comma. No student IDs.
public enum ExcelExport {
    public enum Failure: Error { case tooLarge, invalidNumber }

    public struct ResultRow: Sendable {
        public let student: String
        public let calculated: Double?
        public let correction: Double?
        public let absences: Int
        public let details: String

        public init(student: String, calculated: Double?, correction: Double?, absences: Int, details: String) {
            self.student = student
            self.calculated = calculated
            self.correction = correction
            self.absences = absences
            self.details = details
        }
    }

    public static func roster(className: String, year: String, students: [String]) throws -> Data {
        try workbook(title: "Élèves", headings: ["N°", "Élève", "Classe", "Année scolaire"],
                     widths: [8, 40, 24, 20], rows: students.enumerated().map { index, name in
            [.number(Double(index + 1)), .text(name), .text(className), .text(year)]
        })
    }

    public struct SimpleGrade: Sendable {
        public let student: String
        public let day: SchoolDay
        public let title: String
        public let value: Double

        public init(student: String, day: SchoolDay, title: String, value: Double) {
            self.student = student
            self.day = day
            self.title = title
            self.value = value
        }
    }

    public static func grades(className: String, records: [SimpleGrade]) throws -> Data {
        try workbook(title: "Notes simples", headings: ["Classe", "Élève", "Date", "Évaluation", "Note (/20)"],
                     widths: [24, 40, 22, 38, 18], rows: records.map { record in
            [.text(className), .text(record.student), .day(record.day), .text(record.title), .number(record.value)]
        })
    }

    public static func results(sequence: String, records: [ResultRow]) throws -> Data {
        try workbook(title: "Notes", headings: [
            "N°", "Élève", "Séquence", "Note calculée (/20)", "Correction (/20)", "Absences (appels validés)", "Critères"
        ], widths: [8, 38, 34, 26, 22, 32, 70], rows: records.enumerated().map { index, record in
            [.number(Double(index + 1)), .text(record.student), .text(sequence),
             record.calculated.map(Cell.number) ?? .text("Note incomplète"),
             record.correction.map(Cell.number) ?? .text("—"), .number(Double(record.absences)), .text(record.details)]
        })
    }

    private enum Cell {
        case number(Double)
        case text(String)
        case day(SchoolDay)

        func xml(at address: String, heading: Bool) throws -> String {
            switch self {
            case .day(let day):
                // Excel's 1900 system counts a fictitious 29 February. SchoolDay
                // computes the interval in UTC, independent of DST or locale.
                guard let base = SchoolDay(number: 19000101), day >= base else {
                    return try Cell.text(day == .unknown ? "—" : day.text).xml(at: address, heading: false)
                }
                let serial = base.days(to: day) + (day.number >= 19000301 ? 2 : 1)
                return "<c r=\"\(address)\" t=\"n\" s=\"3\"><v>\(serial)</v></c>"
            case .number(let value):
                guard value.isFinite else { throw Failure.invalidNumber }
                return "<c r=\"\(address)\" t=\"n\"><v>\(value)</v></c>"
            case .text(let value):
                guard value.utf16.count <= 32_767 else { throw Failure.tooLarge }
                let allowed = value.unicodeScalars.filter {
                    let n = $0.value
                    return n == 9 || n == 10 || n == 13 || (n >= 32 && n != 0xfffe && n != 0xffff)
                }
                // Quote a literal Excel escape before XML encoding.
                let safe = String(allowed)
                    .replacingOccurrences(of: "_(?=[xX][0-9A-Fa-f]{4}_)", with: "_x005F_", options: .regularExpression)
                    .replacingOccurrences(of: "&", with: "&amp;")
                    .replacingOccurrences(of: "<", with: "&lt;")
                    .replacingOccurrences(of: ">", with: "&gt;")
                    .replacingOccurrences(of: "\r", with: "&#13;")
                let style = heading ? " s=\"1\"" : (value.contains("\n") ? " s=\"2\"" : "")
                return "<c r=\"\(address)\" t=\"inlineStr\"\(style)><is><t xml:space=\"preserve\">\(safe)</t></is></c>"
            }
        }
    }

    // Only the two fixed layouts above reach this function. Do not interpolate
    // user-provided strings outside Cell.xml.
    private static func workbook(title: String, headings: [String], widths: [Int], rows: [[Cell]]) throws -> Data {
        guard rows.count < 1_048_576 else { throw Failure.tooLarge }
        let columns = Array("ABCDEFG")
        let main = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
        let package = "http://schemas.openxmlformats.org/package/2006"
        let relations = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
        let type = "application/vnd.openxmlformats-officedocument.spreadsheetml"
        var sheet = """
        <worksheet xmlns="\(main)">
        <sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>
        <cols>
        """
        for (i, width) in widths.enumerated() {
            sheet += "<col min=\"\(i+1)\" max=\"\(i+1)\" width=\"\(width)\" customWidth=\"1\"/>"
        }
        sheet += "</cols><sheetData>"
        var byteCount = 0
        for (index, row) in ([headings.map(Cell.text)] + rows).enumerated() {
            var line = "<row r=\"\(index+1)\">"
            for (i, cell) in row.enumerated() {
                line += try cell.xml(at: "\(columns[i])\(index+1)", heading: index == 0)
            }
            byteCount += line.utf8.count + 6
            guard byteCount <= 16_000_000 else { throw Failure.tooLarge }
            sheet += line + "</row>"
        }
        sheet += "</sheetData><autoFilter ref=\"A1:\(columns[headings.count-1])\(rows.count+1)\"/></worksheet>"
        return zip([
            ("[Content_Types].xml", """
            <Types xmlns="\(package)/content-types">
            <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
            <Default Extension="xml" ContentType="application/xml"/>
            <Override PartName="/xl/workbook.xml" ContentType="\(type).sheet.main+xml"/>
            <Override PartName="/xl/worksheets/sheet1.xml" ContentType="\(type).worksheet+xml"/>
            <Override PartName="/xl/styles.xml" ContentType="\(type).styles+xml"/>
            </Types>
            """),
            ("_rels/.rels", """
            <Relationships xmlns="\(package)/relationships">
            <Relationship Id="rId1" Type="\(relations)/officeDocument" Target="xl/workbook.xml"/>
            </Relationships>
            """),
            ("xl/workbook.xml", """
            <workbook xmlns="\(main)" xmlns:r="\(relations)">
            <bookViews><workbookView/></bookViews>
            <sheets><sheet name="\(title)" sheetId="1" r:id="rId1"/></sheets>
            </workbook>
            """),
            ("xl/_rels/workbook.xml.rels", """
            <Relationships xmlns="\(package)/relationships">
            <Relationship Id="rId1" Type="\(relations)/worksheet" Target="worksheets/sheet1.xml"/>
            <Relationship Id="rId2" Type="\(relations)/styles" Target="styles.xml"/>
            </Relationships>
            """),
            ("xl/styles.xml", """
            <styleSheet xmlns="\(main)">
            <numFmts count="1"><numFmt numFmtId="164" formatCode="dd/mm/yyyy"/></numFmts>
            <fonts count="2">
            <font><sz val="11"/><name val="Calibri"/></font>
            <font><b/><sz val="11"/><name val="Calibri"/></font>
            </fonts>
            <fills count="2">
            <fill><patternFill patternType="none"/></fill>
            <fill><patternFill patternType="gray125"/></fill>
            </fills>
            <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
            <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
            <cellXfs count="4">
            <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
            <xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>
            <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1">
            <alignment wrapText="1" vertical="top"/>
            </xf>
            <xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
            </cellXfs>
            <cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
            </styleSheet>
            """),
            ("xl/worksheets/sheet1.xml", sheet)
        ])
    }

    /// ZIP32 stored entries, no extra fields, deterministic DOS date 1980-01-01.
    /// Always exactly six small parts with ASCII paths, bounded above.
    private static func zip(_ parts: [(String, String)]) -> Data {
        var file = Data()
        var directory = Data()
        for (path, xml) in parts {
            let name = Data(path.utf8)
            let data = Data(xml.utf8)
            let offset = UInt32(file.count)
            var crc = UInt32.max
            for byte in data { crc = (crc >> 8) ^ crcTable[Int((crc ^ UInt32(byte)) & 255)] }
            var fields = Data()
            for word: UInt16 in [20, 0, 0, 0, 33] { fields.appendLE(word) }
            fields.appendLE(~crc)
            fields.appendLE(UInt32(data.count))
            fields.appendLE(UInt32(data.count))
            fields.appendLE(UInt16(name.count))
            fields.appendLE(UInt16(0))
            file.appendLE(UInt32(0x04034b50))
            file.append(fields)
            file.append(name)
            file.append(data)
            directory.appendLE(UInt32(0x02014b50))
            directory.appendLE(UInt16(20))
            directory.append(fields)
            directory.append(Data(repeating: 0, count: 10))
            directory.appendLE(offset)
            directory.append(name)
        }
        let start = UInt32(file.count)
        file.append(directory)
        file.appendLE(UInt32(0x06054b50))
        file.appendLE(UInt32(0))
        file.appendLE(UInt16(parts.count))
        file.appendLE(UInt16(parts.count))
        file.appendLE(UInt32(directory.count))
        file.appendLE(start)
        file.appendLE(UInt16(0))
        return file
    }

    private static let crcTable: [UInt32] = (0..<256).map { index in
        var crc = UInt32(index)
        for _ in 0..<8 { crc = (crc >> 1) ^ (crc & 1 == 1 ? 0xedb88320 : 0) }
        return crc
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
