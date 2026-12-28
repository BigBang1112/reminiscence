// Place in the game code that is only read, to find out where the game keeps something
class GameCode
{
    private uint64 m_address = 0;
    private string m_pattern;

    GameCode(const string &in pattern)
    {
        m_pattern = pattern;
    }

    bool Find()
    {
        if (m_address == 0) {
            m_address = Dev::FindPattern(m_pattern);
        }

        return m_address != 0;
    }

    uint ReadUInt8(uint offset)
    {
        return Dev::ReadUInt8(m_address + offset);
    }

    uint ReadUInt32(uint offset)
    {
        return Dev::ReadUInt32(m_address + offset);
    }

    // Instructions refer to other places by the distance from their end, which is right after these 4 bytes
    uint64 ReadAddress(uint offset)
    {
        return m_address + offset + 4 + Dev::ReadInt32(m_address + offset);
    }
}
