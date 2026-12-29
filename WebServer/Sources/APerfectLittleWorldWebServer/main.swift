import Foundation
import Dispatch
import GameCore
import Persistence

struct CreateGameRequest: Codable { var name: String?; var difficulty: String? }
struct OpenGameRequest: Codable { var sessionID: String? }
struct SessionRequest: Codable { var sessionID: String }
struct RenameGameRequest: Codable { var name: String }
struct AdvanceRequest: Codable { var sessionID: String; var minutes: Int }
struct SettingsRequest: Codable { var sessionID: String; var isPaused: Bool?; var speed: Double? }
struct CommandRequest: Codable { var sessionID: String; var command: WebCommand }

let port = UInt16(ProcessInfo.processInfo.environment["APLW_WEB_PORT"] ?? "8700") ?? 8700
let rootPath = ProcessInfo.processInfo.environment["APLW_GAMES_ROOT"]
let root = rootPath.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? GameStore.defaultRoot()
let webDistPath = ProcessInfo.processInfo.environment["APLW_WEB_DIST"] ?? (FileManager.default.currentDirectoryPath + "/WebClient/dist")
let webDist = URL(fileURLWithPath: webDistPath, isDirectory: true)
let host = GameHost(root: root, lockTimeoutSeconds: 300)

func wsSend<T: Encodable>(_ value: T, to fd: Int32) {
    if let data = try? JSONEncoder().encode(value), let text = String(data: data, encoding: .utf8) {
        WebSocket.send(text: text, to: fd)
    }
}

func contentType(for path: String) -> String {
    switch URL(fileURLWithPath: path).pathExtension.lowercased() {
    case "html": return "text/html; charset=utf-8"
    case "js", "mjs": return "application/javascript; charset=utf-8"
    case "css": return "text/css; charset=utf-8"
    case "json", "map": return "application/json; charset=utf-8"
    case "svg": return "image/svg+xml"
    case "png": return "image/png"
    case "jpg", "jpeg": return "image/jpeg"
    case "ico": return "image/x-icon"
    case "woff2": return "font/woff2"
    default: return "application/octet-stream"
    }
}

func serveStatic(path: String) -> HTTPResponse? {
    let fm = FileManager.default
    var rel = path
    if rel == "/" { rel = "/index.html" }
    rel = rel.removingPercentEncoding ?? rel
    let clean = rel.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    let candidate = webDist.appendingPathComponent(clean).standardizedFileURL
    let distRoot = webDist.standardizedFileURL
    guard candidate.path.hasPrefix(distRoot.path) else { return .error("forbidden", status: 403) }
    var fileURL = candidate
    var isDir: ObjCBool = false
    if fm.fileExists(atPath: fileURL.path, isDirectory: &isDir), isDir.boolValue {
        fileURL = fileURL.appendingPathComponent("index.html")
    }
    if !fm.fileExists(atPath: fileURL.path) {
        // SPA fallback
        let index = distRoot.appendingPathComponent("index.html")
        guard fm.fileExists(atPath: index.path) else { return nil }
        fileURL = index
    }
    guard let data = try? Data(contentsOf: fileURL) else { return nil }
    return HTTPResponse(status: 200, contentType: contentType(for: fileURL.path), body: data)
}

let wsHandler: (HTTPRequest, Int32) -> Void = { request, client in
    defer { close(client) }
    guard let gameID = request.query["gameID"], let sessionID = request.query["sessionID"], !gameID.isEmpty, !sessionID.isEmpty else {
        wsSend(ErrorResponse(error: "gameID and sessionID required"), to: client)
        WebSocket.close(fd: client)
        return
    }
    // initial snapshot
    do {
        let snap = try host.snapshot(gameID: gameID, sessionID: sessionID)
        wsSend(snap, to: client)
    } catch {
        wsSend(ErrorResponse(error: String(describing: error)), to: client)
        WebSocket.close(fd: client)
        return
    }
    var tv = timeval(tv_sec: 1, tv_usec: 0)
    setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    while true {
        if let frame = WebSocket.readFrame(from: client) {
            if frame.opcode == 0x8 { break } // close
            if frame.opcode == 0x9 { WebSocket.send(frame: frame.payload, opcode: 0xA, to: client); continue } // ping
            guard frame.opcode == 0x1, let obj = try? JSONSerialization.jsonObject(with: frame.payload) as? [String: Any],
                  let type = obj["type"] as? String else { continue }
            do {
                switch type {
                case "snapshot":
                    wsSend(try host.snapshot(gameID: gameID, sessionID: sessionID), to: client)
                case "events":
                    let limit = obj["limit"] as? Int ?? 50
                    let cursorDay = obj["cursorDay"] as? Int
                    let cursorMinute = obj["cursorMinuteOfDay"] as? Int
                    let cursorID = (obj["cursorID"] as? NSNumber)?.int64Value
                    wsSend(try host.events(gameID: gameID, sessionID: sessionID, limit: limit, cursorDay: cursorDay, cursorMinuteOfDay: cursorMinute, cursorID: cursorID), to: client)
                case "heartbeat":
                    wsSend(try host.heartbeat(gameID: gameID, sessionID: sessionID), to: client)
                case "advance":
                    let minutes = obj["minutes"] as? Int ?? 1
                    wsSend(try host.advance(gameID: gameID, sessionID: sessionID, minutes: minutes), to: client)
                case "settings":
                    let isPaused = obj["isPaused"] as? Bool
                    let speed = obj["speed"] as? Double
                    wsSend(try host.updateSessionSettings(gameID: gameID, sessionID: sessionID, isPaused: isPaused, speed: speed), to: client)
                case "strictness":
                    let level = obj["level"] as? String ?? ""
                    wsSend(try host.setStrictness(gameID: gameID, sessionID: sessionID, level: level), to: client)
                case "command":
                    guard let cmdObj = obj["command"] else { wsSend(ErrorResponse(error: "command required"), to: client); continue }
                    let data = try JSONSerialization.data(withJSONObject: cmdObj)
                    let command = try JSONDecoder().decode(WebCommand.self, from: data)
                    wsSend(try host.command(gameID: gameID, sessionID: sessionID, command: command), to: client)
                case "close":
                    try host.closeGame(gameID: gameID, sessionID: sessionID)
                    wsSend(["ok": true], to: client)
                    break
                default:
                    wsSend(ErrorResponse(error: "unknown command: \(type)"), to: client)
                }
            } catch {
                wsSend(ErrorResponse(error: String(describing: error)), to: client)
            }
        } else {
            // timeout/no frame: push a lightweight snapshot to keep client live.
            let err = errno
            if err == EAGAIN || err == EWOULDBLOCK || err == 0 {
                if let snap = try? host.snapshot(gameID: gameID, sessionID: sessionID) {
                    wsSend(snap, to: client)
                }
                continue
            }
            break
        }
    }
}

