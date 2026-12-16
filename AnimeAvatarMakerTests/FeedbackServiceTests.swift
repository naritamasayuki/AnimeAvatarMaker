import Foundation
import Testing
@testable import AnimeAvatarMaker

@Suite(.serialized)
struct FeedbackServiceTests {

    private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            guard let handler = Self.handler else {
                client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
                return
            }
            do {
                let (response, data) = try handler(request)
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: data)
                client?.urlProtocolDidFinishLoading(self)
            } catch {
                client?.urlProtocol(self, didFailWithError: error)
            }
        }

        override func stopLoading() {}
    }

    private func makeMockSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private func readBodyData(from request: URLRequest) -> Data? {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count > 0 {
                data.append(buffer, count: count)
            } else {
                break
            }
        }
        return data
    }

    @Test("空白のみのメッセージは emptyMessage エラーになること")
    @MainActor
    func emptyMessageThrows() async {
        let service = FeedbackService(session: makeMockSession())
        do {
            try await service.submit(category: .feature, message: "   \n  ")
            Issue.record("Expected FeedbackError.emptyMessage")
        } catch let error as FeedbackError {
            guard case .emptyMessage = error else {
                Issue.record("Unexpected FeedbackError: \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("最大文字数を超えるメッセージは messageTooLong エラーになること")
    @MainActor
    func tooLongMessageThrows() async {
        let service = FeedbackService(session: makeMockSession())
        let longText = String(repeating: "a", count: FeedbackService.maxMessageLength + 1)
        do {
            try await service.submit(category: .bug, message: longText)
            Issue.record("Expected FeedbackError.messageTooLong")
        } catch let error as FeedbackError {
            guard case .messageTooLong(let max) = error else {
                Issue.record("Unexpected FeedbackError: \(error)")
                return
            }
            #expect(max == FeedbackService.maxMessageLength)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("正常送信時に匿名ペイロードが POST JSON で送信されること")
    @MainActor
    func submitSuccessSendsAnonymousPayload() async throws {
        var capturedRequest: URLRequest?
        var capturedBodyData: Data?

        MockURLProtocol.handler = { request in
            capturedRequest = request
            capturedBodyData = readBodyData(from: request)
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            let body = Data(#"{"success":"true","message":"The form was submitted successfully."}"#.utf8)
            return (response, body)
        }

        let service = FeedbackService(session: makeMockSession())
        try await service.submit(category: .feature, message: "  ツインテールを増やしてほしいです  ")

        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url == FeedbackService.defaultEndpoint)
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(capturedRequest?.value(forHTTPHeaderField: "Accept") == "application/json")

        let data = try #require(capturedBodyData)
        let decoded = try JSONDecoder().decode(FeedbackPayload.self, from: data)
        #expect(decoded.app == "AniMe")
        #expect(decoded.category == FeedbackCategory.feature.mailLabel)
        #expect(decoded.message == "ツインテールを増やしてほしいです")
        #expect(decoded._captcha == "false")
        #expect(decoded._template == "table")
        #expect(!decoded.appVersion.isEmpty)
        #expect(decoded.osVersion.hasPrefix("iOS "))
    }

    @Test("サーバーが 500 を返した場合は serverError になること")
    @MainActor
    func serverErrorThrows() async {
        MockURLProtocol.handler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 500,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data())
        }

        let service = FeedbackService(session: makeMockSession())
        do {
            try await service.submit(category: .other, message: "テストメッセージ")
            Issue.record("Expected FeedbackError.serverError")
        } catch let error as FeedbackError {
            guard case .serverError(let status) = error else {
                Issue.record("Unexpected FeedbackError: \(error)")
                return
            }
            #expect(status == 500)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("FormSubmit が success=false を返した場合は serverError になること")
    @MainActor
    func formSubmitFalseThrows() async {
        MockURLProtocol.handler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            let body = Data(#"{"success":"false","message":"Failed"}"#.utf8)
            return (response, body)
        }

        let service = FeedbackService(session: makeMockSession())
        do {
            try await service.submit(category: .improvement, message: "テストメッセージ")
            Issue.record("Expected FeedbackError.serverError")
        } catch let error as FeedbackError {
            guard case .serverError = error else {
                Issue.record("Unexpected FeedbackError: \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}
