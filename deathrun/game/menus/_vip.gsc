#include sr\sys\_admins;
#include sr\sys\_events;
#include sr\api\_player;
#include sr\utils\_common;

main()
{
	level.vip_menuoption = [];
	level.vip_menuoption["name"] = [];
	level.vip_menuoption["script"] = [];

	addMenuOption("^1Give Life", ::menu_GiveLife);
	addMenuOption("^1Respawn", ::menu_Respawn);
	addMenuOption("^2Bounce Up", ::menu_Bounce);
	addMenuOption("^2Speed Boost", ::menu_SpeedBoost);
	addMenuOption("^2Jump Boost", ::menu_JumpBoost);
	addMenuOption("^2Gravity Boost", ::menu_GravityBoost);
	addMenuOption("^2Health Boost", ::menu_HealthBoost);
	addMenuOption("^1Juggernaut", ::menu_Jugga);
	addMenuOption("^2Shovel", ::menu_Shovel);
	addMenuOption("^1Doggy Style", ::menu_Dog);
	addMenuOption("^1Party Mode", ::menu_PartyMode);

	cmd("player", "vipmenu", ::cmd_VIPMenu);
	cmd("player", "vip", ::cmd_VIPMenu);
	cmd("player", "vipbounce", ::cmd_VIPBounce);
	cmd("player", "bounceup", ::cmd_VIPBounce);

	event("connect", ::onConnect);
	event("spawn", ::onSpawn);
}

onConnect()
{
	self.invipmenu = false;
	self thread bind_vip_hotkey(false, true);
}

onSpawn()
{
	self thread bind_vip_hotkey(true, true);
}

bind_vip_hotkey(silent, persist)
{
	self endon("disconnect");

	if (isDefined(silent) && silent)
		wait 1;
	else wait 3;

	if (!(self canUseVIPMenu()))
		return;

	self clientCmd("set ngx_vipcmd say !vipmenu");
	wait 0.1;
	self clientCmd("set ngx_vipbouncecmd say !vipbounce");
	wait 0.1;
	self clientCmd("bind o vstr ngx_vipcmd");

	if (isDefined(persist) && persist)
	{
		wait 0.1;
		self clientCmd("writeconfig");
	}

	if (!isDefined(silent) || !silent)
		self iPrintLn("^2VIP hotkey:^7 press ^5O ^7to open the VIP menu. Bounce bind:^7 ^5bind <key> vstr ngx_vipbouncecmd");
}

cmd_VIPMenu(args)
{
	if (!(self canUseVIPMenu()))
	{
		self iPrintLn("^1VIP menu reserved to VIP/admin.");
		return;
	}

	if (self.invipmenu)
	{
		self endMenu();
		return;
	}

	if (self.sessionstate == "playing")
	{
		for (; self.sessionstate == "playing" && !self isOnGround(); wait 0.05) {}
	}

	self openVipMenu();
}

cmd_VIPBounce(args)
{
	if (!(self canUseVIPMenu()))
	{
		self iPrintLn("^1Bounce Up reserved to VIP/admin.");
		return;
	}

	self vipBounce(true);
}

canUseVIPMenu()
{
	return (self sr\sys\_admins::isVIP()) || (self sr\sys\_admins::isRole("admin"));
}

openVipMenu()
{
	if (self.invipmenu)
		return;

	self closeMenu();
	self closeInGameMenu();

	self.invipmenu = true;
	self thread watchVipMenuState();
	self thread VipMenu();

	if (self.sessionstate == "playing")
	{
		self disableWeapons();
		self freezeControls(true);
	}

	self allowSpectateTeam("allies", false);
	self allowSpectateTeam("axis", false);
	self allowSpectateTeam("none", false);
}

watchVipMenuState()
{
	self endon("disconnect");
	self endon("close_vip_menu");

	self waittill("death");

	if (self.invipmenu)
		self endMenu();
}

endMenu()
{
	if (!self.invipmenu)
		return;

	self.invipmenu = false;

	if (isDefined(self.vipmenu))
	{
		for (i = 0; i < self.vipmenu.size; i++)
		{
			if (isDefined(self.vipmenu[i]))
				self.vipmenu[i] thread FadeOut(1, true);
		}
	}

	if (isDefined(self.vipmenubg))
		self.vipmenubg thread FadeOut(1);

	self thread Blur(2, 0);
	self enableWeapons();
	self freezeControls(false);
	self closeMenu();
	self closeInGameMenu();
	self allowSpectateTeam("allies", true);
	self allowSpectateTeam("axis", true);
	self allowSpectateTeam("none", true);

	self notify("close_vip_menu");
}

