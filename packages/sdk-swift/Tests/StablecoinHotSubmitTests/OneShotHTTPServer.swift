import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Minimal loopback HTTP server for tests: accepts one connection, records the
/// request head, writes a canned response and closes. POSIX sockets keep the
/// test free of extra package dependencies.
final class OneShotHTTPServer: @unchecked Sendable {
    struct SocketError: Error { let call: String }

    let port: UInt16
    private let listener: Int32
    private let done = DispatchSemaphore(value: 0)
    private var request = ""

    init(response: String) throws {
        #if canImport(Glibc)
        let fd = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        #else
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        #endif
        guard fd >= 0 else { throw SocketError(call: "socket") }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        addr.sin_port = 0
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafeMutablePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa -> Bool in
                bind(fd, sa, len) == 0 && listen(fd, 1) == 0 && getsockname(fd, sa, &len) == 0
            }
        }
        guard bound else {
            close(fd)
            throw SocketError(call: "bind/listen")
        }
        listener = fd
        port = UInt16(bigEndian: addr.sin_port)

        DispatchQueue.global().async { [self] in
            defer { done.signal() }
            let conn = accept(listener, nil, nil)
            guard conn >= 0 else { return }
            defer { close(conn) }
            request = Self.readHead(conn)
            _ = response.withCString { send(conn, $0, strlen($0), 0) }
        }
    }

    deinit { close(listener) }

    /// Waits (max 5s) for the request and returns its head plus any body bytes read.
    func receivedRequest() -> String {
        _ = done.wait(timeout: .now() + 5)
        return request
    }

    private static func readHead(_ conn: Int32) -> String {
        var data = [UInt8]()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while data.count < 65536 {
            let n = recv(conn, &buffer, buffer.count, 0)
            if n <= 0 { break }
            data.append(contentsOf: buffer[0..<n])
            if String(decoding: data, as: UTF8.self).contains("\r\n\r\n") { break }
        }
        return String(decoding: data, as: UTF8.self)
    }
}
