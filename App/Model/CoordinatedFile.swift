import Foundation

struct FileTooLarge: Error {}

/// Reads a file chosen by the teacher, away from the main thread. In iCloud Drive
/// or another service, it may first have to be downloaded. A file larger than
/// `maximumSize` is refused without being read.
func readFile(at url: URL, maximumSize: Int) async throws -> Data {
    try coordinatedContents(of: url, maximumSize: maximumSize)
}

private func coordinatedContents(of url: URL, maximumSize: Int) throws -> Data {
    // Before the coordination, which may download it.
    try refuse(url, over: maximumSize)
    var coordinationError: NSError?
    var contents: Result<Data, any Error> = .failure(CocoaError(.fileReadUnknown))
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
        contents = Result {
            try refuse(url, over: maximumSize)
            return try Data(contentsOf: url)
        }
    }
    if let coordinationError { throw coordinationError }
    return try contents.get()
}

/// A size that cannot be told is not a reason to refuse: reading will tell.
private func refuse(_ url: URL, over maximumSize: Int) throws {
    var url = url
    url.removeAllCachedResourceValues()
    if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > maximumSize {
        throw FileTooLarge()
    }
}