addMenuOption(name, script)
{
	index = level.vip_menuoption["name"].size;
	level.vip_menuoption["name"][index] = name;
	level.vip_menuoption["script"][index] = script;
}

VipMenu()
{
	self endon("close_vip_menu");
	self endon("disconnect");

	self thread Blur(0, 2);

	itemlist = "";
	self.vipmenu = [];

	for (i = 0; i < level.vip_menuoption["name"].size; i++)
		itemlist += level.vip_menuoption["name"][i] + "\n";

	self.vipmenu[0] = addTextHud(self, -200, 0, 0.6, "left", "top", "right", 0, 101);
	self.vipmenu[0] setShader("nightvision_overlay_goggles", 400, 650);
	self.vipmenu[0] thread FadeIn(0.5, true);

	self.vipmenu[1] = addTextHud(self, -200, 0, 0.5, "left", "top", "right", 0, 101);
	self.vipmenu[1] setShader("black", 400, 650);
	self.vipmenu[1] thread FadeIn(0.5, true);

	self.vipmenu[2] = addTextHud(self, -200, 89, 0.5, "left", "top", "right", 0, 102);
	self.vipmenu[2] setShader("line_vertical", 600, 22);
	self.vipmenu[2] thread FadeIn(0.5, true);

	self.vipmenu[3] = addTextHud(self, -190, 93, 1, "left", "top", "right", 0, 104);
	self.vipmenu[3] setShader("ui_host", 14, 14);
	self.vipmenu[3] thread FadeIn(0.5, true);

	self.vipmenu[4] = addTextHud(self, -165, 100, 1, "left", "middle", "right", 1.4, 103);
	self.vipmenu[4].color = (0, 1, 1);
	self.vipmenu[4] setText(itemlist);
	self.vipmenu[4] thread FadeIn(0.5, true);

	self.vipmenu[5] = addTextHud(self, -170, 300, 1, "left", "middle", "right", 1.4, 103);
	self.vipmenu[5] setText("^7Select: ^3[Right or Left Mouse]^7\nUse: ^3[[{+activate}]]^7\nLeave: ^3[[{+melee}]]");
	self.vipmenu[5] thread FadeIn(0.5, true);

	self.vipmenubg = addTextHud(self, 0, 0, 0.5, "left", "top", undefined, 0, 101);
	self.vipmenubg.horzAlign = "fullscreen";
	self.vipmenubg.vertAlign = "fullscreen";
	self.vipmenubg setShader("black", 640, 480);
	self.vipmenubg thread FadeIn(0.2);

	for (selected = 0; self.invipmenu; wait 0.05)
	{
		if (self meleeButtonPressed())
		{
			self endMenu();
			break;
		}

		if (self attackButtonPressed())
		{
			self playLocalSound("mouse_over");
			if (selected == level.vip_menuoption["name"].size - 1)
				selected = 0;
			else selected++;
		}

		if (self adsButtonPressed())
		{
			self playLocalSound("mouse_over");
			if (selected == 0)
				selected = level.vip_menuoption["name"].size - 1;
			else selected--;
		}

		self.vipmenu[2] moveOverTime(0.05);
		self.vipmenu[2].y = 89 + (16.8 * selected);
		self.vipmenu[3] moveOverTime(0.05);
		self.vipmenu[3].y = 93 + (16.8 * selected);

		if ((self adsButtonPressed() || self attackButtonPressed()) && !self useButtonPressed())
			wait 0.2;

		if (self useButtonPressed())
		{
			self thread [[level.vip_menuoption["script"][selected]]]();
			self endMenu();
			break;
		}
	}
}

menu_GiveLife()
{
	self deathrun\game\_game::giveLife();
	self iprintlnbold("^2Extra life granted.");
}

menu_Respawn()
{
	if (game["state"] == "end")
	{
		self iPrintLn("^1Respawn is disabled while the map is ending.");
		return;
	}

	if (self.sessionstate == "playing")
	{
		self iPrintLn("^3You are already alive.");
		return;
	}

	if (!isDefined(self.pers["team"]) || self.pers["team"] == "spectator")
		self sr\game\_teams::setTeam("allies");

	self sr\utils\_common::respawn();
	self iprintlnbold("^2Respawned.");
}

requireAlive(actionName)
{
	if (self.sessionstate == "playing")
		return true;

	self iPrintLn("^1You need to be alive to use " + actionName + ".");
	return false;
}

