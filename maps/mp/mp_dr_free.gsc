main()
{
level.spawn["player"] = spawn("script_origin", level.spawn["allies"][0].origin);
level.spawn["player"].angles = level.spawn["allies"][0].angles;
level.spawn["player"] placeSpawnPoint();
trigger = spawn("trigger_radius", (948.234, 2095.15, -2159.88), 0, 300, 300);
trigger.targetname = "endmap_trig";
trigger.radius = 300;
	maps\mp\_load::main();
 	ambientPlay("ambient1");

	level.fire = loadFX("fire/firelp_barrel_pm");
	level.java = loadFX("explosions/belltower_explosion");
	level.flare = loadFX("deathrun/flare");

	game["allies"] = "marines";
	game["axis"] = "opfor";
	game["attackers"] = "axis";
	game["defenders"] = "allies";
	game["allies_soldiertype"] = "desert";
	game["axis_soldiertype"] = "desert";

	level.dvar["time_limit"]=4.5;
	setdvar( "r_specularcolorscale", "1" );
	setdvar("r_glowbloomintensity0",".25");
	setdvar("r_glowbloomintensity1",".25");
	setdvar("r_glowskybleedintensity0",".3");
	SetDvar( "env_fog", "1" );
	SetDvar( "env_fog_start_distance", "200" );
	SetDvar( "env_fog_half_distance", "480" );
	setdvar("compassmaxrange","1800");

	setExpFog(100, 1000, 0.2, 0.25, 0.5, 0.0);

	thread secret_door();
	thread secret_teleport1();
	thread secret_teleport2();
	thread music();
	thread begin();
	thread music2();
	thread music3();
	thread teleport1();
	thread teleport2();
	thread teleport3();
	thread teleport4();
	thread teleport5();
	thread teleport6();
	thread teleport7();
	thread teleport8();
	thread teleport9();
	thread teleport10();
	thread teleport11();

	thread trap1();
	thread trap3();
	thread trap4();
	thread trap5();
	thread trap6();
	thread trap7();
	thread trap8();
	thread trap9();
	thread trap10();
	thread trap11();

	thread umbrella();

	thread old();
	thread old2();
	thread sniper();
	thread knife();
	thread bounce();
	thread end_fly();
	thread jumproom();
	thread addTestClients();


////Trigger-List////

	addTriggerToList( "trap1_trigger" );
	addTriggerToList( "trap3_trigger" );
	addTriggerToList( "trap4_trigger" );
	addTriggerToList( "trap5_trigger" );
	addTriggerToList( "trap6_trigger" );
	addTriggerToList( "trap7_trigger" );
	addTriggerToList( "trap8_trigger" );
	addTriggerToList( "trap9_trigger" );
	addTriggerToList( "trap10_trigger" );
	addTriggerToList( "trap11_trigger" );
}

addTriggerToList( name )
{
    if( !isDefined( level.trapTriggers ) )
        level.trapTriggers = [];
    level.trapTriggers[level.trapTriggers.size] = getEnt( name, "targetname" );
}

isMapEnt( ent )
{
	if( !isDefined( ent ) )
		return false;

	return isDefined( ent.origin );
}

isRoomPlayerValid( player )
{
	return maps\mp\_activator_guard::hasOrigin( player );
}

isRoomActivatorValid()
{
	return maps\mp\_activator_guard::hasOrigin( level.activ );
}

