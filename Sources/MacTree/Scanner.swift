import Foundation

final class Node: @unchecked Sendable {
    /// File name; the scan root holds its full path instead (see `name`).
    private let component: String
    var size: Int64
    let isDir: Bool
    /// Files and folders inside this one, at any depth.
    var items: Int32 = 0
    /// Seconds since 1970; for a folder, the newest change anywhere inside it.
    var modified: UInt32 = 0
    var children: [Node] = []
    /// macOS refused to list this folder (permissions or privacy protection).
    var unreadable = false
    weak var parent: Node?

    init(component: String, size: Int64, isDir: Bool, parent: Node?) {
        self.component = component
        self.size = size
        self.isDir = isDir
        self.parent = parent
    }

    var name: String {
        parent == nil ? (component as NSString).lastPathComponent : component
    }

    /// Built on demand: storing a URL per node is slow and memory hungry.
    var path: String {
        guard let parent = parent else { return component }
        let base = parent.path
        return base.hasSuffix("/") ? base + component : base + "/" + component
    }

    var url: URL { URL(fileURLWithPath: path, isDirectory: isDir) }

    /// Chain from the scan root down to this node.
    var ancestry: [Node] {
        var chain: [Node] = []
        var n: Node? = self
        while let c = n { chain.append(c); n = c.parent }
        return chain.reversed()
    }
}

/// Parallel directory walker built on getattrlistbulk(2), which returns names and
/// sizes for many entries per system call.
final class DiskScanner: @unchecked Sendable {
    private struct Job { let node: Node; let path: String }
    private struct FileKey: Hashable { let dev: Int32; let id: UInt64 }

    private static let dataVolume = "/System/Volumes/Data"

    private let lock = NSLock()
    private var _items = 0
    private var _cancelled = false

    // Work queue, guarded by `queue`.
    private let queue = NSCondition()
    private var pending: [Job] = []
    private var busy = 0
    private var directories: [Node] = []

    private var seenHardLinks = Set<FileKey>()
    private var skipped = Set<String>()

    var itemCount: Int { lock.lock(); defer { lock.unlock() }; return _items }
    var cancelled: Bool { lock.lock(); defer { lock.unlock() }; return _cancelled }
    func cancel() { lock.lock(); _cancelled = true; lock.unlock() }
    private func bump(_ n: Int) { lock.lock(); _items += n; lock.unlock() }

    /// Paths that are another view of files reached elsewhere, or not disk usage.
    private static func skipList(for rootPath: String) -> Set<String> {
        var skip: Set<String> = ["/.nofollow", "/.resolve", "/.vol", "/dev", "/Network",
                                 "/Volumes", "/private/var/vm"]
        // Firmlinked folders (/Users, /Applications, ...) also appear under the data volume.
        if !rootPath.hasPrefix(dataVolume),
           let table = try? String(contentsOfFile: "/usr/share/firmlinks", encoding: .utf8) {
            for line in table.split(separator: "\n") {
                if let target = line.split(separator: "\t").last {
                    skip.insert("\(dataVolume)/\(target)")
                }
            }
        }
        skip.remove(rootPath)
        return skip
    }

    func scan(_ url: URL) -> Node {
        let rootPath = url.path
        let root = Node(component: rootPath, size: 0, isDir: true, parent: nil)
        skipped = Self.skipList(for: rootPath)
        pending = [Job(node: root, path: rootPath)]
        directories = [root]

        let workers = max(4, ProcessInfo.processInfo.activeProcessorCount)
        let group = DispatchGroup()
        for _ in 0..<workers {
            group.enter()
            let t = Thread { self.work(); group.leave() }
            t.qualityOfService = .userInitiated
            t.start()
        }
        group.wait()

        // A few system files carry dates centuries ahead; don't let those date whole folders.
        let latest = UInt32(clamping: Int(Date().timeIntervalSince1970) + 86_400)

        // A folder is always listed before its subfolders, so reverse order sums bottom-up.
        for dir in directories.reversed() {
            for c in dir.children {
                dir.size += c.size
                dir.items += c.items + 1
                if c.modified <= latest { dir.modified = max(dir.modified, c.modified) }
            }
            dir.children.sort { $0.size > $1.size }
        }
        directories = []
        seenHardLinks = []
        return root
    }

    private func work() {
        let capacity = 256 * 1024
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 8)
        defer { buffer.deallocate() }

