import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif
import CryptoKit

enum WebSocket {
    static func acceptKey(for requestKey: String) -> String {
        let magic = requestKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        let digest = Insecure.SHA1.hash(data: Data(magic.utf8))
        return Data(digest).base64EncodedString()
    }

    static func makeAcceptResponse(key: String) -> Data {
        let response = """
        HTTP/1.1 101 Switching Protocols\r
        Upgrade: websocket\r
        Connection: Upgrade\r
        Sec-WebSocket-Accept: \(key)\r
        \r

        """
        return Data(response.utf8)
    }

    static func readFrame(from fd: Int32) -> (opcode: UInt8, payload: Data)? {
        guard let b0 = readByte(fd), let b1 = readByte(fd) else { return nil }
        let opcode = b0 & 0x0f
        var length = UInt64(b1 & 0x7f)
        if length == 126 {
            guard let h = readBytes(fd, count: 2) else { return nil }
            length = UInt64(h[0]) << 8 | UInt64(h[1])
        } else if length == 127 {
            guard let h = readBytes(fd, count: 8) else { return nil }
            length = h.reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        }
        var mask: [UInt8] = [0, 0, 0, 0]
        if b1 & 0x80 != 0 {
            guard let m = readBytes(fd, count: 4) else { return nil }
            mask = m
        }
        guard let payload = readBytes(fd, count: Int(length)) else { return nil }
        var decoded = payload
        if b1 & 0x80 != 0 {
            for i in decoded.indices { decoded[i] ^= mask[i % 4] }
        }
        return (opcode, Data(decoded))
    }

    static func send(text: String, to fd: Int32) {
        send(frame: Data(text.utf8), opcode: 0x1, to: fd)
    }

    static func send(frame payload: Data, opcode: UInt8, to fd: Int32) {
        var header: [UInt8] = [0x80 | (opcode & 0x0f)]
        let len = payload.count
        if len < 126 {
            header.append(UInt8(len))
        } else if len <= 0xffff {
            header.append(126)
            header.append(UInt8((len >> 8) & 0xff))
            header.append(UInt8(len & 0xff))
        } else {
            header.append(127)
            for shift in stride(from: 56, through: 0, by: -8) {
                header.append(UInt8((len >> shift) & 0xff))
            }
        }
        _ = header.withUnsafeBytes { write(fd, $0.baseAddress!, $0.count) }
        if !payload.isEmpty {
            _ = payload.withUnsafeBytes { write(fd, $0.baseAddress!, $0.count) }
        }
    }

    static func close(fd: Int32) {
        send(frame: Data(), opcode: 0x8, to: fd)
    }

    private static func readByte(_ fd: Int32) -> UInt8? {
        var b: UInt8 = 0
        let n = read(fd, &b, 1)
        return n == 1 ? b : nil
    }

    private static func readBytes(_ fd: Int32, count: Int) -> [UInt8]? {
        if count == 0 { return [] }
        var out = [UInt8](repeating: 0, count: count)
        var offset = 0
        while offset < count {
            let n = read(fd, &out[offset], count - offset)
            if n <= 0 { return nil }
            offset += n
        }
        return out
    }
}
