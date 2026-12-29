import Foundation
import Persistence
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

struct HTTPRequest {
    var method: String
    var path: String
    var query: [String: String]
    var headers: [String: String]
    var body: Data
}

struct HTTPResponse {
    var status: Int
    var contentType: String = "application/json; charset=utf-8"
    var body: Data

    static func json<T: Encodable>(_ value: T, status: Int = 200) throws -> HTTPResponse {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return HTTPResponse(status: status, body: try encoder.encode(value))
    }

    static func error(_ message: String, status: Int) -> HTTPResponse {
        let data = (try? JSONEncoder().encode(ErrorResponse(error: message))) ?? Data("{\"error\":\"\(message)\"}".utf8)
        return HTTPResponse(status: status, body: data)
    }
}

final class TinyHTTPServer {
    private let port: UInt16
    private let handler: (HTTPRequest) throws -> HTTPResponse
    private let wsHandler: ((HTTPRequest, Int32) -> Void)?
    private var fd: Int32 = -1

    init(port: UInt16, wsHandler: ((HTTPRequest, Int32) -> Void)? = nil, handler: @escaping (HTTPRequest) throws -> HTTPResponse) {
        self.port = port
        self.handler = handler
        self.wsHandler = wsHandler
    }

    func start() throws {
        #if canImport(Darwin)
        fd = socket(AF_INET, SOCK_STREAM, 0)
        #else
        fd = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        #endif
        guard fd >= 0 else { throw HostError.badRequest("socket failed") }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr = in_addr(s_addr: inet_addr("0.0.0.0"))
        let bindResult = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard bindResult == 0 else { throw HostError.badRequest("bind failed on port \(port)") }
        guard listen(fd, 16) == 0 else { throw HostError.badRequest("listen failed") }
        print("APerfectLittleWorld web server listening on http://0.0.0.0:\(port)")
        print("Open from LAN with your host IP, e.g. http://192.168.x.x:\(port)")

        DispatchQueue.global(qos: .userInitiated).async { [self] in
            while true {
                var clientAddr = sockaddr()
                var len: socklen_t = socklen_t(MemoryLayout<sockaddr>.size)
                let client = accept(fd, &clientAddr, &len)
                if client < 0 { continue }
                DispatchQueue.global(qos: .userInitiated).async { [self] in
                    self.handle(client: client)
                }
            }
        }
    }

    private func handle(client: Int32) {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        var expectedLength: Int?
        while true {
            let n = read(client, &buffer, buffer.count)
            if n <= 0 { close(client); return }
            data.append(buffer, count: n)
            if expectedLength == nil, let range = data.range(of: Data("\r\n\r\n".utf8)) {
                let headerData = data[..<range.lowerBound]
                let headerString = String(decoding: headerData, as: UTF8.self)
                let contentLength = headerString
                    .split(separator: "\r\n")
                    .dropFirst()
                    .compactMap { line -> Int? in
                        let parts = line.split(separator: ":", maxSplits: 1)
                        guard parts.count == 2 else { return nil }
                        if parts[0].lowercased() == "content-length" {
                            return Int(parts[1].trimmingCharacters(in: .whitespaces))
                        }
                        return nil
                    }.first ?? 0
                expectedLength = headerData.count + 4 + contentLength
            }
            if let expectedLength, data.count >= expectedLength { break }
            if data.count > 16_000_000 { close(client); return }
        }
        do {
            let request = try parse(data)
            let isUpgrade = request.headers["upgrade"]?.lowercased() == "websocket"
            if isUpgrade, let wsHandler, request.path == "/ws" {
                guard let key = request.headers["sec-websocket-key"] else {
                    send(.error("missing websocket key", status: 400), to: client)
                    close(client)
                    return
                }
                let accept = WebSocket.makeAcceptResponse(key: WebSocket.acceptKey(for: key))
                _ = accept.withUnsafeBytes { write(client, $0.baseAddress!, $0.count) }
                wsHandler(request, client) // owns client fd now
                return
            }
            let response = try handler(request)
            send(response, to: client)
            close(client)
        } catch let error as HostError {
            let status = error.description == "game locked" ? 409 : 400
            send(.error(error.description, status: status), to: client)
            close(client)
        } catch let error as StoreError {
            let status: Int
            switch error {
            case .noSave, .gameNotFound: status = 404
            default: status = 400
            }
            send(.error(String(describing: error), status: status), to: client)
            close(client)
        } catch {
            send(.error(String(describing: error), status: 500), to: client)
            close(client)
        }
    }

    private func parse(_ data: Data) throws -> HTTPRequest {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else {
            throw HostError.badRequest("invalid request")
        }
        let headerString = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self)
        let lines = headerString.split(separator: "\r\n", omittingEmptySubsequences: false)
        guard let requestLine = lines.first else { throw HostError.badRequest("missing request line") }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { throw HostError.badRequest("invalid request line") }
        let method = String(parts[0])
        let rawPath = String(parts[1])
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            let pair = line.split(separator: ":", maxSplits: 1)
            guard pair.count == 2 else { continue }
            headers[String(pair[0]).lowercased()] = pair[1].trimmingCharacters(in: .whitespaces)
        }
        let body = Data(data[headerEnd.upperBound...])
        let urlParts = rawPath.split(separator: "?", maxSplits: 1)
        let path = String(urlParts.first ?? "/")
        var query: [String: String] = [:]
        if urlParts.count == 2 {
            for item in urlParts[1].split(separator: "&") {
                let kv = item.split(separator: "=", maxSplits: 1)
                guard kv.count == 2 else { continue }
                let key = String(kv[0]).removingPercentEncoding ?? String(kv[0])
                let value = String(kv[1]).removingPercentEncoding ?? String(kv[1])
                query[key] = value
            }
        }
        return HTTPRequest(method: method, path: path, query: query, headers: headers, body: body)
    }

    private func send(_ response: HTTPResponse, to client: Int32) {
        let reason: String
        switch response.status {
        case 200: reason = "OK"
        case 400: reason = "Bad Request"
        case 404: reason = "Not Found"
        case 409: reason = "Conflict"
        default: reason = "Error"
        }
        var header = "HTTP/1.1 \(response.status) \(reason)\r\n"
        header += "Content-Type: \(response.contentType)\r\n"
        header += "Content-Length: \(response.body.count)\r\n"
        header += "Connection: close\r\n"
        header += "Access-Control-Allow-Origin: *\r\n"
        header += "Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS\r\n"
        header += "Access-Control-Allow-Headers: Content-Type\r\n"
        header += "\r\n"
        let headerData = Data(header.utf8)
        _ = headerData.withUnsafeBytes { write(client, $0.baseAddress!, $0.count) }
        _ = response.body.withUnsafeBytes { write(client, $0.baseAddress!, $0.count) }
    }
}
