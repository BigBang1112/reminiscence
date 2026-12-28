// Official titles are title packs since ManiaPlanet 4, such as TMStadium@nadeo, and their stations have a still
// image. The titles from ManiaPlanet 3 which they are based on, such as TMStadium, are still built into the game,
// and some of them have a video as the pack image.
//
// Stations can still play videos. The game even plays and pauses them when a station gets or loses focus, so it's
// enough to give the title pack the pack image of its built-in title, and let the menu draw the stations again.
// No game code is changed.

// CGameManiaTitle::GetScreenshotFid:
// mov rax, [rcx+SkinnedBoxCase] / test rax, rax / jz / mov rax, [rax+files] / test rax, rax / jz /
// mov rax, [rax] / ret / xor eax, eax / ret
GameCode@ g_packImageCode = GameCode(
    "48 8B 81 ?? ?? ?? ?? 48 85 C0 74 0D 48 8B 40 ?? 48 85 C0 74 04 48 8B 00 C3 33 C0 C3");
const uint c_filesOffsetPosition = 15;

// CGameManiaPlanetMenuStations::ForceRedraw:
// mov [rcx+redrawStations], 1 / mov [rcx+redrawBoxCases], 1 / add rcx, action / jmp Clear
GameCode@ g_redrawCode = GameCode(
    "C7 81 ?? ?? ?? ?? 01 00 00 00 C7 81 ?? ?? ?? ?? 01 00 00 00 48 81 C1 ?? ?? ?? ?? E9");
const uint c_redrawStationsPosition = 2;
const uint c_redrawBoxCasesPosition = 12;

// Offset of the file that a nod was loaded from in CMwNod
const uint c_nodFileOffset = 0x8;

// Pack image that was replaced with a video
class StationVideo
{
    uint64 m_address;
    uint64 m_originalFile;
    uint64 m_videoFile;
}

array<StationVideo@> g_stationVideos;
bool g_isStationVideosApplied = false;

void ApplyStationVideos()
{
    if (g_isStationVideosApplied) {
        return;
    }

    if (!g_packImageCode.Find() || !g_redrawCode.Find() || !g_openedStationCode.Find()) {
        warn("Station videos weren't applied, because the game code for stations wasn't found. Check for a newer version of the plugin.");
        return;
    }

    g_isStationVideosApplied = true;
}

// Titles are missing until the game loads the profile, and can be recreated later
void UpdateStationVideos()
{
    if (!g_isStationVideosApplied) {
        return;
    }

    auto app = cast<CGameManiaPlanet>(GetApp());
    bool isAnyChanged = false;

    for (uint i = 0; i < app.ManiaTitles.Length; i++) {
        auto title = app.ManiaTitles[i];

        if (!IsWanted(title, Feature::StationVideo)) {
            if (RevertStationVideo(title)) {
                isAnyChanged = true;

                print("Station video of " + title.TitleId + " reverted.");
            }
        } else if (ApplyStationVideo(app, title)) {
            isAnyChanged = true;

            print("Station video of " + title.TitleId + " applied.");
        }
    }

    if (isAnyChanged) {
        RedrawStations(app);
    }
}

void RevertStationVideos()
{
    if (!g_isStationVideosApplied) {
        return;
    }

    g_isStationVideosApplied = false;

    auto app = cast<CGameManiaPlanet>(GetApp());

    if (app !is null) {
        bool isAnyReverted = RevertOpenedStation(app);

        // Goes through the current titles, because the game could have deleted the ones from before
        for (uint i = 0; i < app.ManiaTitles.Length; i++) {
            auto title = app.ManiaTitles[i];

            if (RevertStationVideo(title)) {
                isAnyReverted = true;

                print("Station video of " + title.TitleId + " reverted.");
            }
        }

        if (isAnyReverted) {
            RedrawStations(app);
        }
    }

    g_stationVideos.RemoveRange(0, g_stationVideos.Length);
}