getRoomActivatorName()
{
	return maps\mp\_activator_guard::getName( level.activ, "Activator" );
}


	secret_door()
{
	trig = getEnt ("trigger_door", "targetname");
	dor = getEnt ("door_brush", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( dor ) )
		return;
{
	trig waittill ("trigger", player);

	hud_clock = NewHudElem();
	hud_clock.alignX = "center";
	hud_clock.alignY = "middle";
	hud_clock.horzalign = "center";
	hud_clock.vertalign = "middle";
	hud_clock.alpha = 1;
	hud_clock.x = 0;
	hud_clock.y = 0;
	hud_clock.font = "objective";
	hud_clock.fontscale = 2;
	hud_clock.glowalpha = 5;
	hud_clock.glowcolor = (9,9,9);
	hud_clock.label = &"^3ERIK's Room Opened";
    hud_clock SetPulseFX( 40, 5400, 200 );
	dor moveZ ( 114, 5 );
}
}
	secret_teleport1()
{
	trig = getEnt ("trigger_secret", "targetname");
	target = getEnt ("target_secret", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
}
}


	secret_teleport2()
{
	trig = getEnt ("trigger_out", "targetname");
	target = getEnt ("target_out", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);
	player GiveWeapon( "tomahawk_mp" );
	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	player switchToWeapon( "tomahawk_mp" );
}
}

	music()
{
	trig = getEnt ("trigger_music1", "targetname");
	if( !isMapEnt( trig ) )
		return;
{
	trig waittill ("trigger", player );

	AmbientStop( 2 );

	wait 1 ;

	AmbientPlay( "ambient2" );
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
}
}

	music2()
{
	trig = getEnt ("trigger_music2", "targetname");
	if( !isMapEnt( trig ) )
		return;
{
	trig waittill ("trigger", player );

	AmbientStop( 2 );
	player GiveWeapon( "m40a3_mp" );
	wait 1 ;
	player switchToWeapon( "m40a3_mp" );
	AmbientPlay( "ambient3" );
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
}
}

	music3()
{
	trig = getEnt ("music3_trigger", "targetname");
	if( !isMapEnt( trig ) )
		return;
{
	trig waittill ("trigger", player );

	AmbientStop( 2 );

	wait 1 ;

	AmbientPlay( "ambient5" );
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
}
}


begin()
{
	door = getEnt ("begin_door", "targetname");
	fx = getEnt ("begin_flare", "targetname");
	if( !isMapEnt( door ) || !isMapEnt( fx ) )
		return;

{
	wait 14 ;
	playFx(level.flare, fx.origin);
	door moveZ ( -160, 5 );
}
}

