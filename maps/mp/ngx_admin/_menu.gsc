#include common_scripts\utility;
#include maps\mp\_utility;
#include sr\sys\_events;

init()
{
    if ( isDefined( level.ngx_admin_initialized ) && level.ngx_admin_initialized )
    {
        return;
    }

    level.ngx_admin_initialized = true;
    init_dvars();
    register_menus();
    addScriptCommand( "ngxadmin", 1 );
    event( "command", ::on_script_command );
    event( "connect", ::on_connect );
    thread watch_players();
}

register_menus()
{
    menu( "ngx_admin_hotkey", "open", ::menu_hotkey_open );
    menu( "sr_admin", "open", ::menu_admin_open );
    menu( "sr_admin", "close", ::menu_admin_close );
    menu_multiple( "sr_admin", "action", ::menu_admin_action );
    menu_callback( "main/ngx_admn", ::menu_callback_router );
    menu_callback( "ngx_admin_mai", ::menu_callback_router );
    menu_callback( "ngx_admin_main", ::menu_callback_router );
}

on_script_command( cmd, arg )
{
    if ( cmd != "ngxadmin" )
    {
        return;
    }

    if ( !isDefined( self.pers[ "ngx_admin_init" ] ) || !self.pers[ "ngx_admin_init" ] )
    {
        self init_player();
    }

    self open_from_command();
}

on_connect()
{
    if ( getdvar( "ngx_admin_menu" ) == "0" )
    {
        return;
    }

    self thread init_player();
}

init_dvars()
{
    if ( getdvar( "ngx_admin_menu" ) == "" )
    {
        setdvar( "ngx_admin_menu", "1" );
    }

    if ( getdvar( "ngx_admin_first_is_host" ) == "" )
    {
        setdvar( "ngx_admin_first_is_host", "1" );
    }

    if ( getdvar( "ngx_admin_guids" ) == "" )
    {
        setdvar( "ngx_admin_guids", "" );
    }

    if ( getdvar( "ngx_admin_share" ) == "" )
    {
        setdvar( "ngx_admin_share", "0" );
    }

    if ( getdvar( "ngx_admin_fall_damage" ) == "" )
    {
        setdvar( "ngx_admin_fall_damage", "1" );
    }
}

watch_players()
{
    for ( ;; )
    {
        wait 1;

        if ( getdvar( "ngx_admin_menu" ) == "0" )
        {
            continue;
        }

        players = getEntArray( "player", "classname" );

        for ( i = players.size - 1; i >= 0; i-- )
        {
            player = players[ i ];

            if ( !isDefined( player ) )
            {
                continue;
            }

            if ( isDefined( player.pers[ "ngx_admin_init" ] ) && player.pers[ "ngx_admin_init" ] )
            {
                continue;
            }

            player thread init_player();
        }
    }
}

init_player()
{
    self endon( "disconnect" );

    if ( isDefined( self.pers[ "ngx_admin_init" ] ) && self.pers[ "ngx_admin_init" ] )
    {
        return;
    }

    self.pers[ "ngx_admin_init" ] = true;
    self.ngx_admin_menu_open = false;
    self.ngx_admin_page = 0;
    self refresh_admin_maps();

    self thread watch_disconnect_cleanup();
    self thread watch_toggle_menu();

	wait 0.25;

	self evaluate_admin_access();
	self sync_admin_ui_state();
	allowed = self has_admin_access();
	logPrint( "NGXADMIN;init;" + self.name + ";" + self.number + ";allowed=" + allowed + ";\n" );

	if ( allowed )
	{
		self iprintln( "^2NGX admin menu enabled.^7 Press [P] or [{+frag}] + [{+smoke}] to open it." );
	}
}

bind_menu_key()
{
    self endon( "disconnect" );

    wait 0.25;
    self iprintln( "^3Admin tip:^7 bind P manually with ^2bind p \"openscriptmenu ngx_admin_hotkey open\"^7 if your client profile lost it." );
}

