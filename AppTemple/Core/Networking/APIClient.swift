import Foundation
import UniformTypeIdentifiers

struct APIRequest {
    enum Method: String {
        case get = "GET"
        case post = "POST"
        case put = "PUT"
        case patch = "PATCH"
        case delete = "DELETE"
    }

    enum Body {
        case json(Data)
        case multipart(fields: [String: String], attachment: MediaDraft)
    }

    let method: Method
    let path: [String]
    var body: Body?
}

struct APIClient {
    typealias AccessTokenProvider = @Sendable () async throws -> String?

    let baseURL: URL
    var session = URLSession(configuration: .ephemeral)
    var accessToken: AccessTokenProvider = { nil }
    var onUnauthorized: (@MainActor @Sendable () -> Void)?

    func decode<Value: Decodable>(_ type: Value.Type, from endpoint: APIRequest) async throws -> Value {
        let data = try await responseData(for: endpoint)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value) {
                return date
            }
            return try Date.ISO8601FormatStyle().parse(value)
        }
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw AppError.invalidResponse
        }
    }

    func execute(_ endpoint: APIRequest) async throws {
        _ = try await responseData(for: endpoint)
    }

    func download(_ endpoint: APIRequest, to destination: URL) async throws {
        do {
            let request = try await urlRequest(for: endpoint)
            let (temporaryFile, response) = try await session.download(for: request)
            defer { try? FileManager.default.removeItem(at: temporaryFile) }
            try await validate(response)
            do {
                try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: temporaryFile, to: destination)
            } catch CocoaError.fileWriteFileExists {
                return
            } catch {
                throw AppError.storage
            }
        } catch {
            throw transportError(error)
        }
    }

    private func responseData(for endpoint: APIRequest) async throws -> Data {
        do {
            var request = try await urlRequest(for: endpoint)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let result: (Data, URLResponse)
            switch endpoint.body {
            case .json(let data):
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = data
                result = try await session.data(for: request)
            case let .multipart(fields, attachment):
                let boundary = UUID().uuidString
                let file = try stageMultipart(fields: fields, attachment: attachment, boundary: boundary)
                defer { try? FileManager.default.removeItem(at: file) }
                request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
                result = try await session.upload(for: request, fromFile: file)
            case nil:
                result = try await session.data(for: request)
            }
            try await validate(result.1, errorBody: result.0)
            return result.0
        } catch {
            throw transportError(error)
        }
    }

    func url(for path: [String]) throws -> URL {
        guard let components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false),
              let host = components.host, !host.isEmpty, components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil else { throw AppError.invalidResponse }
        var isAllowed = components.scheme?.lowercased() == "https"
        #if DEBUG
        if components.scheme?.lowercased() == "http", ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host) {
            isAllowed = true
        }
        #endif
        guard isAllowed else { throw AppError.invalidResponse }
        return path.reduce(baseURL) { $0.appending(component: $1) }
    }

    private func urlRequest(for endpoint: APIRequest) async throws -> URLRequest {
        var request = URLRequest(url: try url(for: endpoint.path))
        request.httpMethod = endpoint.method.rawValue
        if let token = try await accessToken(), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func validate(_ response: URLResponse, errorBody: Data = Data()) async throws {
        guard let response = response as? HTTPURLResponse else { throw AppError.invalidResponse }
        switch response.statusCode {
        case 200..<300: return
        case 401:
            await onUnauthorized?()
            throw AppError.authenticationRequired
        case 403: throw AppError.authenticationRequired
        case 404: throw AppError.unavailable
        case 400..<500:
            let error = try? JSONDecoder().decode(ErrorResponse.self, from: errorBody)
            throw error.flatMap { AppError(rawValue: $0.code) } ?? AppError.server
        default: throw AppError.server
        }
    }

    private func transportError(_ error: any Error) -> any Error {
        if error is CancellationError || (error as? URLError)?.code == .cancelled {
            return CancellationError()
        }
        return error as? AppError ?? AppError.network
    }

    private struct ErrorResponse: Decodable {
        let code: String
    }

    private func stageMultipart(fields: [String: String], attachment: MediaDraft, boundary: String) throws -> URL {
        let outputURL = URL.temporaryDirectory.appending(component: boundary).appendingPathExtension("multipart")
        let fileType = UTType(filenameExtension: attachment.url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let fileName = "attachment.\(attachment.url.pathExtension)"
        var headers = fields.sorted(by: { $0.key < $1.key }).map { key, value in
            "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n"
        }.joined()
        headers += "--\(boundary)\r\nContent-Disposition: form-data; name=\"attachment\"; filename=\"\(fileName)\"\r\n"
        headers += "Content-Type: \(fileType)\r\n\r\n"

        do {
            try Data(headers.utf8).write(to: outputURL)
            let output = try FileHandle(forWritingTo: outputURL)
            defer { try? output.close() }
            let input = try FileHandle(forReadingFrom: attachment.url)
            defer { try? input.close() }
            try output.seekToEnd()
            while let chunk = try input.read(upToCount: 65_536), !chunk.isEmpty {
                try Task.checkCancellation()
                try output.write(contentsOf: chunk)
            }
            try output.write(contentsOf: Data("\r\n--\(boundary)--\r\n".utf8))
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            if error is CancellationError { throw error }
            throw AppError.storage
        }
        return outputURL
    }
}
