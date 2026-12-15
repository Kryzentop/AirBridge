import Darwin
import Foundation
import SystemConfiguration

enum NetworkUtils {
    struct InterfaceAddress: Sendable, Hashable {
        let name: String
        let ip: String
    }

    /// Detects the active local-network IPv4 address, preferring en0 / en1 / en*.
    static func localIPv4Address() -> String? {
        let candidates = allLANIPv4Addresses()
        return candidates.first?.ip
    }

    /// Returns all active non-loopback, non-link-local IPv4 addresses sorted by LAN priority.
    static func allLANIPv4Addresses() -> [InterfaceAddress] {
        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let firstAddr = ifaddrPointer else {
            return []
        }
        defer { freeifaddrs(ifaddrPointer) }

        var results: [InterfaceAddress] = []
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr

        while let current = cursor {
            let interface = current.pointee
            cursor = interface.ifa_next

            let flags = Int32(interface.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            guard isUp, isRunning, !isLoopback,
                  let addr = interface.ifa_addr,
                  addr.pointee.sa_family == UInt8(AF_INET),
                  let namePtr = interface.ifa_name else {
                continue
            }

            let name = String(cString: namePtr)
            if isIgnoredInterface(name) {
                continue
            }

            var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                addr,
                socklen_t(addr.pointee.sa_len),
                &hostBuffer,
                socklen_t(hostBuffer.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            guard result == 0 else { continue }

            let ip = hostBuffer.withUnsafeBufferPointer { ptr -> String in
                guard let base = ptr.baseAddress else { return "" }
                return String(cString: base)
            }

            guard !ip.isEmpty,
                  !ip.hasPrefix("127."),
                  !ip.hasPrefix("169.254.") else {
                continue
            }

            results.append(InterfaceAddress(name: name, ip: ip))
        }

        return results.sorted { lhs, rhs in
            let leftRank = interfacePriority(lhs.name, ip: lhs.ip)
            let rightRank = interfacePriority(rhs.name, ip: rhs.ip)
            if leftRank != rightRank {
                return leftRank < rightRank
            }
            return lhs.name < rhs.name
        }
    }

    /// Returns the friendly macOS computer name without triggering DNS lookups.
    static func deviceName() -> String {
        if let name = SCDynamicStoreCopyComputerName(nil, nil) as String?,
           !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        let host = ProcessInfo.processInfo.hostName
        return host.replacingOccurrences(of: ".local", with: "")
    }

    private static func isIgnoredInterface(_ name: String) -> Bool {
        let ignoredPrefixes = ["lo", "utun", "awdl", "llw", "anpi", "ap", "pdp_ip", "ipsec", "gif", "stf"]
        return ignoredPrefixes.contains { name.hasPrefix($0) }
    }

    private static func interfacePriority(_ name: String, ip: String) -> Int {
        let isPrivate = isRFC1918(ip)
        let privateBonus = isPrivate ? 0 : 100

        if name == "en0" { return 0 + privateBonus }
        if name == "en1" { return 1 + privateBonus }
        if name.hasPrefix("en") { return 2 + privateBonus }
        if name.hasPrefix("bridge") { return 5 + privateBonus }
        return 10 + privateBonus
    }

    private static func isRFC1918(_ ip: String) -> Bool {
        if ip.hasPrefix("192.168.") || ip.hasPrefix("10.") {
            return true
        }
        if ip.hasPrefix("172.") {
            let parts = ip.split(separator: ".")
            if parts.count == 4, let second = Int(parts[1]), (16...31).contains(second) {
                return true
            }
        }
        return false
    }
}
