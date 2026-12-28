// The menu needs the pointer to the file. Preloading the file would be the easy way to get it, but that also loads the
// replay, and the game expects to do that itself. The pointer is read from the file list of the folder instead.

const string c_replayFileName = "menubg.replay.gbx";

// Offset of the length in a buffer, after the pointer to its elements
const uint c_bufferLengthOffset = 0x8;
const uint c_pointerSize = 0x8;

// Returns the pointer to the replay file, or 0 when the built-in title doesn't have one
uint64 FindReplayFile(const string &in builtInTitleId)
{
    auto folder = Fids::GetGameFolder("GameData/Menu/TitlesMedia/" + builtInTitleId);

    if (folder is null) {
        warn("The game has no files for the built-in title " + builtInTitleId + ".");
        return 0;
    }

    for (uint i = 0; i < folder.Leaves.Length; i++) {
        auto file = folder.Leaves[i];

        if (file !is null && string(file.FileName).ToLower() == c_replayFileName) {
            return GetFilePointer(folder, i);
        }
    }

    warn("The game has no background replay for the built-in title " + builtInTitleId + ".");

    return 0;
}

uint64 GetFilePointer(CSystemFidsFolder@ folder, uint index)
{
    auto member = Reflection::GetType("CSystemFids").GetMember("Leaves");

    if (member is null) {
        warn("The list of files in a folder wasn't found. Check for a newer version of the plugin.");
        return 0;
    }

    uint offset = member.Offset;

    // A wrong offset would give the menu a pointer to something else
    if (offset == 0 || offset >= 0x400 || Dev::GetOffsetUint32(folder, offset + c_bufferLengthOffset) != folder.Leaves.Length) {
        warn("The list of files in a folder isn't where it was expected. Check for a newer version of the plugin.");
        return 0;
    }

    return Dev::ReadUInt64(Dev::GetOffsetUint64(folder, offset) + index * c_pointerSize);
}