teleport1()
{
	trig = getEnt ("teleport1_trigger", "targetname");
	target = getEnt ("teleport1_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}


teleport2()
{
	trig = getEnt ("teleport2_trigger", "targetname");
	target = getEnt ("teleport2_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
}
}


teleport3()
{
	trig = getEnt ("teleport3_trigger", "targetname");
	target = getEnt ("teleport3_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}


teleport4()
{
	trig = getEnt ("teleport4_trigger", "targetname");
	target = getEnt ("teleport1_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}


teleport5()
{
	trig = getEnt ("teleport5_trigger", "targetname");
	target = getEnt ("teleport4_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}

teleport6()
{
	trig = getEnt ("teleport6_trigger", "targetname");
	target = getEnt ("teleport2_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}

teleport7()
{
	trig = getEnt ("teleport7_trigger", "targetname");
	target = getEnt ("teleport7_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}


teleport8()
{
	trig = getEnt ("teleport8_trigger", "targetname");
	target = getEnt ("teleport8_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}

teleport9()
{
	trig = getEnt ("teleport9_trigger", "targetname");
	target = getEnt ("teleport9_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}

teleport10()
{
	trig = getEnt ("teleport10_trigger", "targetname");
	target = getEnt ("teleport7_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}

teleport11()
{
	trig = getEnt ("teleport11_trigger", "targetname");
	target = getEnt ("teleport3_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	for(;;)
	{
	trig waittill ("trigger", player);

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
	}
	}


umbrella()
{
	trig = getEnt ("umbrella_trigger", "targetname");
	door = getEnt ("umbrella_door", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( door ) )
		return;
{
	trig waittill ("trigger", player );

	door moveZ ( 100, 5 );

	AmbientStop( 2 );

	wait 1 ;

	AmbientPlay( "ambient6" );
}
}


	trap1()
{
    trig = getEnt( "trap1_trigger", "targetname" );
    brush = getEnt( "trap1_brush", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;
{
	trig waittill ("trigger", player );

	if (isDefined(brush) && isDefined(brush.origin)) brush delete();

	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
}
}

trap3()
{
    trig = getEnt( "trap3_trigger", "targetname" );
    brush = getEnt( "trap3_brush", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;

	trig waittill ("trigger", player );
{
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();

	brush rotatepitch (360,2);
}
}


trap4()
{
    trig = getEnt( "trap4_trigger", "targetname" );
    brush = getEnt( "trap4_brush", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;
{
	trig waittill ("trigger", player );

	if (isDefined(trig) && isDefined(trig.origin)) trig delete();

	brush moveY( 384, 3 );

	brush waittill("movedone");

	brush moveZ( -600, 3 );

	brush waittill("movedone");

	if (isDefined(brush) && isDefined(brush.origin)) brush delete();
}
}

trap5()
{
    trig = getEnt( "trap5_trigger", "targetname" );
    brush = getEnt( "trap5_brush", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;

	trig waittill( "trigger" );

	while(1)
{
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();

	brush moveZ( 64, 2 );

	wait 2;

	brush moveZ( -64, 2 );

	wait 2;
}
}

	trap6()
{
    trig = getEnt( "trap6_trigger", "targetname" );
	brush1 = getEnt( "tarp6_brush1", "targetname" );
	brush2 = getEnt( "tarp6_brush2", "targetname" );
	brush3 = getEnt( "tarp6_brush3", "targetname" );
	brush4 = getEnt( "tarp6_brush4", "targetname" );

	fx1 = getEnt( "trap6_origin1", "targetname" );
	fx2 = getEnt( "trap6_origin2", "targetname" );
	fx3 = getEnt( "trap6_origin3", "targetname" );
	fx4 = getEnt( "trap6_origin4", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( fx1 ) || !isMapEnt( fx2 ) || !isMapEnt( fx3 ) || !isMapEnt( fx4 ) )
		return;
{
	trig waittill ("trigger", player );
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
	if (isDefined(brush1) && isDefined(brush1.origin)) brush1 delete();
	fx1 playsound("explo");
	playFx(level.java, fx1.origin);
	wait 1.5;
	if (isDefined(brush2) && isDefined(brush2.origin)) brush2 delete();
	fx2 playsound("explo");
	playFx(level.java, fx2.origin);
	wait 1.5;
	if (isDefined(brush3) && isDefined(brush3.origin)) brush3 delete();
	fx3 playsound("explo");
	playFx(level.java, fx3.origin);
	wait 1.5;
	if (isDefined(brush4) && isDefined(brush4.origin)) brush4 delete();
	fx4 playsound("explo");
	playFx(level.java, fx4.origin);
	wait 1.5;
}
}

trap7()
{
    trig = getEnt( "trap7_trigger", "targetname" );
    brush = getEnt( "trap7_brush", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;

	trig waittill( "trigger" );

	while(1)
{
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
	brush rotateyaw (720,3);
	brush waittill ("rotatedone");
	wait 4 ;
}
}

trap8()
{
    trig = getEnt( "trap8_trigger", "targetname" );
    brush = getEnt( "trap8_brush", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;
{
	trig waittill ("trigger", player );

	if (isDefined(trig) && isDefined(trig.origin)) trig delete();

	brush movey( -20, 2 );

	wait 6;

	brush movey( 20, 2 );
}
}

trap9()
{
    trig = getEnt( "trap9_trigger", "targetname" );
    brush1 = getEnt( "trap9_brush1", "targetname" );
    brush2 = getEnt( "trap9_brush2", "targetname" );
    brush3 = getEnt( "trap9_brush3", "targetname" );
	if( !isMapEnt( trig ) || !isMapEnt( brush1 ) || !isMapEnt( brush2 ) || !isMapEnt( brush3 ) )
		return;

	trig waittill ("trigger", player );
	while(1)
	{
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();

	brush1 rotateyaw (720,4);
	brush2 rotateyaw (720,4);
	brush3 rotateyaw (720,4);
	brush1 waittill ("rotatedone");
	brush1 rotateyaw (-720,4);
	brush2 rotateyaw (-720,4);
	brush3 rotateyaw (-720,4);
	brush1 waittill ("rotatedone");

}
}

trap10()
{
	brush = getent ("trap10_brush1", "targetname");
	trig = getent ("trap10_trigger", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;

	trig waittill("trigger");
	while(1)
{
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
	brush rotatepitch (720,4);
	wait 0.5;
}
}

trap11()
{
	brush = getent ("trap11_brush1", "targetname");
	trig = getent ("trap11_trigger", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( brush ) )
		return;

	trig waittill("trigger");
	while(1)
{
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
	brush rotatepitch (720,4);
	wait 0.5;
}
}

old()
{
	level.old = getEnt( "old_jumper_trigger2", "targetname" );
    trig = level.old;
	target = getEnt ("teleport8_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	trig waittill ("trigger", player);
{
	iPrintlnBold( " ^5" + player.name + " ^5 Picked Old^9!" );
	if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ SetOrigin(target.origin);
	if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ SetPlayerAngles( target.angles );
	AmbientPlay( "ambient5" );
	if (isDefined(trig) && isDefined(trig.origin)) trig delete();
}
}

old2()
{
    trig = getEnt( "old_jumper_trigger", "targetname" );
	target = getEnt ("teleport4_target", "targetname");
	if( !isMapEnt( trig ) || !isMapEnt( target ) )
		return;

	del1 = getEnt ("teleport9_trigger", "targetname");
	del2 = getEnt ("teleport5_trigger", "targetname");

	while(1)
{
	trig waittill ("trigger", player);

	if (isDefined(del1) && isDefined(del1.origin)) del1 delete();
	if (isDefined(del2) && isDefined(del2.origin)) del2 delete();

    if (isDefined(level.knife) && isDefined(level.knife.origin)) level.knife delete();
    if (isDefined(level.bounce) && isDefined(level.bounce.origin)) level.bounce delete();
    if (isDefined(level.sniper) && isDefined(level.sniper.origin)) level.sniper delete();

	player SetOrigin(target.origin);
	player SetPlayerAngles( target.angles );
}
}



sniper()
{
level.sniper = getent( "sniper_trigger", "targetname");
level.snipe_trig = level.sniper;
level.jsnipe = getEnt( "jumper_sniper_target", "targetname" );
level.asnipe = getEnt( "acti_sniper_target", "targetname" );
if( !isMapEnt( level.sniper ) || !isMapEnt( level.jsnipe ) || !isMapEnt( level.asnipe ) )
	return;

while(1)
{
	level.sniper waittill("trigger", player);
	///////RESPECT SCRIPT/////////////////////////
	if(!player sr\api\_deathrun::order())
		continue;
	///////RESPECT SCRIPT END/////////////////////////
	if( !isDefined( level.sniper ) )
		return;
	if( !isRoomPlayerValid( player ) || !isRoomActivatorValid() )
		continue;

    if (isDefined(level.knife) && isDefined(level.knife.origin)) level.knife delete();
    if (isDefined(level.bounce) && isDefined(level.bounce.origin)) level.bounce delete();
    if (isDefined(level.old) && isDefined(level.old.origin)) level.old delete();

	AmbientStop( 4 );
	AmbientPlay( "ambient4" );

	if (isDefined(level.snipe_trig) && isDefined(level.snipe_trig.origin)) level.snipe_trig delete();
	player SetPlayerAngles( level.jsnipe.angles );
	player setOrigin( level.jsnipe.origin );
	if (isRoomActivatorValid()) level.activ setPlayerangles( level.asnipe.angles );
	if (isRoomActivatorValid()) level.activ setOrigin( level.asnipe.origin );

	player TakeAllWeapons();
	if (isRoomActivatorValid()) level.activ TakeAllWeapons();
	player GiveWeapon( "m40a3_mp" );
	player giveweapon( "remington700_mp");
	player SetWeaponAmmoStock( "m40a3_mp", 9999 );
	player SetWeaponAmmoStock( "remington700_mp", 9999 );
	if (isRoomActivatorValid()) level.activ GiveWeapon( "m40a3_mp" );
	if (isRoomActivatorValid()) level.activ giveweapon( "remington700_mp");
	if (isRoomActivatorValid()) level.activ SetWeaponAmmoStock( "m40a3_mp", 9999 );
	if (isRoomActivatorValid()) level.activ SetWeaponAmmoStock( "remington700_mp", 9999 );
	player switchToWeapon( "m40a3_mp" );
	if (isRoomActivatorValid()) level.activ SwitchToWeapon( "m40a3_mp" );
	iPrintlnBold( "^9J^3umper ^9A^3ttack^9!!!" );

	while( isRoomPlayerValid( player ) && isRoomActivatorValid() )
		wait 1;

	return;
}
}

knife()
{
	level.knife = getEnt( "knife_trigger", "targetname");
    jump = getEnt ("jumper_knife_target", "targetname");
    acti = getEnt ("acti_knife_target", "targetname");
	if( !isMapEnt( level.knife ) || !isMapEnt( jump ) || !isMapEnt( acti ) )
		return;

     while(1)
    {
        level.knife waittill( "trigger", player );
		///////RESPECT SCRIPT/////////////////////////
        if(!player sr\api\_deathrun::order())
            continue;
	///////RESPECT SCRIPT END/////////////////////////
        if( !isDefined( level.knife ) )
            return;
        if( !isRoomPlayerValid( player ) || !isRoomActivatorValid() )
            continue;

        if (isDefined(level.sniper) && isDefined(level.sniper.origin)) level.sniper delete();
        if (isDefined(level.old) && isDefined(level.old.origin)) level.old delete();
        if (isDefined(level.bounce) && isDefined(level.bounce.origin)) level.bounce delete();

		player SetPlayerAngles( jump.angles );
        player setOrigin( jump.origin );
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ setPlayerangles( acti.angles );
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ setOrigin( acti.origin );

		wait 0.5;
        ambientStop( 1.5 );
        ambientPlay("ambient3");

		player takeallweapons();
		player GiveWeapon( "knife_mp" );
        player SwitchtoWeapon( "knife_mp" );

        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ takeallweapons();
		if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ GiveWeapon( "knife_mp" );
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ SwitchtoWeapon( "knife_mp" );

        player FreezeControls(1);
		if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ FreezeControls(1);

		noti = SpawnStruct();
            noti.titleText = "Knife Room";
            if (isRoomActivatorValid()) noti.notifyText = getRoomActivatorName() + " ^9V^3S^7 " + player.name;
            noti.duration = 6;
            noti.glowcolor = (1.0, 0, 0);
            players = getEntArray("player", "classname");
            for(i=0;i<players.size;i++)
            players[i] thread maps\mp\gametypes\_hud_message::notifyMessage( noti );
            wait 2;

        wait 5;

        iPrintLnBold("^9F^3ight");

        wait 2;

		player FreezeControls(0);
		if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ FreezeControls(0);

        while( isRoomPlayerValid( player ) && isRoomActivatorValid() )
            wait 1;

    }
}

bounce()
{
    level.bounce = getEnt( "jump_trigger", "targetname");
    jump = getEnt ("jumper_jump_target", "targetname");
    acti = getEnt ("acti_jump_target", "targetname");
	if( !isMapEnt( level.bounce ) || !isMapEnt( jump ) || !isMapEnt( acti ) )
		return;

     while(1)
    {
        level.bounce waittill( "trigger", player );
		///////RESPECT SCRIPT/////////////////////////
        if(!player sr\api\_deathrun::order())
            continue;
	///////RESPECT SCRIPT END/////////////////////////
        if( !isDefined( level.bounce ) )
            return;
        if( !isRoomPlayerValid( player ) || !isRoomActivatorValid() )
            continue;

        if (isDefined(level.sniper) && isDefined(level.sniper.origin)) level.sniper delete();
        if (isDefined(level.old) && isDefined(level.old.origin)) level.old delete();
        if (isDefined(level.knife) && isDefined(level.knife.origin)) level.knife delete();

        player SetPlayerAngles( jump.angles );
        player setOrigin( jump.origin );
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ setPlayerangles( acti.angles );
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ setOrigin( acti.origin );

        wait 0.5;
        ambientStop( 1.5 );
        ambientPlay("ambient7");

        player TakeAllWeapons();
        player GiveWeapon( "knife_mp" );
        player SwitchtoWeapon( "knife_mp" );

        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ TakeAllWeapons();
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ GiveWeapon( "knife_mp" );
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ SwitchtoWeapon( "knife_mp" );

        player FreezeControls(1);
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ FreezeControls(1);

        noti = SpawnStruct();
            noti.titleText = "Jump Room";
            if (isRoomActivatorValid()) noti.notifyText = getRoomActivatorName() + " ^9V^3S^7 " + player.name;
            noti.duration = 6;
            noti.glowcolor = (1.0, 0.4, 1.0);
            players = getEntArray("player", "classname");
            for(i=0;i<players.size;i++)
            players[i] thread maps\mp\gametypes\_hud_message::notifyMessage( noti );
            wait 2;

        iPrintLnBold("^9F^3ight");

        wait 2;

        player FreezeControls(0);
        if (maps\mp\_activator_guard::hasOrigin(level.activ)) level.activ FreezeControls(0);

        while( isRoomPlayerValid( player ) && isRoomActivatorValid() )
            wait 1;

    }
}

jumproom()
{
	brush1 = getent ("jumproom_brush3", "targetname");
	brush2 = getent ("jumproom_brush4", "targetname");
	if( !isMapEnt( brush1 ) || !isMapEnt( brush2 ) )
		return;

	while(1)
	{
	brush1 moveZ(80,3);
	wait 3;
	brush1 moveZ(-80,3);
	brush2 moveZ(80,3);
	wait 3;
	brush2 moveZ(-80,3);
}
}

end_fly()
{
	jumpx = getent ("jump_trig","targetname");
	air1 = getent ("nub1","targetname");
	air2 = getent ("nub2","targetname");
	air3 = getent ("nub3","targetname");
	air4 = getent ("nub4","targetname");
	if( !isMapEnt( jumpx ) || !isMapEnt( air1 ) || !isMapEnt( air2 ) || !isMapEnt( air4 ) )
		return;

	time = 1;
	for(;;)
	{
		jumpx waittill ("trigger",user);
		if (user istouching(jumpx))
		{
			//throw = user.origin + (100, 100, 0);
			air = spawn ("script_model",(0,0,0));
			air.origin = user.origin;
			air.angles = user.angles;
			user linkto (air);
			air moveto (air1.origin, time);
			wait 0.5;
			air moveto (air2.origin, time);
			wait 0.5;
			air moveto (air4.origin, time);
			wait 0.5;
			user unlink();
			wait 1;
		}
	}
}

addTestClients()
{
    setDvar("scr_testclients", "");
    wait 1;
    for(;;)
    {
        if(getdvarInt("scr_testclients") > 0)
            break;
        wait 1;
    }
    testclients = getdvarInt("scr_testclients");
    setDvar( "scr_testclients", 0 );
    for(i=0;i<testclients;i++)
    {
        ent[i] = addtestclient();

        if (!isdefined(ent[i]))
        {
            println("Could not add test client");
            wait 1;
            continue;
        }
        ent[i].pers["isBot"] = true;
        ent[i] thread TestClient("autoassign");
    }
    thread addTestClients();
}
TestClient(team)
{
    self endon( "disconnect" );

    while(!isdefined(self.pers["team"]))
        wait .05;

    self notify("menuresponse", game["menu_team"], team);
    wait 0.5;
}

