#if MANIA64
// The old solo menu has a panel with the skill points of the selected player on each map. ManiaPlanet 4 lost the
// request that filled it, but the panel, its rows, and what happens after a click are still there.
//
// The records come from the web services that menus of title packs use. The panel is switched to show rows it was
// given, like the list of zones does. No game code is changed.

// CGameCtnMenus::FrameSoloAchievements_Init: mov rdi, [rcx+grid] / test rdi, rdi / jz / ... / mov rax, [rcx+nickname]
GameCode@ g_achievementsCode = GameCode(
    "48 8B B9 ?? ?? ?? ?? 48 85 FF 0F 84 ?? ?? ?? ?? 48 8D 05 ?? ?? ?? ?? 48 89 45 C8 45 33 ED 44 89 6D D0 48 8B 81 ?? ?? ?? ?? 48 89 45 E0");
const uint c_achievementGridOffsetPosition = 3;

// CGameCtnMenus::FrameSoloAchievements_OnAchievementSelected, where it copies the login of the selected player
GameCode@ g_achievementLoginCode = GameCode(
    "48 8B 83 ?? ?? ?? ?? 48 89 45 D0 8B 83 ?? ?? ?? ?? 89 45 D8 0F 28 45 D0 66 0F 7F 45 D0 48 8D 55 D0 48 8D 4D A8");
const uint c_achievementLoginOffsetPosition = 3;

// Constructor of CGameLadderRankingCtnChallengeAchievement: lea rax, vtable / mov [rbx], rax / lea rax, [rbx+88h] /
// mov [rsp+48h], rax / lea rcx, empty wide string / ... / lea rcx, empty string
GameCode@ g_achievementRowCode = GameCode(
    "48 8D 05 ?? ?? ?? ?? 48 89 03 48 8D 83 88 00 00 00 48 89 44 24 48 48 8D 0D ?? ?? ?? ?? 48 89 08 33 D2 89 50 08 48 8D 83 98 00 00 00 48 89 44 24 48 48 89 08 89 50 08 48 8D 83 B8 00 00 00 48 89 44 24 48 48 8D 0D");
const uint c_rowVtablePosition = 3;
const uint c_emptyWideStringPosition = 25;
const uint c_emptyStringPosition = 70;

const uint c_rowSize = 0xD0;
const uint c_rowReferencesOffset = 0x10;

// The rows are in memory of the plugin, so the game must never see them as unused and free them
const uint c_rowReferences = 0x10000000;

// Where a grid takes its rows from is right before the current page
const uint c_localStorage = 0;
const uint c_remoteStorage = 1;

const uint64 c_achievementsRetryInterval = 30000;

// Players with more maps than this only have the best ones in the list
const uint c_maxRows = 1024;

array<AchievementList@> g_achievementLists;
bool g_areAchievementsUnavailable = false;

// All players share the rows, because the panel only shows one player at a time.
//
// Don't allocate anything else in this plugin. Dev::Free also takes away memory from other allocations, and the game
// crashes.
uint64 g_rowMemory = 0;
array<CGameLadderRanking@> g_rows;

class AchievementList
{
    string Login;
    string CampaignId;
    uint64 FailedAt = 0;
    bool IsLoaded = false;
    bool IsLoading = false;

    // The game finds the map by this name after a click
    array<string> MapNames;
    array<uint> SkillPoints;

    AchievementList(const string &in login, const string &in campaignId)
    {
        Login = login;
        CampaignId = campaignId;
    }

    // Keeps the maps with the most skill points first
    void Add(const string &in mapName, uint skillPoints)
    {
        uint index = 0;

        while (index < SkillPoints.Length && SkillPoints[index] >= skillPoints) {
            index++;
        }

        MapNames.InsertAt(index, mapName);
        SkillPoints.InsertAt(index, skillPoints);
    }

    void Show(CGameControlGridCard@ grid)
    {
        RemoveRows(grid);

        uint count = Math::Min(MapNames.Length, c_maxRows);

        for (uint i = 0; i < count; i++) {
            auto row = GetRow(i);

            row.Name = MapNames[i];
            row.Score = SkillPoints[i];

            grid.NodsToDisplay.Add(row);
        }

        Dev::SetOffset(grid, GetGridStorageOffset(), c_localStorage);
        grid.CurrentPage = 0;
        grid.UpdateFromDatas();
    }
}

