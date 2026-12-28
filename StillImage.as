// The menu of official titles is a script. It draws the still image itself, over the whole screen, in a separate layer
// behind all the others. The replay would play behind it, so the layer has to be hidden.

const string c_stillImageLayer = "name=\"L_Background\"";

uint g_stillImageIndex = 0;
uint g_searchedLayerCount = 0;

// Call every frame, because the script creates the layers one after another
void HideStillImage(CGameCtnMenusManiaPlanet@ menus)
{
    auto maniaApp = menus.MenuCustom_CurrentManiaApp;

    if (maniaApp is null) {
        return;
    }

    // Searching goes through whole pages, so it's only done again when there are different layers
    if (maniaApp.UILayers.Length != g_searchedLayerCount) {
        g_searchedLayerCount = maniaApp.UILayers.Length;
        g_stillImageIndex = FindStillImage(maniaApp);
    }

    if (g_stillImageIndex >= maniaApp.UILayers.Length) {
        return;
    }

    auto layer = maniaApp.UILayers[g_stillImageIndex];

    if (layer !is null && layer.IsVisible) {
        layer.IsVisible = false;
    }
}

void ShowStillImage(CGameCtnMenusManiaPlanet@ menus)
{
    auto maniaApp = menus.MenuCustom_CurrentManiaApp;

    if (maniaApp !is null) {
        uint index = FindStillImage(maniaApp);

        if (index < maniaApp.UILayers.Length) {
            maniaApp.UILayers[index].IsVisible = true;
        }
    }

    ForgetStillImage();
}

void ForgetStillImage()
{
    g_stillImageIndex = 0;
    g_searchedLayerCount = 0;
}

// Returns the number of layers when there's no still image
uint FindStillImage(CGameManiaAppTitle@ maniaApp)
{
    for (uint i = 0; i < maniaApp.UILayers.Length; i++) {
        auto layer = maniaApp.UILayers[i];

        if (layer !is null && string(layer.ManialinkPage).Contains(c_stillImageLayer)) {
            return i;
        }
    }

    return maniaApp.UILayers.Length;
}
