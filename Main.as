// The game recreates titles when it scans the packs again, and the new ones have the still image
const uint c_updateInterval = 500;
uint64 g_nextUpdate = 0;

void ApplyPatches()
{
    ApplyOldMenu();

#if MANIA64
    ApplyStationVideos();
    ApplyReplayBackground();
#else
    warn("Station videos, replay backgrounds, and the achievements in the old solo menu only work in the 64-bit version of the game. Start that version to use them.");
#endif
}

void RevertPatches()
{
    RevertStationVideos();
    RevertReplayBackground();

#if MANIA64
    RevertAchievements();
#endif
}

void Main()
{
    LoadTitleChoices();
    ApplyPatches();

    while (true) {
        // The old menu goes first, so that the menu of the title pack isn't visible for longer than it has to be
        UpdateOldMenu();

        // The still image would be visible for a moment if the opened station had to wait
        UpdateOpenedStation();
        UpdateReplayBackground();

#if MANIA64
        UpdateAchievements();
#endif

        if (Time::Now >= g_nextUpdate) {
            UpdateStationVideos();
            g_nextUpdate = Time::Now + c_updateInterval;
        }

        yield();
    }
}

void OnSettingsChanged()
{
    UpdateAfterSettings();
}

// Everything else checks the settings on its own
void UpdateAfterSettings()
{
    g_checkedFile = 0;
    g_nextUpdate = 0;

#if MANIA64
    if (!Setting_Achievements) {
        RevertAchievements();
    }
#endif
}

void OnEnabled()
{
    ApplyPatches();
}

void OnDisabled()
{
    RevertPatches();
    RevertOldMenu();
}

// The game could be closing, so the menu stays as it is
void OnDestroyed()
{
    RevertPatches();
}