CGameLadderRanking@ GetRow(uint index)
{
    if (g_rowMemory == 0) {
        g_rowMemory = Dev::Allocate(c_maxRows * c_rowSize);
    }

    while (g_rows.Length <= index) {
        uint64 address = g_rowMemory + g_rows.Length * c_rowSize;

        WriteEmptyRow(address);

        // Turns the address into a handle
        auto holder = CControlListItem();
        uint offset = Reflection::TypeOf(holder).GetMember("Nod1").Offset;

        Dev::SetOffset(holder, offset, address);
        g_rows.InsertLast(cast<CGameLadderRanking>(Dev::GetOffsetNod(holder, offset)));
        Dev::SetOffset(holder, offset, uint64(0));
    }

    return g_rows[index];
}

// Same as the constructor of the game, except for the logos, which the panel doesn't have
void WriteEmptyRow(uint64 address)
{
    for (uint i = 0; i < c_rowSize; i += 8) {
        Dev::Write(address + i, uint64(0));
    }

    uint64 emptyWideString = g_achievementRowCode.ReadAddress(c_emptyWideStringPosition);
    uint64 emptyString = g_achievementRowCode.ReadAddress(c_emptyStringPosition);

    Dev::Write(address, g_achievementRowCode.ReadAddress(c_rowVtablePosition));
    Dev::Write(address + c_rowReferencesOffset, c_rowReferences);
    Dev::Write(address + 0x28, emptyString);
    Dev::Write(address + 0x38, emptyWideString);
    Dev::Write(address + 0x48, emptyWideString);
    Dev::Write(address + 0x68, emptyString);
    Dev::Write(address + 0x88, emptyWideString);
    Dev::Write(address + 0x98, emptyWideString);
    Dev::Write(address + 0xAC, uint(2));
    Dev::Write(address + 0xB0, uint(0xFFFFFFFF));
    Dev::Write(address + 0xB8, emptyString);
}

// Afterwards, no card of the panel uses a row anymore
void RemoveRows(CGameControlGridCard@ grid)
{
    if (grid.NodsToDisplay.Length > 0) {
        grid.NodsToDisplay.RemoveRange(0, grid.NodsToDisplay.Length);
        grid.UpdateOnlyCards();
    }
}

// Call every frame, because the game empties the panel each time a player is selected
void UpdateAchievements()
{
    if (!Setting_Achievements || g_areAchievementsUnavailable) {
        return;
    }

    auto menus = GetMenus();

    if (!IsMenuFrame(menus, "FrameSolo")) {
        // The points can be different the next time the player comes here
        if (g_achievementLists.Length > 0 && menus !is null && GetAchievementsGrid(menus) is null) {
            g_achievementLists.RemoveRange(0, g_achievementLists.Length);
        }

        return;
    }

    if (!g_achievementsCode.Find() || !g_achievementLoginCode.Find() || !g_achievementRowCode.Find()) {
        warn("The achievements in the old solo menu stay empty, because the game code for them wasn't found. Check for a newer version of the plugin.");
        g_areAchievementsUnavailable = true;
        return;
    }

    auto grid = GetAchievementsGrid(menus);

    // It's local after the rows were added
    if (grid is null || grid.CardManager is null || grid.Remote_Pool !is null
        || Dev::GetOffsetUint32(grid, GetGridStorageOffset()) != c_remoteStorage) {
        return;
    }

    auto campaign = GetApp().CurrentCampaign;
    string login = Dev::GetOffsetString(menus, g_achievementLoginCode.ReadUInt32(c_achievementLoginOffsetPosition));

    if (campaign is null || login == "") {
        return;
    }

    auto list = GetAchievementList(login, campaign.CampaignId);

    if (list.IsLoaded) {
        list.Show(grid);
    } else if (!list.IsLoading && (list.FailedAt == 0 || Time::Now - list.FailedAt >= c_achievementsRetryInterval)) {
        list.IsLoading = true;
        startnew(LoadAchievements, list);
    }
}

// The game removes the rows before it forgets the panel, so there is nothing to clean up if this returns null.
//
// Don't keep the panel in a variable. That doesn't stop the game from deleting it.
CGameControlGridCard@ GetAchievementsGrid(CGameCtnMenusManiaPlanet@ menus)
{
    return cast<CGameControlGridCard>(Dev::GetOffsetNod(menus, g_achievementsCode.ReadUInt32(c_achievementGridOffsetPosition)));
}

