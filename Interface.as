const array<string> c_choiceNames = { "Default", "On", "Off" };

// Title packs that were added to the table, but don't have any choices yet
array<string> g_addedTitleIds;

void RenderMenu()
{
    if (!UI::BeginMenu("\\$fa4" + Icons::History + "\\$z Reminiscence")) {
        return;
    }

    bool isInTitleMenu = IsInTitleMenu();

    if (UI::MenuItem("Old menu", "", false, isInTitleMenu)) {
        OpenOldMenu();
    }

#if MANIA64
    if (UI::MenuItem("Old solo menu", "", false, isInTitleMenu)) {
        OpenOldSolo();
    }
#endif

    if (UI::MenuItem("Menu of the title pack", "", false, isInTitleMenu && HasCustomMenu(GetLoadedTitle()))) {
        OpenTitleMenu();
    }

    if (!isInTitleMenu) {
        UI::TextDisabled("Go to the main menu of a title pack to use these.");
    }

    UI::Separator();

    if (UI::MenuItem("Settings")) {
        Meta::OpenSettings(Meta::ExecutingPlugin());
    }

    UI::EndMenu();
}

[SettingsTab name="Title packs"]
void RenderTitleSettings()
{
    UI::TextWrapped("Default follows the General tab for the official title packs, and is off for all others.");

    auto app = cast<CGameManiaPlanet>(GetApp());
    array<CGameManiaTitle@> otherTitles;

    if (UI::BeginTable("TitlePacks", 4, UI::TableFlags::RowBg | UI::TableFlags::SizingStretchProp)) {
        UI::TableSetupColumn("Title pack", UI::TableColumnFlags::None, 1.6f);
        UI::TableSetupColumn("Station video", UI::TableColumnFlags::None, 1.0f);
        UI::TableSetupColumn("Replay background", UI::TableColumnFlags::None, 1.0f);
        UI::TableSetupColumn("Old menu", UI::TableColumnFlags::None, 1.0f);
        UI::TableHeadersRow();

        for (uint i = 0; i < app.ManiaTitles.Length; i++) {
            auto title = app.ManiaTitles[i];

            // Titles without an author are the built-in ones, which can't be entered
            if (title is null || !string(title.TitleId).Contains("@")) {
                continue;
            }

            if (IsInTable(title)) {
                RenderTitleRow(title);
            } else {
                otherTitles.InsertLast(title);
            }
        }

        UI::EndTable();
    }

    if (UI::BeginCombo("Add a title pack", "Choose a title pack")) {
        for (uint i = 0; i < otherTitles.Length; i++) {
            string titleId = otherTitles[i].TitleId;

            if (UI::Selectable(GetTitleName(otherTitles[i]) + "\\$z \\$888" + titleId + "##" + titleId, false)) {
                g_addedTitleIds.InsertLast(titleId);
            }
        }

        UI::EndCombo();
    }

    UI::TextWrapped("\\$888Only the stations of Stadium and Storm have a video. Replay backgrounds only work in the official title packs.");
}

bool IsInTable(CGameManiaTitle@ title)
{
    string titleId = title.TitleId;

    return IsOfficialTitle(title) || g_titleChoices.HasKey(titleId) || g_addedTitleIds.Find(titleId) >= 0;
}

void RenderTitleRow(CGameManiaTitle@ title)
{
    UI::PushID(string(title.TitleId));
    UI::TableNextRow();

    UI::TableNextColumn();
    UI::AlignTextToFramePadding();
    UI::Text(GetTitleName(title));

    if (UI::IsItemHovered()) {
        UI::SetTooltip(title.TitleId);
    }

    UI::TableNextColumn();
    RenderChoice(title, Feature::StationVideo);

    UI::TableNextColumn();
    RenderChoice(title, Feature::ReplayBackground);

    UI::TableNextColumn();
    RenderChoice(title, Feature::OldMenu);

    UI::PopID();
}

void RenderChoice(CGameManiaTitle@ title, Feature feature)
{
    if (!IsSupported(title, feature)) {
        UI::AlignTextToFramePadding();
        UI::TextDisabled("Not available");
        return;
    }

    Choice current = GetChoice(title.TitleId, feature);

    UI::SetNextItemWidth(-1);

    if (!UI::BeginCombo("##" + c_featureKeys[feature], GetChoiceName(title, feature, current))) {
        return;
    }

    for (uint i = 0; i < c_choiceNames.Length; i++) {
        Choice choice = Choice(i);

        if (UI::Selectable(GetChoiceName(title, feature, choice), choice == current)) {
            // The row would disappear with its last choice
            if (g_addedTitleIds.Find(string(title.TitleId)) < 0) {
                g_addedTitleIds.InsertLast(title.TitleId);
            }

            SetChoice(title.TitleId, feature, choice);
        }
    }

    UI::EndCombo();
}

string GetChoiceName(CGameManiaTitle@ title, Feature feature, Choice choice)
{
    if (choice == Choice::Default) {
        return IsWantedByDefault(title, feature) ? "Default (on)" : "Default (off)";
    }

    return c_choiceNames[choice];
}

string GetTitleName(CGameManiaTitle@ title)
{
    return Text::OpenplanetFormatCodes(title.Name);
}