let httpHandler: (HTTPRequest) throws -> HTTPResponse = { request in
    if request.method == "OPTIONS" {
        return HTTPResponse(status: 200, body: Data())
    }

    var parts = request.path.split(separator: "/").map(String.init)

    // Accept /api/... and /api/v1/... as the same base during early MVP.
    if parts.count >= 2 && parts[0] == "api" && parts[1] == "v1" {
        parts.remove(at: 1)
    }

    // Serve built WebClient (single-port LAN deploy). API/WS take precedence.
    if !(parts.first == "api") {
        if request.method == "GET" || request.method == "HEAD" {
            if let staticResponse = serveStatic(path: request.path) {
                if request.method == "HEAD" {
                    return HTTPResponse(status: staticResponse.status, contentType: staticResponse.contentType, body: Data())
                }
                return staticResponse
            }
        }
        if parts.first != "api" && parts.first != "ws" {
            return .error("not found", status: 404)
        }
    }

    if request.method == "GET" && parts == ["api", "health"] {
        struct Health: Codable { var ok: Bool; var root: String; var schemaVersion: Int; var apiVersion: Int }
        return try HTTPResponse.json(Health(ok: true, root: root.path, schemaVersion: 87, apiVersion: 1))
    }
    if request.method == "GET" && parts == ["api", "status"] {
        return try HTTPResponse.json(host.status())
    }
    if request.method == "GET" && parts == ["api", "games"] {
        return try HTTPResponse.json(host.listGames())
    }
    if request.method == "POST" && parts == ["api", "games"] {
        let body = try? JSONDecoder().decode(CreateGameRequest.self, from: request.body)
        let name = (body?.name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Nieuw spel"
        let difficulty = body?.difficulty ?? "laag"
        return try HTTPResponse.json(host.createGame(name: name, difficulty: difficulty))
    }
    if parts.count == 4 && parts[0] == "api" && parts[1] == "games" {
        let id = parts[2]
        let action = parts[3]
        if request.method == "POST" && action == "open" {
            let body = try? JSONDecoder().decode(OpenGameRequest.self, from: request.body)
            return try HTTPResponse.json(host.openGame(id: id, requestedSessionID: body?.sessionID))
        }
        if request.method == "GET" && action == "snapshot" {
            guard let sessionID = request.query["sessionID"], !sessionID.isEmpty else {
                return .error("sessionID required", status: 400)
            }
            return try HTTPResponse.json(host.snapshot(gameID: id, sessionID: sessionID))
        }
        if request.method == "GET" && action == "events" {
            guard let sessionID = request.query["sessionID"], !sessionID.isEmpty else {
                return .error("sessionID required", status: 400)
            }
            let limit = Int(request.query["limit"] ?? "50") ?? 50
            let cursorDay = request.query["cursorDay"].flatMap(Int.init)
            let cursorMinute = request.query["cursorMinuteOfDay"].flatMap(Int.init)
            let cursorID = request.query["cursorID"].flatMap(Int64.init)
            return try HTTPResponse.json(host.events(gameID: id, sessionID: sessionID, limit: limit, cursorDay: cursorDay, cursorMinuteOfDay: cursorMinute, cursorID: cursorID))
        }
        if request.method == "POST" && action == "close" {
            let body = try JSONDecoder().decode(SessionRequest.self, from: request.body)
            try host.closeGame(gameID: id, sessionID: body.sessionID)
            return try HTTPResponse.json(["ok": true])
        }
        if request.method == "POST" && action == "heartbeat" {
            let body = try JSONDecoder().decode(SessionRequest.self, from: request.body)
            return try HTTPResponse.json(host.heartbeat(gameID: id, sessionID: body.sessionID))
        }
        if request.method == "POST" && action == "advance" {
            let body = try JSONDecoder().decode(AdvanceRequest.self, from: request.body)
            return try HTTPResponse.json(host.advance(gameID: id, sessionID: body.sessionID, minutes: body.minutes))
        }
        if request.method == "POST" && action == "settings" {
            let body = try JSONDecoder().decode(SettingsRequest.self, from: request.body)
            return try HTTPResponse.json(host.updateSessionSettings(gameID: id, sessionID: body.sessionID, isPaused: body.isPaused, speed: body.speed))
        }
        if request.method == "POST" && action == "strictness" {
            struct StrictnessRequest: Codable { var sessionID: String; var level: String }
            let body = try JSONDecoder().decode(StrictnessRequest.self, from: request.body)
            return try HTTPResponse.json(host.setStrictness(gameID: id, sessionID: body.sessionID, level: body.level))
        }
        if request.method == "POST" && action == "command" {
            let body = try JSONDecoder().decode(CommandRequest.self, from: request.body)
            return try HTTPResponse.json(host.command(gameID: id, sessionID: body.sessionID, command: body.command))
        }
        if request.method == "POST" && action == "rename" {
            let body = try JSONDecoder().decode(RenameGameRequest.self, from: request.body)
            let name = body.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return .error("name required", status: 400) }
            return try HTTPResponse.json(host.renameGame(id: id, name: name))
        }
    }
    if parts.count == 3 && parts[0] == "api" && parts[1] == "games" && request.method == "DELETE" {
        let id = parts[2]
        try host.deleteGame(id: id)
        return try HTTPResponse.json(["ok": true])
    }
    if request.method == "GET" && (parts.isEmpty || parts == [""]) {
        return HTMLPage.response()
    }
    return .error("not found", status: 404)
}