        while true {
            queue.lock()
            while pending.isEmpty && busy > 0 { queue.wait() }
            guard let job = pending.popLast() else {
                queue.broadcast()
                queue.unlock()
                return
            }
            busy += 1
            queue.unlock()

            let subdirs = cancelled ? [] : list(job, buffer, capacity)

            queue.lock()
            for sub in subdirs { directories.append(sub.node) }
            pending.append(contentsOf: subdirs)
            busy -= 1
            queue.broadcast()
            queue.unlock()
        }
    }

    /// Fills `job.node.children` and returns the subfolders still to be listed.
    private func list(_ job: Job, _ buffer: UnsafeMutableRawPointer, _ capacity: Int) -> [Job] {
        let fd = open(job.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        if fd < 0 {
            job.node.unreadable = errno == EACCES || errno == EPERM
            return []
        }
        defer { close(fd) }

        var request = attrlist()
        request.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        request.commonattr = attrgroup_t(ATTR_CMN_RETURNED_ATTRS) | attrgroup_t(ATTR_CMN_ERROR)
            | attrgroup_t(ATTR_CMN_NAME) | attrgroup_t(ATTR_CMN_DEVID)
            | attrgroup_t(ATTR_CMN_OBJTYPE) | attrgroup_t(ATTR_CMN_MODTIME) | attrgroup_t(ATTR_CMN_FILEID)
        request.dirattr = attrgroup_t(ATTR_DIR_MOUNTSTATUS)
        request.fileattr = attrgroup_t(ATTR_FILE_LINKCOUNT) | attrgroup_t(ATTR_FILE_ALLOCSIZE)

        let prefix = job.path.hasSuffix("/") ? job.path : job.path + "/"
        var subdirs: [Job] = []

        while !cancelled {
            let count = getattrlistbulk(fd, &request, buffer, capacity, 0)
            if count <= 0 { break }
            var entry = buffer
            for _ in 0..<count {
                let length = entry.loadUnaligned(as: UInt32.self)
                defer { entry += Int(length) }

                // Layout: length, returned-attribute set, then each returned value in order.
                var field = entry + 4
                let returned = field.loadUnaligned(as: attribute_set_t.self)
                field += MemoryLayout<attribute_set_t>.size

                func read<T>(_ type: T.Type) -> T {
                    let value = field.loadUnaligned(as: T.self)
                    field += MemoryLayout<T>.size
                    return value
                }
                func has(_ group: attrgroup_t, _ bit: Int32) -> Bool { group & attrgroup_t(bitPattern: bit) != 0 }

                if has(returned.commonattr, ATTR_CMN_ERROR), read(UInt32.self) != 0 { continue }
                guard has(returned.commonattr, ATTR_CMN_NAME) else { continue }
                let nameField = field
                let nameRef = read(attrreference_t.self)
                let name = String(cString: (nameField + Int(nameRef.attr_dataoffset))
                    .assumingMemoryBound(to: CChar.self))
                let dev = has(returned.commonattr, ATTR_CMN_DEVID) ? read(Int32.self) : 0
                let type = has(returned.commonattr, ATTR_CMN_OBJTYPE) ? read(UInt32.self) : 0
                let seconds = has(returned.commonattr, ATTR_CMN_MODTIME) ? read(timespec.self).tv_sec : 0
                let modified = UInt32(exactly: seconds) ?? 0
                let fileID = has(returned.commonattr, ATTR_CMN_FILEID) ? read(UInt64.self) : 0

                if type == VLNK.rawValue { continue }

                if type == VDIR.rawValue {
                    let mount = has(returned.dirattr, ATTR_DIR_MOUNTSTATUS) ? read(UInt32.self) : 0
                    let path = prefix + name
                    if skipped.contains(path) { continue }
                    // Other volumes are skipped; the data volume is where the user's files live.
                    if mount & UInt32(DIR_MNTSTATUS_MNTPOINT) != 0 && path != Self.dataVolume { continue }
                    let child = Node(component: name, size: 0, isDir: true, parent: job.node)
                    child.modified = modified
                    job.node.children.append(child)
                    subdirs.append(Job(node: child, path: path))
                } else {
                    let links = has(returned.fileattr, UInt32(ATTR_FILE_LINKCOUNT).asInt32) ? read(UInt32.self) : 1
                    var size = has(returned.fileattr, UInt32(ATTR_FILE_ALLOCSIZE).asInt32) ? read(Int64.self) : 0
                    if links > 1 && !claim(FileKey(dev: dev, id: fileID)) { size = 0 }
                    let file = Node(component: name, size: size, isDir: false, parent: job.node)
                    file.modified = modified
                    job.node.children.append(file)
                }
            }
            bump(Int(count))
        }
        return subdirs
    }

    /// True the first time a hard-linked file is seen, so its blocks are counted once.
    private func claim(_ key: FileKey) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return seenHardLinks.insert(key).inserted
    }
}

private extension UInt32 {
    var asInt32: Int32 { Int32(bitPattern: self) }
}