// Returns false when the title already has the video, or when there's no video for it
bool ApplyStationVideo(CGameManiaPlanet@ app, CGameManiaTitle@ title)
{
    if (title is null) {
        return false;
    }

    uint filesOffset = g_packImageCode.ReadUInt8(c_filesOffsetPosition);

    PackImage image(title, filesOffset);
    PackImage builtInImage(FindTitle(app, title.BaseTitleId), filesOffset);

    uint64 originalFile = image.GetFile();
    uint64 builtInFile = builtInImage.GetFile();

    if (originalFile == 0 || builtInFile == 0 || originalFile == builtInFile) {
        return false;
    }

    // Without a video, the still image of the title pack stays
    if (LoadVideo(title.BaseTitleId) != builtInFile) {
        return false;
    }

    image.SetFile(builtInFile);
    RememberStationVideo(image.GetAddress(), originalFile, builtInFile);

    return true;
}

bool RevertStationVideo(CGameManiaTitle@ title)
{
    if (title is null) {
        return false;
    }

    PackImage image(title, g_packImageCode.ReadUInt8(c_filesOffsetPosition));
    auto video = FindStationVideo(image.GetAddress());

    if (video is null || image.GetFile() != video.m_videoFile) {
        return false;
    }

    image.SetFile(video.m_originalFile);

    return true;
}

CGameManiaTitle@ FindTitle(CGameManiaPlanet@ app, const string &in titleId)
{
    for (uint i = 0; i < app.ManiaTitles.Length; i++) {
        auto title = app.ManiaTitles[i];

        if (title !is null && string(title.TitleId) == titleId) {
            return title;
        }
    }

    return null;
}

// Returns null when the built-in title has a still image. Only TMStadium and SMStorm have a video.
CSystemFidFile@ FindVideo(const string &in builtInTitleId)
{
    auto folder = Fids::GetGameFolder("GameData/Menu/TitlesMedia/" + builtInTitleId);

    if (folder is null) {
        return null;
    }

    for (uint i = 0; i < folder.Leaves.Length; i++) {
        auto file = folder.Leaves[i];

        if (file !is null && string(file.FileName).ToLower() == "packimage.webm") {
            return file;
        }
    }

    return null;
}

// Returns the pointer to the video file, or 0 when the built-in title doesn't have a video
uint64 LoadVideo(const string &in builtInTitleId)
{
    auto file = FindVideo(builtInTitleId);

    if (file is null) {
        return 0;
    }

    auto video = cast<CPlugFileVideo>(Fids::Preload(file));

    if (video is null) {
        return 0;
    }

    return Dev::GetOffsetUint64(video, c_nodFileOffset);
}

void RememberStationVideo(uint64 address, uint64 originalFile, uint64 videoFile)
{
    auto video = FindStationVideo(address);

    if (video is null) {
        @video = StationVideo();
        video.m_address = address;
        g_stationVideos.InsertLast(video);
    }

    video.m_originalFile = originalFile;
    video.m_videoFile = videoFile;
}

StationVideo@ FindStationVideo(uint64 address)
{
    for (uint i = 0; i < g_stationVideos.Length; i++) {
        if (g_stationVideos[i].m_address == address) {
            return g_stationVideos[i];
        }
    }

    return null;
}

// The menu draws the stations and box cases again the next time it updates. This also moves the focus
// back to the list of stations.
void RedrawStations(CGameManiaPlanet@ app)
{
    auto menuStations = GetMenuStations(app);

    if (menuStations is null) {
        return;
    }

    Dev::SetOffset(menuStations, g_redrawCode.ReadUInt32(c_redrawStationsPosition), uint(1));
    Dev::SetOffset(menuStations, g_redrawCode.ReadUInt32(c_redrawBoxCasesPosition), uint(1));
}

CGameManiaPlanetMenuStations@ GetMenuStations(CGameManiaPlanet@ app)
{
    auto menus = cast<CGameCtnMenusManiaPlanet>(app.MenuManager);

    if (menus is null) {
        return null;
    }

    return menus.MenuManiaPlanet_MenuStations;
}
