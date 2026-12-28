// The big window of an opened station isn't drawn from the title in the list. The game loads the whole title pack,
// which creates another title with its own still image, and unloads it again when a different station is opened.
//
// The window is drawn right after the pack is loaded, so it has to be drawn again with the video. RedrawStations would
// move the focus back to the list. Instead, the menu gets a different page until it removes the window, and creates
// it again once the original page is back. The focus stays where it was.

// CGameManiaPlanetMenuStations::UpdateStationsMainStation:
// mov rcx, [rbx+group] / xor r14d, r14d / cmp [rbx+page], 1 / cmovz r14, rsi / mov edx, [rcx+objectCount] /
// test edx, edx / jz
GameCode@ g_openedStationCode = GameCode(
    "48 8B 4B ?? 45 33 F6 83 BB ?? ?? ?? ?? 01 4C 0F 44 F6 8B 91 ?? ?? ?? ?? 85 D2 74 14");
const uint c_groupOffsetPosition = 3;
const uint c_pageOffsetPosition = 9;
const uint c_objectCountOffsetPosition = 20;

// EMenuStationsPage in CGameManiaPlanetScriptAPI
const uint c_channelsPage = 0;
const uint c_playPage = 1;

bool g_isOpenedStationHidden = false;

// Pack image that was checked last, so that the search for a video doesn't repeat every frame
uint64 g_checkedFile = 0;

// Call every frame
void UpdateOpenedStation()
{
    if (!g_isStationVideosApplied) {
        return;
    }

    auto app = cast<CGameManiaPlanet>(GetApp());
    auto menuStations = GetMenuStations(app);

    if (menuStations is null) {
        return;
    }

    if (g_isOpenedStationHidden) {
        if (!IsOpenedStationDrawn(menuStations)) {
            ShowOpenedStation(menuStations);
        }

        return;
    }

    auto title = menuStations.MainStationFullManiaTitle;
    PackImage image(title, g_packImageCode.ReadUInt8(c_filesOffsetPosition));

    if (image.GetFile() == g_checkedFile) {
        return;
    }

    if (!Setting_OpenedStationVideos || !IsWanted(title, Feature::StationVideo)) {
        if (RevertStationVideo(title)) {
            HideOpenedStation(menuStations);

            print("Station video of the opened " + title.TitleId + " reverted.");
        }
    } else if (ApplyStationVideo(app, title)) {
        HideOpenedStation(menuStations);

        print("Station video of the opened " + title.TitleId + " applied.");
    }

    g_checkedFile = image.GetFile();
}

// The caller has to draw the stations again
bool RevertOpenedStation(CGameManiaPlanet@ app)
{
    auto menuStations = GetMenuStations(app);

    if (menuStations is null) {
        return false;
    }

    if (g_isOpenedStationHidden) {
        ShowOpenedStation(menuStations);
    }

    g_checkedFile = 0;

    auto title = menuStations.MainStationFullManiaTitle;

    if (!RevertStationVideo(title)) {
        return false;
    }

    print("Station video of the opened " + title.TitleId + " reverted.");

    return true;
}

void HideOpenedStation(CGameManiaPlanetMenuStations@ menuStations)
{
    uint pageOffset = g_openedStationCode.ReadUInt32(c_pageOffsetPosition);

    // On other pages, the window is drawn later, and already with the video
    if (Dev::GetOffsetUint32(menuStations, pageOffset) == c_playPage && IsOpenedStationDrawn(menuStations)) {
        Dev::SetOffset(menuStations, pageOffset, c_channelsPage);
        g_isOpenedStationHidden = true;
    }
}

void ShowOpenedStation(CGameManiaPlanetMenuStations@ menuStations)
{
    uint pageOffset = g_openedStationCode.ReadUInt32(c_pageOffsetPosition);

    // Another page means that the player has switched to it in the meantime
    if (Dev::GetOffsetUint32(menuStations, pageOffset) == c_channelsPage) {
        Dev::SetOffset(menuStations, pageOffset, c_playPage);
    }

    g_isOpenedStationHidden = false;
}

bool IsOpenedStationDrawn(CGameManiaPlanetMenuStations@ menuStations)
{
    uint64 group = Dev::GetOffsetUint64(menuStations, g_openedStationCode.ReadUInt8(c_groupOffsetPosition));

    return group != 0 && Dev::ReadUInt32(group + g_openedStationCode.ReadUInt32(c_objectCountOffsetPosition)) > 0;
}