AchievementList@ GetAchievementList(const string &in login, const string &in campaignId)
{
    for (uint i = 0; i < g_achievementLists.Length; i++) {
        if (g_achievementLists[i].Login == login && g_achievementLists[i].CampaignId == campaignId) {
            return g_achievementLists[i];
        }
    }

    g_achievementLists.InsertLast(AchievementList(login, campaignId));

    return g_achievementLists[g_achievementLists.Length - 1];
}

void LoadAchievements(ref@ data)
{
    auto list = cast<AchievementList>(data);

    if (!TryLoadAchievements(list)) {
        list.FailedAt = Time::Now;
    }

    list.IsLoading = false;
}

bool TryLoadAchievements(AchievementList@ list)
{
    // Title packs without their own menu don't have this
    auto maniaApp = GetMenus().MenuCustom_CurrentManiaApp;

    if (maniaApp is null || maniaApp.ScoreMgr is null || maniaApp.UserMgr is null || maniaApp.UserMgr.Users.Length == 0) {
        return false;
    }

    auto scores = maniaApp.ScoreMgr;
    auto task = scores.Campaign_GetOpponentRecords(maniaApp.UserMgr.Users[0].Id, list.CampaignId, list.Login);

    if (task is null) {
        return false;
    }

    while (task.IsProcessing) {
        yield();

        // The game deletes the request when the title is left, so it can't be read anymore
        if (!IsScoreTaskAlive(scores, task)) {
            return false;
        }
    }

    auto campaign = GetApp().CurrentCampaign;
    bool isLoaded = task.HasSucceeded && campaign !is null && string(campaign.CampaignId) == list.CampaignId
        && g_achievementLists.FindByRef(list) >= 0;

    if (isLoaded) {
        auto mapNames = GetMapNames(campaign);

        for (uint i = 0; i < task.MapRecordList.Length; i++) {
            auto record = task.MapRecordList[i];

            if (record.SkillPoints > 0 && mapNames.Exists(string(record.MapUid))) {
                list.Add(string(mapNames[string(record.MapUid)]), record.SkillPoints);
            }
        }

        list.IsLoaded = true;
    } else if (task.HasFailed) {
        warn("The achievements of a player couldn't be loaded: " + string(task.ErrorDescription));
    }

    scores.TaskResult_Release(task.Id);

    return isLoaded;
}

bool IsScoreTaskAlive(CGameScoreAndLeaderBoardManagerScript@ scores, CWebServicesTaskResult@ task)
{
    auto menus = GetMenus();

    if (menus is null || menus.MenuCustom_CurrentManiaApp is null || menus.MenuCustom_CurrentManiaApp.ScoreMgr !is scores) {
        return false;
    }

    for (uint i = 0; i < scores.TaskResults.Length; i++) {
        if (scores.TaskResults[i] is task) {
            return true;
        }
    }

    return false;
}

dictionary@ GetMapNames(CGameCtnCampaign@ campaign)
{
    dictionary names;

    for (uint i = 0; i < campaign.MapGroups.Length; i++) {
        auto maps = campaign.MapGroups[i].MapInfos;

        for (uint j = 0; j < maps.Length; j++) {
            names[string(maps[j].MapUid)] = string(maps[j].Name);
        }
    }

    return names;
}

uint GetGridStorageOffset()
{
    return Reflection::GetType("CGameControlGrid").GetMember("CurrentPage").Offset - 4;
}

void RevertAchievements()
{
    g_achievementLists.RemoveRange(0, g_achievementLists.Length);

    // Nothing was added to the panel
    if (g_rowMemory == 0) {
        return;
    }

    auto menus = GetMenus();

    if (menus !is null) {
        auto grid = GetAchievementsGrid(menus);

        // The rows are added again if the plugin is enabled on the same screen
        if (grid !is null && grid.Remote_Pool is null) {
            RemoveRows(grid);
            Dev::SetOffset(grid, GetGridStorageOffset(), c_remoteStorage);
        }
    }

    // The game allocated the names
    for (uint i = 0; i < g_rows.Length; i++) {
        g_rows[i].Name = "";
    }

    g_rows.RemoveRange(0, g_rows.Length);

    Dev::Free(g_rowMemory);
    g_rowMemory = 0;
}
#endif
