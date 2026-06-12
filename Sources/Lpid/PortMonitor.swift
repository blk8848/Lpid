import Foundation
import Darwin

// proc_pidpath 在 Swift 中需显式桥接
@_silgen_name("proc_pidpath")
func proc_pidpath(_ pid: Int32, _ buffer: UnsafeMutablePointer<CChar>?, _ buffersize: UInt32) -> Int32

/// 端口进程信息
struct PortInfo {
    let port: Int
    let pid: Int
    let processName: String
    let processPath: String
}

/// 通过 lsof 获取当前对外监听端口及对应进程
final class PortMonitor {
    private(set) var ports: [PortInfo] = []

    func refresh() {
        var result: [PortInfo] = []

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        // -iTCP: TCP sockets
        // -sTCP:LISTEN: only listening
        // -n: no hostname resolution
        // -P: no port name resolution
        // -F pcn: machine-parseable output (pid, command, name)
        task.arguments = ["-iTCP", "-sTCP:LISTEN", "-n", "-P", "-F", "pcn"]

        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice

        do {
            try task.run()
            task.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else {
                ports = []
                return
            }

            // 解析 lsof -F 输出:
            // p<PID>   — 进程 ID
            // c<NAME>  — 命令名
            // n<ADDR>  — 地址:端口
            var currentPid: Int?
            var currentCommand: String?

            for line in output.components(separatedBy: "\n") {
                guard !line.isEmpty else { continue }
                let prefix = line.first!
                let value = String(line.dropFirst())

                switch prefix {
                case "p":
                    currentPid = Int(value)
                    currentCommand = nil
                case "c":
                    currentCommand = value
                case "n":
                    if let pid = currentPid, let cmd = currentCommand {
                        if let port = extractPort(from: value) {
                            let path = Self.processPath(for: pid)
                            result.append(PortInfo(
                                port: port,
                                pid: pid,
                                processName: cmd,
                                processPath: path
                            ))
                        }
                    }
                default:
                    break
                }
            }
        } catch {
            // lsof 执行失败时返回空
        }

        // 去重并排序
        var seen = Set<String>()
        result = result.filter { seen.insert("\($0.port)-\($0.pid)").inserted }
        ports = result.sorted { $0.port < $1.port }
    }

    // MARK: - Helpers

    /// 从地址字符串中提取端口号，如 "*:8080" → 8080
    private func extractPort(from address: String) -> Int? {
        // 去掉 IPv6 的方括号, 如 "[::1]:8080" → "::1:8080" 不好解析
        // 取最后一个冒号后的部分作为端口
        guard let lastColon = address.lastIndex(of: ":") else { return nil }
        let portStr = address[address.index(after: lastColon)...]
        return Int(portStr)
    }

    /// 通过 PID 获取进程完整路径
    static func processPath(for pid: Int) -> String {
        let pathBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let len = pathBuffer.withUnsafeBufferPointer {
            proc_pidpath(Int32(pid), UnsafeMutablePointer(mutating: $0.baseAddress), UInt32(MAXPATHLEN))
        }
        if len > 0 {
            return String(cString: pathBuffer)
        }
        return "(无权限访问)"
    }
}
