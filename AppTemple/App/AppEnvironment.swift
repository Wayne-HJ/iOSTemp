import Foundation

enum AppEnvironment {
    case offline
    case demo
    case backend(baseURL: URL)
}
