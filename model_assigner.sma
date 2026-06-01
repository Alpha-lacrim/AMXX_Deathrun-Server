// This plugin will assign models to players based on their Access Flags or their SteamID
// if the player is an admin and also has their SteamID included in the players_models.ini. the plugin will prioritize the SteamID.
// The plugin uses cstrike\models\player\admin_te\admin_te.mdl and cstrike\models\player\admin_ct\admin_ct.mdl models for admins by default.
// ( Create their folders first if they're not created )

//    Example amxmodx/configs/players_models.ini:
// ; Override admin models (optional)
// admin_t "admin_te"
// admin_ct "admin_ct"
//
// ; Per‑SteamID models (highest priority)
// "STEAM_1:0:698401699" "succubus" "cybermodel"
//
// ; Default skin replacements (fallback)
// ;"terror" "new_terror_model"
// ;"leet" "new_leet_model"



#include <amxmodx>
#include <amxmisc>
#include <cstrike>
#include <fakemeta>

#define MAX_ENTRIES 64
#define MAX_STEAMID 35
#define MAX_MODEL 64

// Default admin models (can be overridden in the INI file located in amxmodx/configs/players_models.ini)
new g_szAdminTModel[MAX_MODEL] = "admin_te"
new g_szAdminCTModel[MAX_MODEL] = "admin_ct"

// Custom model rules
new g_szSteamId[MAX_ENTRIES][MAX_STEAMID]
new g_szTModel[MAX_ENTRIES][MAX_MODEL]
new g_szCTModel[MAX_ENTRIES][MAX_MODEL]
new g_iNumEntries = 0

// Default model replacements (original -> new)
new g_szDefaultName[MAX_ENTRIES][MAX_MODEL]
new g_szNewModel[MAX_ENTRIES][MAX_MODEL]
new g_iNumDefaults = 0

// Track which models have been precached
new Trie:g_tPrecachedModels

public plugin_init()
{
    register_plugin("Player mdl assigner", "1.0", "Alpha")
    
    // Hook ResetHUD to apply model on every spawn
    register_event("ResetHUD", "OnResetHUD", "b")
    
    // Also apply when a player first joins (client_putinserver)
    // ResetHUD fires soon after, but we do it here too to be safe
}

public plugin_precache()
{
    g_tPrecachedModels = TrieCreate()
    
    LoadConfig()
    PrecacheAllModels()
}

public OnResetHUD(id)
{
    // Small delay to let other plugins (like any leftover admin model) finish
    set_task(0.1, "SetUserModel", id)
}

public client_putinserver(id)
{
    // Reapply model after first spawn
    set_task(1.0, "SetUserModel", id) // Wait for full connection
}

public SetUserModel(id)
{
    if (!is_user_connected(id))
        return
    
    new szAuthId[35]
    get_user_authid(id, szAuthId, charsmax(szAuthId))
    
    // 1. Check custom SteamID rule (highest priority)
    for (new i = 0; i < g_iNumEntries; i++)
    {
        if (equal(szAuthId, g_szSteamId[i]))
        {
            new CsTeams:iTeam = cs_get_user_team(id)
            if (iTeam == CS_TEAM_T && strlen(g_szTModel[i]) > 0)
            {
                cs_set_user_model(id, g_szTModel[i])
                return
            }
            else if (iTeam == CS_TEAM_CT && strlen(g_szCTModel[i]) > 0)
            {
                cs_set_user_model(id, g_szCTModel[i])
                return
            }
        }
    }
    
    // 2. No custom rule – check if admin and apply admin model
    if (get_user_flags(id) & ADMIN_KICK)
    {
        new CsTeams:iTeam = cs_get_user_team(id)
        if (iTeam == CS_TEAM_T)
            cs_set_user_model(id, g_szAdminTModel)
        else if (iTeam == CS_TEAM_CT)
            cs_set_user_model(id, g_szAdminCTModel)
        return
    }
    
    // 3. Not custom, not admin – apply default model replacement (if any)
    new szCurrentModel[64]
    cs_get_user_model(id, szCurrentModel, charsmax(szCurrentModel))
    for (new i = 0; i < g_iNumDefaults; i++)
    {
        if (equal(szCurrentModel, g_szDefaultName[i]))
        {
            cs_set_user_model(id, g_szNewModel[i])
            return
        }
    }
}

LoadConfig()
{
    new szConfigPath[256]
    get_localinfo("amxx_configsdir", szConfigPath, charsmax(szConfigPath))
    add(szConfigPath, charsmax(szConfigPath), "/players_models.ini")
    
    new iFile = fopen(szConfigPath, "r")
    if (!iFile)
    {
        log_amx("[UltimateModels] Config not found: %s", szConfigPath)
        return
    }
    
    new szLine[256], szLeft[64], szRight[64], szThird[64]
    
    while (!feof(iFile))
    {
        fgets(iFile, szLine, charsmax(szLine))
        trim(szLine)
        
        // Skip comments and empty lines
        if (szLine[0] == ';' || szLine[0] == '/' || szLine[0] == 0)
            continue
        
        // Try to parse three tokens
        parse(szLine, szLeft, 63, szRight, 63, szThird, 63)
        
        // Check for admin model overrides
        if (equal(szLeft, "admin_t"))
        {
            copy(g_szAdminTModel, MAX_MODEL-1, szRight)
            continue
        }
        else if (equal(szLeft, "admin_ct"))
        {
            copy(g_szAdminCTModel, MAX_MODEL-1, szRight)
            continue
        }
        
        // SteamID rule (three tokens, first contains "STEAM_")
        if (containi(szLeft, "STEAM_") != -1 && strlen(szRight) > 0 && strlen(szThird) > 0)
        {
            if (g_iNumEntries < MAX_ENTRIES)
            {
                copy(g_szSteamId[g_iNumEntries], MAX_STEAMID-1, szLeft)
                copy(g_szTModel[g_iNumEntries], MAX_MODEL-1, szRight)
                copy(g_szCTModel[g_iNumEntries], MAX_MODEL-1, szThird)
                g_iNumEntries++
            }
            continue
        }
        
        // Default replacement rule (two tokens)
        if (strlen(szLeft) > 0 && strlen(szRight) > 0)
        {
            if (g_iNumDefaults < MAX_ENTRIES)
            {
                copy(g_szDefaultName[g_iNumDefaults], MAX_MODEL-1, szLeft)
                copy(g_szNewModel[g_iNumDefaults], MAX_MODEL-1, szRight)
                g_iNumDefaults++
            }
        }
    }
    fclose(iFile)
}

PrecacheAllModels()
{
    // Admin models
    AddToPrecache(g_szAdminTModel)
    AddToPrecache(g_szAdminCTModel)
    
    // SteamID models
    for (new i = 0; i < g_iNumEntries; i++)
    {
        if (strlen(g_szTModel[i]) > 0)
            AddToPrecache(g_szTModel[i])
        if (strlen(g_szCTModel[i]) > 0)
            AddToPrecache(g_szCTModel[i])
    }
    
    // Default replacement new models
    for (new j = 0; j < g_iNumDefaults; j++)
        AddToPrecache(g_szNewModel[j])
}

AddToPrecache(const model[])
{
    if (strlen(model) < 1)
        return
    
    // Avoid duplicate precaches
    if (TrieKeyExists(g_tPrecachedModels, model))
        return
    
    TrieSetCell(g_tPrecachedModels, model, 1)
    
    // Build full path: models/player/<model>/<model>.mdl
    new szPath[128]
    formatex(szPath, charsmax(szPath), "models/player/%s/%s.mdl", model, model)
    precache_model(szPath)
}