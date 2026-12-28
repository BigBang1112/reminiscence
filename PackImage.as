// Pack image of a title, which is the first file that the title gives to its station and box case.
//
// The game counts how many times a file is used, and only deletes unused files when it unloads a title pack.
// Both counts change together with the file, the same way as in CSystemFid_CRef::SetFid.
class PackImage
{
    // Offset of the count in CSystemFid
    private uint m_useCountOffset = 0x22;

    // Where the title keeps the pointer to the file, 0 when the title has no pack image
    private uint64 m_address = 0;

    PackImage(CGameManiaTitle@ title, uint filesOffset)
    {
        if (title is null || title.SkinnedBoxCase is null) {
            return;
        }

        // The pointer to the files is followed by their count
        if (Dev::GetOffsetUint32(title.SkinnedBoxCase, filesOffset + 8) > 0) {
            m_address = Dev::GetOffsetUint64(title.SkinnedBoxCase, filesOffset);
        }
    }

    uint64 GetAddress()
    {
        return m_address;
    }

    uint64 GetFile()
    {
        if (m_address == 0) {
            return 0;
        }

        return Dev::ReadUInt64(m_address);
    }

    // The file has to be used by another title already, or have been in this one before. The first use
    // of a file would have to update its folders as well.
    void SetFile(uint64 file)
    {
        uint64 previousFile = GetFile();

        ChangeUseCount(file, 1);
        Dev::Write(m_address, file);
        ChangeUseCount(previousFile, -1);
    }

    private void ChangeUseCount(uint64 file, int change)
    {
        Dev::Write(file + m_useCountOffset, int16(Dev::ReadInt16(file + m_useCountOffset) + change));
    }
}
