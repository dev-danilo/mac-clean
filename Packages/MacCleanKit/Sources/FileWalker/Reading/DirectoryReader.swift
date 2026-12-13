import Darwin

enum DirectoryReader {
    private static let bufferSize = 128 * 1024

    private static let commonAttributes = attrgroup_t(truncatingIfNeeded: ATTR_CMN_RETURNED_ATTRS)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_NAME)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_DEVID)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_OBJTYPE)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_MODTIME)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_ACCTIME)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_FLAGS)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_FILEID)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_ADDEDTIME)
        | attrgroup_t(truncatingIfNeeded: ATTR_CMN_ERROR)

    private static let directoryAttributes = attrgroup_t(truncatingIfNeeded: ATTR_DIR_MOUNTSTATUS)
        | attrgroup_t(truncatingIfNeeded: ATTR_DIR_ALLOCSIZE)

    private static let fileAttributes = attrgroup_t(truncatingIfNeeded: ATTR_FILE_LINKCOUNT)
        | attrgroup_t(truncatingIfNeeded: ATTR_FILE_ALLOCSIZE)
        | attrgroup_t(truncatingIfNeeded: ATTR_FILE_DATALENGTH)

    static func read(_ path: String) -> DirectoryListing? {
        let descriptor = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else { return nil }
        defer { close(descriptor) }

        var request = attrlist()
        request.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        request.commonattr = commonAttributes
        request.dirattr = directoryAttributes
        request.fileattr = fileAttributes

        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: bufferSize, alignment: 8)
        defer { buffer.deallocate() }

        var listing = DirectoryListing()
        while true {
            let count = getattrlistbulk(descriptor, &request, buffer.baseAddress, buffer.count, UInt64(FSOPT_PACK_INVAL_ATTRS))
            if count == 0 {
                return listing
            }
            if count < 0 {
                if errno == EINTR {
                    continue
                }
                if listing.entries.isEmpty && listing.unreadableEntries == 0 {
                    return nil
                }
                listing.wasInterrupted = true
                return listing
            }
            var entryStart = 0
            for _ in 0..<count {
                let entry = UnsafeRawPointer(buffer.baseAddress! + entryStart)
                entryStart += Int(entry.loadUnaligned(as: UInt32.self))
                parse(entry, into: &listing)
            }
        }
    }

    private static func parse(_ entry: UnsafeRawPointer, into listing: inout DirectoryListing) {
        var cursor = AttributeCursor(entry)
        _ = cursor.read(UInt32.self)
        let returned = cursor.read(attribute_set_t.self)
        let error = cursor.read(UInt32.self)
        let nameField = cursor.position
        let nameReference = cursor.read(attrreference_t.self)
        let device = cursor.read(Int32.self)
        let kind = kind(of: cursor.read(UInt32.self))
        let modified = cursor.readSeconds()
        let accessed = cursor.readSeconds()
        let flags = cursor.read(UInt32.self)
        let fileID = cursor.read(UInt64.self)
        let added = cursor.readSeconds()

        guard error == 0, isSet(ATTR_CMN_NAME, in: returned.commonattr) else {
            listing.unreadableEntries += 1
            return
        }

        let attributes: EntryAttributes
        var isMountPoint = false
        if kind == .directory {
            let mountStatus = cursor.read(UInt32.self)
            let allocated = cursor.read(Int64.self)
            isMountPoint = isSet(ATTR_DIR_MOUNTSTATUS, in: returned.dirattr) && mountStatus & UInt32(DIR_MNTSTATUS_MNTPOINT) != 0
            attributes = EntryAttributes(
                kind: kind,
                allocatedSize: isSet(ATTR_DIR_ALLOCSIZE, in: returned.dirattr) ? UInt64(clamping: allocated) : 0,
                logicalSize: 0,
                linkCount: 1,
                flags: flags,
                modifiedSeconds: modified,
                accessedSeconds: accessed,
                addedSeconds: isSet(ATTR_CMN_ADDEDTIME, in: returned.commonattr) ? added : 0
            )
        } else {
            let linkCount = cursor.read(UInt32.self)
            let allocated = cursor.read(Int64.self)
            let logical = cursor.read(Int64.self)
            attributes = EntryAttributes(
                kind: kind,
                allocatedSize: isSet(ATTR_FILE_ALLOCSIZE, in: returned.fileattr) ? UInt64(clamping: allocated) : 0,
                logicalSize: isSet(ATTR_FILE_DATALENGTH, in: returned.fileattr) ? UInt64(clamping: logical) : 0,
                linkCount: isSet(ATTR_FILE_LINKCOUNT, in: returned.fileattr) ? linkCount : 1,
                flags: flags,
                modifiedSeconds: modified,
                accessedSeconds: accessed,
                addedSeconds: isSet(ATTR_CMN_ADDEDTIME, in: returned.commonattr) ? added : 0
            )
        }

        let nameLength = max(Int(nameReference.attr_length) - 1, 0)
        let nameStart = listing.names.count
        listing.names.append(contentsOf: UnsafeRawBufferPointer(start: nameField + Int(nameReference.attr_dataoffset), count: nameLength))
        listing.entries.append(RawEntry(
            nameStart: nameStart,
            nameLength: nameLength,
            attributes: attributes,
            device: device,
            fileID: fileID,
            isMountPoint: isMountPoint
        ))
    }

    private static func isSet(_ attribute: some BinaryInteger, in group: attrgroup_t) -> Bool {
        group & attrgroup_t(truncatingIfNeeded: attribute) != 0
    }

    private static func kind(of objectType: UInt32) -> EntryKind {
        switch objectType {
        case UInt32(VREG.rawValue): .file
        case UInt32(VDIR.rawValue): .directory
        case UInt32(VLNK.rawValue): .symbolicLink
        default: .other
        }
    }
}