menu_Bounce()
{
	self vipBounce(false);
}

vipBounce(silent)
{
	if (!self requireAlive("Bounce Up"))
		return;

	self cheat();
	self bounce(self.origin, vectorNormalize((0, 0, 20)), 800, 2);

	if (!isDefined(silent) || !silent)
		self iprintlnbold("^2Boing!");
}

menu_SpeedBoost()
{
	if (!self requireAlive("Speed Boost"))
		return;

	self cheat();
	self sr\api\_player::setPlayerSpeed(230);
	self iprintlnbold("^2Speed Boost activated!");
}

menu_JumpBoost()
{
	if (!self requireAlive("Jump Boost"))
		return;

	self cheat();
	self sr\api\_player::setPlayerJumpHeight(60);
	self iprintlnbold("^2Jump Boost activated!");
}

menu_GravityBoost()
{
	if (!self requireAlive("Gravity Boost"))
		return;

	self cheat();
	self sr\api\_player::setPlayerGravity(500);
	self iprintlnbold("^2Gravity Boost activated!");
}

menu_HealthBoost()
{
	if (!self requireAlive("Health Boost"))
		return;

	self cheat();

	if (!isDefined(self.maxhealth) || self.maxhealth < 200)
		self.maxhealth = 200;

	self.health = self.maxhealth;
	self iprintlnbold("^2Health Boost activated!");
}

menu_Jugga()
{
	if (!self requireAlive("Juggernaut"))
		return;

	self takeAllWeapons();
	self SetMoveSpeedScale(1.3);
	self.maxhealth = 300;
	self.health = self.maxhealth;
	wait 0.5;
	self giveWeapon("saw_mp");
	self giveMaxAmmo("saw_mp");
	wait 0.05;
	self switchToWeapon("saw_mp");
	self iprintlnbold("^1You are now a Juggernaut!");
}

menu_Shovel()
{
	if (!self requireAlive("Shovel"))
		return;

	self cheat();
	self giveWeapon("saw_mp");
	self giveMaxAmmo("saw_mp");
	wait 0.05;
	self switchToWeapon("saw_mp");
	self iprintlnbold("^2Shovel equipped!");
}

menu_Dog()
{
	if (!self requireAlive("Doggy Style"))
		return;

	self detachAll();
	self takeAllWeapons();
	self giveWeapon("dog_mp");
	self switchToWeapon("dog_mp");
	self setModel("german_sheperd_dog");
	self iPrintLn("^1You're a dog now!");
}

menu_PartyMode()
{
	alias = fmt("end_map%d", randomIntRange(1, 9));
	thread sr\game\music\_main::play(alias);

	players = getEntArray("player", "classname");
	for (i = 0; i < players.size; i++)
	{
		if (isDefined(players[i]))
			players[i] iprintlnbold("^5" + self.name + " ^7started VIP Party Mode!");
	}
}

addTextHud(who, x, y, alpha, alignX, alignY, vert, fontScale, sort)
{
	if (isPlayer(who))
		hud = newClientHudElem(who);
	else hud = newHudElem();

	hud.x = x;
	hud.y = y;
	hud.alpha = alpha;
	hud.sort = sort;
	hud.alignX = alignX;
	hud.alignY = alignY;

	if (isDefined(vert))
		hud.horzAlign = vert;
	if (fontScale != 0)
		hud.fontScale = fontScale;

	return hud;
}

FadeOut(time, slide)
{
	if (isDefined(slide) && slide)
	{
		self moveOverTime(0.15);
		self.x += 250;
	}

	self fadeOverTime(time);
	self.alpha = 0;
	wait time;
	self destroy();
}

FadeIn(time, slide)
{
	if (isDefined(slide) && slide)
	{
		self.x += 250;
		self moveOverTime(0.15);
		self.x -= 250;
	}

	alpha = self.alpha;
	self.alpha = 0;
	self fadeOverTime(time);
	self.alpha = alpha;
}

Blur(start, end)
{
	self notify("vipmenu_newblur");
	self endon("vipmenu_newblur");
	self endon("disconnect");

	start *= 10;
	end *= 10;

	if (start <= end)
	{
		for (i = start; i < end; i++)
		{
			self setClientDvar("r_blur", i / 10);
			wait 0.05;
		}
	}
	else
	{
		for (i = start; i >= end; i--)
		{
			self setClientDvar("r_blur", i / 10);
			wait 0.05;
		}
	}
}