menu_hotkey_open( args )
{
    if ( !isDefined( self.pers[ "ngx_admin_init" ] ) || !self.pers[ "ngx_admin_init" ] )
    {
        self init_player();
    }

    if ( self should_ignore_open_trigger() )
    {
        return;
    }

    logPrint( "NGXADMIN;hotkey;" + self.name + ";" + self.number + ";\n" );
    self open_from_command();
}

watch_disconnect_cleanup()
{
    self waittill( "disconnect" );
    self close_menu();
}

watch_toggle_menu()
{
    self endon( "disconnect" );

    for ( ;; )
    {
        while ( !self fragbuttonpressed() || !self secondaryoffhandbuttonpressed() )
        {
            wait 0.05;
        }

        if ( !self should_ignore_open_trigger() )
        {
            logPrint( "NGXADMIN;combo;" + self.name + ";" + self.number + ";\n" );
            self open_from_command();
        }

        while ( self fragbuttonpressed() && self secondaryoffhandbuttonpressed() )
        {
            wait 0.05;
        }
    }
}

should_ignore_open_trigger()
{
    now = getTime();

    if ( isDefined( self.ngx_admin_last_open_time ) && ( now - self.ngx_admin_last_open_time ) < 350 )
    {
        return true;
    }

    self.ngx_admin_last_open_time = now;
    return false;
}

toggle_from_command()
{
    self open_from_command();
}

open_from_command()
{
    self evaluate_admin_access();
    self sync_admin_ui_state();

    if ( !self has_admin_access() )
    {
        logPrint( "NGXADMIN;denied;" + self.name + ";" + self.number + ";\n" );
        self iprintln( "^1No admin access for the in-game admin menu." );
        return;
    }

    if ( self.ngx_admin_menu_open )
    {
        logPrint( "NGXADMIN;stale_open_reset;" + self.name + ";" + self.number + ";\n" );
    }

    logPrint( "NGXADMIN;open;" + self.name + ";" + self.number + ";\n" );
    self closeMenu();
    self closeInGameMenu();
    self open_main_menu();
}

get_admin_guid()
{
    guid = self getguid() + "";

    if ( guid == "" || guid == "0" )
    {
        return "";
    }

    return guid;
}

get_admin_ip()
{
    ip = self getIP() + "";

    if ( ip == "" || ip == "0.0.0.0" )
    {
        return "";
    }

    return ip;
}

get_admin_key()
{
    guid = self get_admin_guid();

    if ( guid != "" )
    {
        return guid;
    }

    ip = self get_admin_ip();

    if ( ip != "" )
    {
        return "ip:" + ip;
    }

    return "";
}

evaluate_admin_access()
{
    guid = self get_admin_guid();
    ip = self get_admin_ip();
    adminKey = self get_admin_key();

    self.pers[ "ngx_admin_allowed" ] = false;

    if ( getdvar( "ngx_admin_share" ) == "1" )
    {
        self.pers[ "ngx_admin_allowed" ] = true;
        self sync_admin_ui_state();
        return true;
    }

    if ( adminKey == "" )
    {
        self sync_admin_ui_state();
        return false;
    }

    firstHost = getdvar( "ngx_admin_first_is_host" );

    if ( firstHost != "0" )
    {
        if ( firstHost == "1" )
        {
            setdvar( "ngx_admin_first_is_host", adminKey );
            println( "NGX admin first host locked to " + adminKey );
            firstHost = adminKey;
        }

        if ( firstHost == adminKey || ( guid != "" && firstHost == guid ) || ( ip != "" && firstHost == ip ) )
        {
            self.pers[ "ngx_admin_allowed" ] = true;
        }
    }

    guidDvar = getdvar( "ngx_admin_guids" );

    if ( guidDvar != "" )
    {
        guids = strtok( guidDvar, "," );

        for ( i = 0; i < guids.size; i++ )
        {
            if ( adminKey == guids[ i ] || ( guid != "" && guid == guids[ i ] ) || ( ip != "" && ip == guids[ i ] ) )
            {
                self.pers[ "ngx_admin_allowed" ] = true;
            }
        }
    }

    self sync_admin_ui_state();
    return self.pers[ "ngx_admin_allowed" ];
}

