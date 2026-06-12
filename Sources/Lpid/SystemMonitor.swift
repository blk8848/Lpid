import Foundation
import Darwin

/// 系统监控：CPU / 内存 / 磁盘 / 网速
final class SystemMonitor {

    // MARK: - Public state

    private(set) var cpuUsage: Int = 0
    private(set) var memoryUsed: String = ""
    private(set) var memoryTotal: String = ""
    private(set) var diskFree: String = ""
    private(set) var netDown: String = ""   // 简短格式，如 "12KB/s"
    private(set) var netUp: String = ""
    private(set) var netDownRaw: String = "" // 长格式，用于菜单详情
    private(set) var netUpRaw: String = ""

    // MARK: - Private state for delta calculation

    private var prevCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    private var prevNetRx: UInt64 = 0
    private var prevNetTx: UInt64 = 0
    private var prevNetTime: Date?

    // MARK: - Refresh

    func refresh() {
        cpuUsage = calcCPU()
        (memoryUsed, memoryTotal) = calcMemory()
        diskFree = calcDisk()
        (netDown, netUp, netDownRaw, netUpRaw) = calcNetSpeed()
    }

    // MARK: - CPU

    private func calcCPU() -> Int {
        var size = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info()

        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &size)
            }
        }

        guard result == KERN_SUCCESS else { return 0 }

        let user   = UInt64(info.cpu_ticks.0)  // CPU_STATE_USER
        let system = UInt64(info.cpu_ticks.1)  // CPU_STATE_SYSTEM
        let idle   = UInt64(info.cpu_ticks.2)  // CPU_STATE_IDLE
        let nice   = UInt64(info.cpu_ticks.3)  // CPU_STATE_NICE

        defer {
            prevCPUTicks = (user, system, idle, nice)
        }

        guard let prev = prevCPUTicks else { return 0 }

        let dUser   = user - prev.user
        let dSystem = system - prev.system
        let dIdle   = idle - prev.idle
        let dNice   = nice - prev.nice

        let total = dUser + dSystem + dIdle + dNice
        guard total > 0 else { return 0 }

        let used = dUser + dSystem + dNice
        return Int((Double(used) / Double(total)) * 100.0)
    }

    // MARK: - Memory

    private func calcMemory() -> (used: String, total: String) {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        let totalStr = formatBytes(totalBytes)

        var vmStat = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)

        let result = withUnsafeMutablePointer(to: &vmStat) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return ("N/A", totalStr)
        }

        let pageSize = UInt64(vm_page_size)
        let usedBytes = UInt64(vmStat.active_count + vmStat.wire_count) * pageSize

        return (formatBytes(usedBytes), totalStr)
    }

    // MARK: - Disk

    private func calcDisk() -> String {
        let url = URL(fileURLWithPath: "/")
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let capacity = values.volumeAvailableCapacityForImportantUsage {
            return formatBytes(UInt64(capacity))
        }
        return "N/A"
    }

    // MARK: - Network Speed

    private func calcNetSpeed() -> (downShort: String, upShort: String,
                                     downRaw: String, upRaw: String) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else {
            return ("0B/s", "0B/s", "0 B/s", "0 B/s")
        }
        defer { freeifaddrs(ifaddr) }

        var rxTotal: UInt64 = 0
        var txTotal: UInt64 = 0

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while ptr != nil {
            let name = String(cString: ptr!.pointee.ifa_name)
            // 只统计物理网卡 en0 (Wi-Fi) / en1…enX (以太网)
            if name.hasPrefix("en") {
                let data = ptr!.pointee.ifa_data?.assumingMemoryBound(to: if_data.self)
                if let d = data {
                    rxTotal += UInt64(d.pointee.ifi_ibytes)
                    txTotal += UInt64(d.pointee.ifi_obytes)
                }
            }
            ptr = ptr!.pointee.ifa_next
        }

        let now = Date()
        var downSpeed: Double = 0
        var upSpeed: Double = 0

        if let prevTime = prevNetTime {
            let interval = now.timeIntervalSince(prevTime)
            if interval > 0 {
                downSpeed = rxTotal >= prevNetRx
                    ? Double(rxTotal - prevNetRx) / interval
                    : Double(UInt64.max - prevNetRx + rxTotal + 1) / interval
                upSpeed = txTotal >= prevNetTx
                    ? Double(txTotal - prevNetTx) / interval
                    : Double(UInt64.max - prevNetTx + txTotal + 1) / interval
            }
        }

        prevNetRx = rxTotal
        prevNetTx = txTotal
        prevNetTime = now

        let downShort = formatSpeedCompact(downSpeed)
        let upShort   = formatSpeedCompact(upSpeed)
        let downRaw   = formatSpeed(downSpeed)
        let upRaw     = formatSpeed(upSpeed)

        return (downShort, upShort, downRaw, upRaw)
    }

    // MARK: - Formatting

    private func formatBytes(_ bytes: UInt64) -> String {
        if bytes >= 1_073_741_824 {
            return String(format: "%.1f GB", Double(bytes) / 1_073_741_824)
        } else if bytes >= 1_048_576 {
            return String(format: "%.1f MB", Double(bytes) / 1_048_576)
        } else if bytes >= 1_024 {
            return String(format: "%.1f KB", Double(bytes) / 1_024)
        } else {
            return "\(bytes) B"
        }
    }

    /// 简短速度格式，用于状态栏（如 "12KB/s"）
    private func formatSpeedCompact(_ bps: Double) -> String {
        if bps >= 1_048_576 {
            return String(format: "%.0fMB/s", bps / 1_048_576)
        } else if bps >= 1_024 {
            return String(format: "%.0fKB/s", bps / 1_024)
        } else {
            return String(format: "%.0fB/s", bps)
        }
    }

    /// 详细速度格式，用于菜单内显示
    private func formatSpeed(_ bps: Double) -> String {
        if bps >= 1_048_576 {
            return String(format: "%.1f MB/s", bps / 1_048_576)
        } else if bps >= 1_024 {
            return String(format: "%.0f KB/s", bps / 1_024)
        } else {
            return String(format: "%.0f B/s", bps)
        }
    }
}
