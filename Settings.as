[Setting category="General" name="Play videos on stations" description="The stations of Stadium and Storm play the video they had in ManiaPlanet 3. The other title packs don't have one."]
bool Setting_StationVideos = true;

[Setting category="General" name="Also play the video on the opened station" description="The big window of a station plays the video as well."]
bool Setting_OpenedStationVideos = true;

[Setting category="General" name="Play replays in the menu background" description="Menus of the official title packs have the replay from ManiaPlanet 3 in the background."]
bool Setting_ReplayBackgrounds = true;

[Setting category="General" name="Open the old menu automatically" description="The official title packs start with the menu from ManiaPlanet 3. You can switch between the menus in Plugins > Reminiscence."]
bool Setting_OldMenu = false;

[Setting category="General" name="Fill the achievements in the old solo menu" description="The old solo menu lists the maps where the selected player has skill points. Without this, the list stays empty."]
bool Setting_Achievements = true;

// Choices for single title packs as JSON, such as {"TMStadium@nadeo":{"OldMenu":false}}
[Setting hidden]
string Setting_TitleChoices = "{}";

enum Feature
{
    StationVideo,
    ReplayBackground,
    OldMenu
}

enum Choice
{
    Default,
    On,
    Off
}

// Names in Setting_TitleChoices, in the order of Feature
const array<string> c_featureKeys = { "StationVideo", "ReplayBackground", "OldMenu" };

Json::Value@ g_titleChoices = Json::Object();

void LoadTitleChoices()
{
    auto choices = Json::Parse(Setting_TitleChoices);

    if (choices is null || choices.GetType() != Json::Type::Object) {
        warn("The settings of title packs couldn't be read, so all of them use the default. Set them again in the settings.");
        return;
    }

    @g_titleChoices = choices;
}

Choice GetChoice(const string &in titleId, Feature feature)
{
    string key = c_featureKeys[feature];

    if (!g_titleChoices.HasKey(titleId) || !g_titleChoices[titleId].HasKey(key)) {
        return Choice::Default;
    }

    return bool(g_titleChoices[titleId][key]) ? Choice::On : Choice::Off;
}

void SetChoice(const string &in titleId, Feature feature, Choice choice)
{
    string key = c_featureKeys[feature];

    if (choice != Choice::Default) {
        if (!g_titleChoices.HasKey(titleId)) {
            g_titleChoices[titleId] = Json::Object();
        }

        g_titleChoices[titleId][key] = choice == Choice::On;
    } else if (GetChoice(titleId, feature) != Choice::Default) {
        g_titleChoices[titleId].Remove(key);

        if (g_titleChoices[titleId].GetKeys().Length == 0) {
            g_titleChoices.Remove(titleId);
        }
    }

    Setting_TitleChoices = Json::Write(g_titleChoices);

    UpdateAfterSettings();
}

// Other title packs have their own look, so they only get what was turned on for them
bool IsWantedByDefault(CGameManiaTitle@ title, Feature feature)
{
    if (!IsOfficialTitle(title)) {
        return false;
    }

    switch (feature) {
        case Feature::StationVideo:
            return Setting_StationVideos;
        case Feature::ReplayBackground:
            return Setting_ReplayBackgrounds;
        case Feature::OldMenu:
            return Setting_OldMenu;
    }

    return false;
}

bool IsWanted(CGameManiaTitle@ title, Feature feature)
{
    if (title is null) {
        return false;
    }

    if (!IsSupported(title, feature)) {
        return false;
    }

    Choice choice = GetChoice(title.TitleId, feature);

    if (choice == Choice::Default) {
        return IsWantedByDefault(title, feature);
    }

    return choice == Choice::On;
}

bool IsSupported(CGameManiaTitle@ title, Feature feature)
{
    switch (feature) {
        case Feature::StationVideo:
            return IsOfficialTitle(title) && FindVideo(title.BaseTitleId) !is null;
        case Feature::ReplayBackground:
            return IsOfficialTitle(title);
    }

    return true;
}

// TMStadium@nadeo is based on TMStadium. Other titles by Nadeo, such as TMStadiumMaker@nadeo, have their own image
// and menu.
bool IsOfficialTitle(CGameManiaTitle@ title)
{
    if (title is null) {
        return false;
    }

    string baseTitleId = title.BaseTitleId;

    return baseTitleId != "" && string(title.TitleId) == baseTitleId + "@nadeo";
}