has_admin_access()
{
    return ( isDefined( self.pers[ "ngx_admin_allowed" ] ) && self.pers[ "ngx_admin_allowed" ] );
}

sync_admin_ui_state()
{
    // Keep the admin tools accessible directly without advertising them in the pause menu.
    visible = "0";
    fallEnabled = getdvar( "ngx_admin_fall_damage" ) != "0";
    fallState = Ternary( fallEnabled, "^2ON", "^1OFF" );
    accessState = Ternary( self has_admin_access(), "^2Admin", "^1Locked" );
    mapName = getdvar( "mapname" );

    action0 = "";
    action1 = "";
    action2 = "";
    action3 = "";

    if ( self has_admin_access() )
    {
        action0 = "Restart Current Map";
        action1 = "Respawn Yourself";
        action2 = "Fall Damage: " + fallState;
        action3 = "Change Map";
    }

    self setClientDvars(
        "ngx_admin_visible", visible,
        "ngx_admin_title", "^5Control Panel",
        "ngx_admin_action_0", action0,
        "ngx_admin_action_1", action1,
        "ngx_admin_action_2", action2,
        "ngx_admin_action_3", action3,
        "ngx_admin_info_0", fmt("^5Map:^7 %s\n^5Access:^7 %s\n^5Fall damage:^7 %s", mapName, accessState, fallState),
        "ngx_admin_info_1", "^5Actions:^7 restart the current map, respawn yourself, or toggle fall damage without leaving the server.",
        "ngx_admin_info_2", "^5Navigation:^7 use ^2Leaderboards^7 to go back, or ^2Change Map^7 to open the admin map browser."
    );
}

sync_all_admin_ui_state()
{
    players = getentarray( "player", "classname" );

    for ( i = 0; i < players.size; i++ )
    {
        if ( isDefined( players[ i ] ) )
        {
            players[ i ] sync_admin_ui_state();
        }
    }
}

refresh_admin_maps()
{
    self.ngx_admin_maps = scripts\mp\ngx_admin_generated::get_maps();
}

close_menu()
{
    if ( isDefined( self.ngx_admin_menu_open ) && self.ngx_admin_menu_open )
    {
        logPrint( "NGXADMIN;close;" + self.name + ";" + self.number + ";\n" );
    }

    self notify( "ngx_admin_menu_session" );
    self.ngx_admin_menu_open = false;
    self closeMenu();
    self closeInGameMenu();
}

open_main_menu()
{
    self.ngx_admin_page = 0;
    self open_named_menu( "ngx_admin_main" );
}

open_named_menu( name )
{
    self.ngx_admin_menu_open = true;
    self openMenu( name );
}

menu_admin_open( args )
{
    self evaluate_admin_access();
    self sync_admin_ui_state();

    if ( !self has_admin_access() )
    {
        self closeMenu();
        self closeInGameMenu();
        self iprintln( "^1No admin access for the admin tab." );
        return;
    }

    self.ngx_admin_menu_open = true;
    logPrint( "NGXADMIN;esc_open;" + self.name + ";" + self.number + ";\n" );
}

menu_admin_close( args )
{
    self.ngx_admin_menu_open = false;
}

menu_admin_action( args )
{
    self evaluate_admin_access();

    if ( !self has_admin_access() )
    {
        self close_menu();
        self iprintln( "^1No admin access for the admin tab." );
        return;
    }

    if ( args.size < 2 )
    {
        return;
    }

    self handle_menu_action( args[ 1 ] );
}

