import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

enum WebSocket {
    static func acceptKey(for requestKey: String) -> String {
        let magic = requestKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        let digest = sha1(Data(magic.utf8))
        return digest.base64EncodedString()
    }

    // Minimal SHA1 for WebSocket handshake (RFC 6455). No CryptoKit dependency.
    private static func sha1(_ data: Data) -> Data {
        var message = [UInt8](data)
        let ml = UInt64(message.count) * 8
        message.append(0x80)
        while (message.count % 64) != 56 { message.append(0) }
        for i in stride(from: 56, through: 0, by: -8) { message.append(UInt8((ml >> i) & 0xff)) }
        var h0: UInt32 = 0x67452301
        var h1: UInt32 = 0xEFCDAB89
        var h2: UInt32 = 0x98BADCFE
        var h3: UInt32 = 0x10325476
        var h4: UInt32 = 0xC3D2E1F0
        func rol(_ v: UInt32, _ n: UInt32) -> UInt32 { (v << n) | (v >> (32 - n)) }
        var chunk = 0
        while chunk < message.count {
            var w = [UInt32](repeating: 0, count: 80)
            for i in 0..<16 {
                let j = chunk + i * 4
                w[i] = (UInt32(message[j]) << 24) | (UInt32(message[j+1]) << 16) | (UInt32(message[j+2]) << 8) | UInt32(message[j+3])
            }
            for i in 16..<80 { w[i] = rol(w[i-3] ^ w[i-8] ^ w[i-14] ^ w[i-16], 1) }
            var a=h0,b=h1,c=h2,d=h3,e=h4
            for i in 0..<80 {
                let f: UInt32
                let k: UInt32
                switch i {
                case 0..<20: f = (b & c) | ((~b) & d); k = 0x5A827999
                case 20..<40: f = b ^ c ^ d; k = 0x6ED9EBA1
                case 40..<60: f = (b & c) | (b & d) | (c & d); k = 0x8F1BBCDC
                default: f = b ^ c ^ d; k = 0xCA62C1D6
                }
                let temp = rol(a,5) &+ f &+ e &+ k &+ w[i]
                e=d; d=c; c=rol(b,30); b=a; a=temp
            }
            h0 = h0 &+ a; h1 = h1 &+ b; h2 = h2 &+ c; h3 = h3 &+ d; h4 = h4 &+ e
            chunk += 64
        }
        var out = Data()
        for h in [h0,h1,h2,h3,h4] {
            out.append(UInt8((h >> 24) & 0xff))
            out.append(UInt8((h >> 16) & 0xff))
            out.append(UInt8((h >> 8) & 0xff))
            out.append(UInt8(h & 0xff))
        }
        return out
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
