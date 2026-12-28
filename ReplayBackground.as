// Official titles are title packs since ManiaPlanet 4, such as TMStadium@nadeo, and their menus have a still image in
// the background. The titles from ManiaPlanet 3 which they are based on, such as TMStadium, are still built into the
// game, together with the replays that used to play there.
//
// The menu can still play a replay in the background. A title pack can even ask for one, the official ones just don't.
// When such a title is entered, the menu gets the replay file and a request to start the background again. The game
// does the rest, including the clean up when the title is left. No game code is changed.
//
// If the replay can't be loaded, the game takes the file away from the menu again.

// CGameCtnMenus::MenuBackgrounds_SetReplay:
// cmp rdx, [rcx+replayFile] / jz / call DestroyReplayViewer / mov edx, 1 / mov rcx, rbx /
// call UnloadReplayAndDestroyScene / mov rcx, rbx / mov [rbx+replayFile], rdi / call RequestRestart
GameCode@ g_setReplayCode = GameCode(
    "48 3B 91 ?? ?? ?? ?? 74 21 E8 ?? ?? ?? ?? BA 01 00 00 00 48 8B CB E8 ?? ?? ?? ?? 48 8B CB 48 89 BB ?? ?? ?? ?? E8");
const uint c_replayFileOffsetPosition = 3;

// CGameCtnMenus::UpdateMenuBackgrounds:
// cmp [rbx+isRestartRequested], edi / jz / mov rcx, rbx / call Stop / mov [rbx+isRestartRequested], edi /
// cmp [rbx+isVisible], 0 / jz
GameCode@ g_updateCode = GameCode(
    "39 BB ?? ?? ?? ?? 74 0E 48 8B CB E8 ?? ?? ?? ?? 89 BB ?? ?? ?? ?? 83 BB ?? ?? ?? ?? 00 74 0E");
const uint c_restartOffsetPosition = 2;

bool g_isReplayBackgroundApplied = false;

// Title that the replay was looked up for, empty when no title with a replay is entered
string g_enteredTitleId = "";

// Pointer to the replay file that the menu has from this plugin, or 0
uint64 g_replayFile = 0;
bool g_isReplayStarted = false;

void ApplyReplayBackground()
{
    if (g_isReplayBackgroundApplied) {
        return;
    }

    if (!g_setReplayCode.Find() || !g_updateCode.Find()) {
        warn("Replay backgrounds weren't applied, because the game code for menu backgrounds wasn't found. Check for a newer version of the plugin.");
        return;
    }

    g_isReplayBackgroundApplied = true;
}

// Call every frame
void UpdateReplayBackground()
{
    if (!g_isReplayBackgroundApplied) {
        return;
    }

    auto menus = GetMenus();
    auto title = GetEnteredTitle(menus);

    if (title is null) {
        ForgetReplay();
        return;
    }

    if (!IsWanted(title, Feature::ReplayBackground)) {
        RemoveReplay(menus);
        return;
    }

    string titleId = title.TitleId;

    if (titleId != g_enteredTitleId) {
        ForgetReplay();
        g_enteredTitleId = titleId;

        StartReplay(menus, FindReplayFile(title.BaseTitleId));
        return;
    }

    if (g_replayFile == 0) {
        return;
    }

    if (GetReplayFile(menus) != g_replayFile) {
        // The menu also loses the replay when the game sets it up again for the same title
        if (g_isReplayStarted) {
            StartReplay(menus, g_replayFile);
            return;
        }

        warn("The game couldn't load the background replay of " + titleId + ", so the still image stays.");

        ShowStillImage(menus);
        g_replayFile = 0;
        return;
    }

    if (IsRestartRequested(menus)) {
        return;
    }

    if (!g_isReplayStarted) {
        g_isReplayStarted = true;

        print("Background replay of " + titleId + " applied.");
    }

    HideStillImage(menus);
}

void RevertReplayBackground()
{
    if (!g_isReplayBackgroundApplied) {
        return;
    }

    g_isReplayBackgroundApplied = false;

    auto menus = GetMenus();

    if (GetEnteredTitle(menus) is null) {
        ForgetReplay();
    } else {
        RemoveReplay(menus);
    }
}

void RemoveReplay(CGameCtnMenusManiaPlanet@ menus)
{
    if (g_replayFile != 0) {
        ShowStillImage(menus);

        if (GetReplayFile(menus) == g_replayFile) {
            SetReplayFile(menus, 0);

            print("Background replay of " + g_enteredTitleId + " reverted.");
        }
    }

    ForgetReplay();
}

void StartReplay(CGameCtnMenusManiaPlanet@ menus, uint64 file)
{
    g_replayFile = 0;
    g_isReplayStarted = false;

    if (file == 0) {
        return;
    }

    uint64 currentFile = GetReplayFile(menus);

    if (currentFile == 0) {
        SetReplayFile(menus, file);
    } else if (currentFile != file) {
        // The title pack has its own replay
        return;
    }

    g_replayFile = file;
}

void ForgetReplay()
{
    g_enteredTitleId = "";
    g_replayFile = 0;
    g_isReplayStarted = false;

    ForgetStillImage();
}

uint64 GetReplayFile(CGameCtnMenusManiaPlanet@ menus)
{
    return Dev::GetOffsetUint64(menus, g_setReplayCode.ReadUInt32(c_replayFileOffsetPosition));
}

// The menu stops the current background the next time it updates, unloads its replay, and starts the new one
void SetReplayFile(CGameCtnMenusManiaPlanet@ menus, uint64 file)
{
    Dev::SetOffset(menus, g_setReplayCode.ReadUInt32(c_replayFileOffsetPosition), file);
    Dev::SetOffset(menus, g_updateCode.ReadUInt32(c_restartOffsetPosition), uint(1));
}

bool IsRestartRequested(CGameCtnMenusManiaPlanet@ menus)
{
    return Dev::GetOffsetUint32(menus, g_updateCode.ReadUInt32(c_restartOffsetPosition)) != 0;
}

// Returns null until the menu of the title is there, so that the game is done with setting up the background
CGameManiaTitle@ GetEnteredTitle(CGameCtnMenusManiaPlanet@ menus)
{
    if (menus is null) {
        return null;
    }

    // Menus of some title packs aren't scripts
    if (menus.MenuCustom_CurrentManiaApp is null && !IsMenuFrame(menus, c_customMenuFrame) && !IsMenuFrame(menus, c_oldMenuFrame)) {
        return null;
    }

    return GetLoadedTitle();
}