menu_callback_router( response )
{
    self evaluate_admin_access();

    if ( !self has_admin_access() )
    {
        self close_menu();
        self iprintln( "^1No admin access for the in-game admin menu." );
        return;
    }

    if ( !isDefined( response ) || response == "" )
    {
        return;
    }

    if ( response == "open" )
    {
        self.ngx_admin_menu_open = true;
        return;
    }

    if ( response == "close" )
    {
        self close_menu();
        return;
    }

    parts = strTok( response, "|" );
    if ( !parts.size )
    {
        return;
    }

    switch ( parts[ 0 ] )
    {
        case "map":
            if ( parts.size < 2 )
            {
                return;
            }

            mapName = parts[ 1 ];
            mapLabel = self get_map_label( mapName );
            if ( mapLabel == "" )
            {
                mapLabel = mapName;
            }

            self close_menu();
            self thread rotate_to_map( mapName, mapLabel );
            return;

        case "action":
            if ( parts.size >= 2 )
            {
                self handle_menu_action( parts[ 1 ] );
            }
            return;
    }
}

handle_menu_action( action )
{
    switch ( action )
    {
        case "home":
            self open_main_menu();
            return;

        case "maps":
            self open_named_menu( "ngx_admin_page_0" );
            return;

        case "restart":
            self close_menu();
            self thread restart_current_map();
            return;

        case "toggle_fall_damage":
            self close_menu();
            self toggle_fall_damage();
            return;

        case "respawn_self":
            self close_menu();
            self respawn_self();
            return;
    }
}

toggle_fall_damage()
{
    enabled = getdvar( "ngx_admin_fall_damage" ) != "0";
    newValue = Ternary( enabled, "0", "1" );
    stateText = Ternary( newValue == "0", "^1disabled", "^2enabled" );

    setdvar( "ngx_admin_fall_damage", newValue );
    self sync_all_admin_ui_state();
    logPrint( "NGXADMIN;fall_damage;" + self.name + ";" + self.number + ";state=" + newValue + ";\n" );

    self broadcast_admin_message( "^2Admin ^7" + self.name + " ^7set fall damage to " + stateText );
}

respawn_self()
{
    if ( game["state"] == "end" )
    {
        self iprintln( "^1Respawn is disabled while the map is ending." );
        return;
    }

    if ( self.sessionstate == "playing" )
    {
        self iprintln( "^3You are already alive." );
        return;
    }

    if ( !isDefined( self.pers["team"] ) || self.pers["team"] == "spectator" )
    {
        self sr\game\_teams::setTeam( "allies" );
    }

    logPrint( "NGXADMIN;respawn;" + self.name + ";" + self.number + ";\n" );
    self sr\utils\_common::respawn();
    self iprintlnbold( "^2Respawned." );
}

broadcast_admin_message( text )
{
    players = getentarray( "player", "classname" );

    for ( i = 0; i < players.size; i++ )
    {
        if ( isDefined( players[ i ] ) )
        {
            players[ i ] iprintlnbold( text );
        }
    }
}

restart_current_map()
{
    mapName = getdvar( "mapname" );
    mapLabel = self get_map_label( mapName );

    if ( mapLabel == "" )
    {
        mapLabel = mapName;
    }

    self thread rotate_to_map( mapName, mapLabel );
}

rotate_to_map( mapName, mapLabel )
{
    if ( isDefined( level.ngx_admin_mapchange_in_progress ) && level.ngx_admin_mapchange_in_progress )
    {
        return;
    }

    level.ngx_admin_mapchange_in_progress = true;

    println( "NGX admin map change requested by " + self.name + " -> " + mapName );

    players = getentarray( "player", "classname" );

    for ( i = 0; i < players.size; i++ )
    {
        if ( isDefined( players[ i ] ) )
        {
            players[ i ] iprintlnbold( "^2Admin ^7" + self.name + " ^7loaded ^5" + mapLabel );
        }
    }

    setdvar( "g_gametype", "deathrun" );
    setdvar( "sv_mapRotationCurrent", "gametype deathrun map " + mapName );

    wait 0.25;
    exitLevel( false );
}

get_map_label( mapName )
{
    if ( !isDefined( self.ngx_admin_maps ) )
    {
        return "";
    }

    for ( i = 0; i < self.ngx_admin_maps.size; i++ )
    {
        if ( self.ngx_admin_maps[ i ].name == mapName )
        {
            return self.ngx_admin_maps[ i ].label;
        }
    }

    return "";
}