enum HTMLPage {
    static func response() -> HTTPResponse {
        let html = """
        <!doctype html>
        <html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <title>A Perfect Little World - LAN</title>
        <style>body{font-family:system-ui;margin:24px;max-width:900px}button{margin:4px}li{margin:8px 0}.locked{color:#a33}</style>
        </head><body>
        <h1>A Perfect Little World (LAN)</h1>
        <p>Minimal server scaffold. API is available under <code>/api/*</code>.</p>
        <p><button onclick="loadGames()">Refresh games</button> <button onclick="createGame()">New game</button></p>
        <ul id="games"></ul>
        <pre id="status"></pre>
        <script>
        async function loadGames(){ const r=await fetch('/api/games'); const games=await r.json();
          const ul=document.getElementById('games'); ul.innerHTML='';
          games.forEach(g=>{ const li=document.createElement('li'); li.textContent=`${g.name} (day ${g.day}, pop ${g.population}) ${g.locked?'[locked]':''} `;
            const open=document.createElement('button'); open.textContent='Open'; open.onclick=()=>openGame(g.id);
            const del=document.createElement('button'); del.textContent='Delete'; del.onclick=()=>delGame(g.id);
            li.append(open,del); ul.appendChild(li); });
        }
        async function createGame(){ const name=prompt('Name','Nieuw spel'); if(!name) return;
          await fetch('/api/games',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name})}); loadGames(); }
        async function openGame(id){ const r=await fetch(`/api/games/${id}/open`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({})}); document.getElementById('status').textContent=JSON.stringify(await r.json(),null,2); loadGames(); }
        async function delGame(id){ if(!confirm('Delete game?')) return; await fetch(`/api/games/${id}`,{method:'DELETE'}); loadGames(); }
        loadGames();
        </script></body></html>
        """
        return HTTPResponse(status: 200, contentType: "text/html; charset=utf-8", body: Data(html.utf8))
    }
}

let signalQueue = DispatchQueue(label: "local.aplw.webhost.signals")
var sources: [DispatchSourceSignal] = []
for sig in [SIGINT, SIGTERM] {
    signal(sig, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: sig, queue: signalQueue)
    source.setEventHandler {
        print("Received signal \(sig), saving active games...")
        host.closeAll()
        Foundation.exit(0)
    }
    source.resume()
    sources.append(source)
}

var selectedPort = port
var startedServer: TinyHTTPServer?
for offset in 0..<20 {
    let candidate = port + UInt16(offset)
    let server = TinyHTTPServer(port: candidate, wsHandler: wsHandler, handler: httpHandler)
    do {
        try server.start()
        selectedPort = candidate
        startedServer = server
        if candidate != port {
            print("Requested port \(port) was unavailable; using fallback port \(candidate)")
        }
        break
    } catch {
        if offset == 19 {
            fputs("Failed to start server on ports \(port)-\(port + 19): \(error)\nSet APLW_WEB_PORT to another port.\n", stderr)
            Foundation.exit(1)
        }
    }
}
_ = startedServer
_ = selectedPort
dispatchMain()
