// The menu from ManiaPlanet 3 is still in the game. It opens in titles that don't have a custom menu, which the game
// finds out from the length of MenuMainManialinkUrl every time it goes to the menu of the title.
//
// The URL is only empty while the game decides, so the menu of the title pack stays loaded and can be opened again.
// No game code is changed.

const string c_customMenuFrame = "FrameMenuCustom";
const string c_oldMenuFrame = "FrameMain";

// CGameCtnMenusManiaPlanet function behind the menu_solo action of manialinks:
// mov rax, [rcx+app] / mov rdx, [rax+loadedTitle] / test rdx, rdx / jz / mov eax, [rdx+id] /
// mov [rcx+requestTitleId], eax / mov [rcx+request], 3Ch / ret
GameCode@ g_soloCode = GameCode(
    "48 8B 81 ?? ?? ?? ?? 48 8B 90 ?? ?? ?? ?? 48 85 D2 74 14 8B 42 18 89 81 ?? ?? ?? ?? C7 81 ?? ?? ?? ?? 3C 00 00 00 C3");
const uint c_requestTitleIdOffsetPosition = 24;
const uint c_requestOffsetPosition = 30;
const uint c_soloRequest = 0x3C;

bool g_isOldMenuApplied = false;

// Title where the player went back to the menu of the title pack, so the old menu doesn't open again until the
// title is left
string g_keptTitleId = "";

void ApplyOldMenu()
{
    g_isOldMenuApplied = true;
}

// Call every frame, because the game goes back to the menu of the title pack from maps and submenus
void UpdateOldMenu()
{
    if (!g_isOldMenuApplied) {
        return;
    }

    auto title = GetLoadedTitle();

    if (title is null) {
        g_keptTitleId = "";
        return;
    }

    string titleId = title.TitleId;

    if (g_keptTitleId == titleId) {
        return;
    }

    g_keptTitleId = "";

    if (!IsWanted(title, Feature::OldMenu) || !IsInTitleMenu() || !IsMenuFrame(GetMenus(), c_customMenuFrame)) {
        return;
    }

    OpenOldMenu();

    // Without this, it would try again every frame
    if (IsMenuFrame(GetMenus(), c_customMenuFrame)) {
        warn("The game didn't open the old menu of " + titleId + ", so the menu of the title pack stays.");
        g_keptTitleId = titleId;
    }
}

void RevertOldMenu()
{
    g_isOldMenuApplied = false;
    g_keptTitleId = "";

    if (IsInTitleMenu() && HasCustomMenu(GetLoadedTitle()) && IsMenuFrame(GetMenus(), c_oldMenuFrame)) {
        GetMenus().MenuMain();
    }
}

void OpenOldMenu()
{
    auto title = GetLoadedTitle();

    g_keptTitleId = "";

    string url = title.MenuMainManialinkUrl;

    title.MenuMainManialinkUrl = "";
    GetMenus().MenuMain();
    title.MenuMainManialinkUrl = url;
}

void OpenTitleMenu()
{
    g_keptTitleId = GetLoadedTitle().TitleId;

    GetMenus().MenuMain();
}

// The menu opens the next time it updates
void OpenOldSolo()
{
    if (!g_soloCode.Find()) {
        warn("The old solo menu couldn't be opened, because the game code for it wasn't found. Check for a newer version of the plugin.");
        return;
    }

    auto menus = GetMenus();

    Dev::SetOffset(menus, g_soloCode.ReadUInt32(c_requestTitleIdOffsetPosition), uint(GetLoadedTitle().Id.Value));
    Dev::SetOffset(menus, g_soloCode.ReadUInt32(c_requestOffsetPosition), c_soloRequest);
}

bool HasCustomMenu(CGameManiaTitle@ title)
{
    return title !is null && string(title.MenuMainManialinkUrl) != "";
}

CGameManiaTitle@ GetLoadedTitle()
{
    auto app = cast<CGameManiaPlanet>(GetApp());

    if (app is null) {
        return null;
    }

    return app.LoadedManiaTitle;
}

// Returns false in maps, editors, and outside of titles, where the menus have to stay as they are.
//
// It's also false in submenus. They clean up after themselves when the player goes back, and the game crashes if that
// is skipped. The solo menu for example keeps waiting for scores, and shows them after the title is already gone.
bool IsInTitleMenu()
{
    auto app = cast<CGameManiaPlanet>(GetApp());

    if (app is null || app.LoadedManiaTitle is null || app.Switcher is null) {
        return false;
    }

    auto modules = app.Switcher.ModuleStack;

    if (modules.Length != 1 || cast<CGameCtnMenusManiaPlanet>(modules[0]) is null) {
        return false;
    }

    if (app.ActiveMenus.Length == 0) {
        return false;
    }

    auto menus = GetMenus();

    return IsMenuFrame(menus, c_customMenuFrame) || IsMenuFrame(menus, c_oldMenuFrame);
}

bool IsMenuFrame(CGameCtnMenusManiaPlanet@ menus, const string &in name)
{
    return menus !is null && menus.Menus !is null && menus.Menus.CurrentFrame !is null
        && string(menus.Menus.CurrentFrame.IdName) == name;
}

CGameCtnMenusManiaPlanet@ GetMenus()
{
    auto app = cast<CGameManiaPlanet>(GetApp());

    if (app is null) {
        return null;
    }

    return cast<CGameCtnMenusManiaPlanet>(app.MenuManager);
}
