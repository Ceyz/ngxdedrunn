#include sr\sys\_events;
#include sr\utils\_common;
#include sr\utils\_hud;
#include scripts\mp\ngx_admin_generated;

initVote()
{
	level.sr_map = "";
	level.voteLabels = [];
	level.voteMaxEntries = 24;
	level.voteProgress = false;
	level.voteTimer = 20;
	level.voteYes = 0;
	level.voteNo = 0;

	registerVoteMenu("sr_votemap");
	menu("-1", "cjvoteyes", ::menu_PlayerVote);
	menu("-1", "cjvoteno", ::menu_PlayerVote);

	addVote("map");
	addVote("msg");
	addVote("endmap", "End map");
	addVote("src", "^5[SR-C] ^7" + level.sr_map);
	addVote("add10", "Time +10");
	addVote("add20", "Time +20");

	event("connect", ::onConnect);

	level.knownLoadscreens = [];
	ls = strTok("mp_cm_prison,mp_deathrun_abandoned,mp_deathrun_cherry,mp_deathrun_colourful,mp_deathrun_creepy,mp_deathrun_crystal,mp_deathrun_crystal_v3,mp_deathrun_curt,mp_deathrun_empire,mp_deathrun_godfather,mp_deathrun_godfather2,mp_deathrun_grassy_v4,mp_deathrun_horror,mp_deathrun_islands,mp_deathrun_mecha,mp_deathrun_minecraft,mp_deathrun_ponies,mp_deathrun_poolv2,mp_deathrun_rainy_v2,mp_deathrun_rocky,mp_deathrun_rvs,mp_deathrun_sanctuary,mp_deathrun_sapphire,mp_deathrun_sm_v2,mp_deathrun_snowic,mp_deathrun_waterworld,mp_deathrun_wicked2,mp_dr_2towers,mp_dr_alley,mp_dr_anime_world,mp_dr_aperture,mp_dr_bananaphone,mp_dr_beat,mp_dr_bhopv1,mp_dr_blackandwhite,mp_dr_blade,mp_dr_bladev2,mp_dr_blue,mp_dr_brainfuck,mp_dr_brix,mp_dr_buggedlikehell,mp_dr_crosscode,mp_dr_daiized_v1,mp_dr_darmuh,mp_dr_deathstyle,mp_dr_disco,mp_dr_easy_hard,mp_dr_ebenezer,mp_dr_edgeville,mp_dr_electric,mp_dr_evangelion,mp_dr_fallrun,mp_dr_famous,mp_dr_freakyland,mp_dr_harrypotter,mp_dr_heaven,mp_dr_holyshiet_v2,mp_dr_idk,mp_dr_iwillrockyou,mp_dr_iwontrockyou,mp_dr_laboratory,mp_dr_lava_world,mp_dr_lava_world_w,mp_dr_legacy,mp_dr_littlemap,mp_dr_lovelyplanet,mp_dr_lxury,mp_dr_madoka,mp_dr_meatboy,mp_dr_mew,mp_dr_neuschwanstein,mp_dr_nitro,mp_dr_oldschool,mp_dr_outside,mp_dr_pandemonium,mp_dr_periglo,mp_dr_phantasy,mp_dr_pipe,mp_dr_poolv3,mp_dr_prison_escape,mp_dr_rock,mp_dr_rushoween,mp_dr_samsara,mp_dr_spacelab,mp_dr_spacetrip,mp_dr_spacetunnel,mp_dr_steel,mp_dr_step_v2,mp_dr_stonerun,mp_dr_stormyascent,mp_dr_storyhouse,mp_dr_style,mp_dr_sunset2,mp_dr_sunset4,mp_dr_thewar,mp_dr_trapntrance,mp_dr_trapz,mp_dr_underground,mp_dr_vector,mp_dr_vistic_castle,mp_dr_wicked,mp_dr_winter_wipeout,mp_dr_xmfun_v3,mp_dr_xmfunv2,mp_dr_xmworld,mp_dr_xplosive,mp_drrun_step3_v3", ",");
	for (i = 0; i < ls.size; i++)
		level.knownLoadscreens[ls[i]] = true;
}

registerVoteMenu(name)
{
	menu_multiple(name, "select", ::menu_Select);
	menu_multiple(name, "vote", ::menu_Vote);
	menu(name, "open", ::menu_Open);
	menu(name, "close", ::menu_Close);
	menu(name, "next", ::menu_PageNext);
	menu(name, "prev", ::menu_PagePrev);
}

addVote(type, name)
{
	level.voteLabels[type] = name;
}

onConnect()
{
	self.voteCooldown = getTime();
	self.votePage = 0;
	self.voteSelected = 0;
	self.voteSelectedLabel = "";
	self.voteSearch = "";
	self.voteMode = "vote";
}

display()
{
	maps = self getMaps();
	page = self.votePage;
	maxPage = maps.size;

	if (!maxPage)
		maxPage = 1;
	if (page >= maxPage)
		page = maxPage - 1;
	if (page < 0)
		page = 0;

	self.votePage = page;
	self.voteMaxPage = maxPage;

	for (i = 0; i < level.voteMaxEntries; i++)
	{
		string = "";
		if (maps.size && isDefined(maps[page]) && isDefined(maps[page][i]))
			string = getMapEntryText(maps[page][i]);
		self setClientDvar("sr_votemap_" + i, string);
	}

	selectedText = "";
	if (self.voteMode == "admin")
		selectedText = "^2Admin:^7 select a map, then press ^3Load Map";
	if (!IsNullOrEmpty(self.voteSelectedLabel))
		selectedText = self.voteSelectedLabel;

	titleText = "Vote";
	buttonMap = "^8Call Vote";
	buttonRestart = "^8End Map";
	buttonRespawn = "^8SR#C & KC";
	buttonFallDamage = "^8Time +10";
	buttonClose = "^8Time +20";

	if (self.voteMode == "admin")
	{
		titleText = "^2Admin";
		buttonMap = "^2Load Map";
		buttonRestart = "^2Restart";
		buttonRespawn = "^2Respawn";
		buttonFallDamage = "^2Fall Dmg";
		buttonClose = "^8Close";
	}

	self setClientDvars(
		"sr_vote_title", titleText,
		"sr_vote_selected", selectedText,
		"sr_vote_page", fmt("%d/%d", page + 1, maxPage),
		"sr_vote_button_0", buttonMap,
		"sr_vote_button_1", buttonRestart,
		"sr_vote_button_2", buttonRespawn,
		"sr_vote_button_3", buttonFallDamage,
		"sr_vote_button_4", buttonClose
	);
}

menu_Open(args)
{
	if (self.voteMode != "admin")
	{
		if (self hasVoteAdminAccess())
			self.voteMode = "admin";
		else self.voteMode = "vote";
	}

	self.votePage = 0;
	self.voteSelected = "";
	self.voteSelectedLabel = "";

	self display();

	self thread searchBox();
}

menu_Close(args)
{
	self.ngx_admin_menu_open = false;
	self.voteMode = "vote";
	self.voteSelected = "";
	self.voteSelectedLabel = "";
	self notify("votemap_close");
}

menu_PageNext(args)
{
	if (self.votePage >= self.voteMaxPage - 1)
		return;

	self.votePage++;
	self display();
}

menu_PagePrev(arg)
{
	if (self.votePage <= 0)
		return;

	self.votePage--;
	self display();
}

menu_Select(args)
{
	value = ToInt(args[1]);
	maps = self getMaps();
	page = self.votePage;

	if (!maps.size || !isDefined(maps[page]) || !isDefined(maps[page][value]))
		return;

	self.voteSelected = getMapEntryValue(maps[page][value]);
	self.voteSelectedLabel = getMapEntryText(maps[page][value]);

	if (isDefined(level.knownLoadscreens[self.voteSelected]))
		material = "loadscreen_" + self.voteSelected;
	else
		material = "black";

	self setClientDvars(
		"sr_vote_selected", self.voteSelectedLabel,
		"sr_vote_selected_material", material
	);
}

menu_Vote(args)
{
	type = args[1];
	page = self.votePage;

	if (self.voteMode == "admin")
	{
		if (!self hasVoteAdminAccess())
		{
			self pm("No admin access");
			return;
		}

		switch (type)
		{
			case "map":
				if (IsNullOrEmpty(self.voteSelected))
				{
					self pm("Select a map first");
					return;
				}
				self.ngx_admin_menu_open = false;
				self.voteMode = "vote";
				self closeMenu();
				self closeInGameMenu();
				self thread adminRotateToMap(self.voteSelected, self.voteSelectedLabel);
				return;

			case "endmap":
				self.ngx_admin_menu_open = false;
				self.voteMode = "vote";
				self closeMenu();
				self closeInGameMenu();
				self thread adminRestartCurrentMap();
				return;

			case "src":
				self.ngx_admin_menu_open = false;
				self.voteMode = "vote";
				self closeMenu();
				self closeInGameMenu();
				self thread adminRespawnSelf();
				return;

			case "add10":
				self.ngx_admin_menu_open = false;
				self.voteMode = "vote";
				self closeMenu();
				self closeInGameMenu();
				self thread adminToggleFallDamage();
				return;

			case "add20":
				self.ngx_admin_menu_open = false;
				self.voteMode = "vote";
				self closeMenu();
				self closeInGameMenu();
				return;

			default:
				self pm("Admin browser: select a map and use Load Map.");
				return;
		}
	}

	if ((getTime() - self.voteCooldown) < 300000)
	{
		self pm("You cannot vote yet");
		return;
	}
	if (level.voteProgress)
	{
		self pm("A vote is already in progress");
		return;
	}
	if (!IsNullOrEmpty(type))
	{
		thread start(type, self.voteSelected);
		self.voteCooldown = getTime();
	}
	self closeMenu();
	self closeInGameMenu();
}

// Use CJ vote binds as most people already have these.
menu_PlayerVote(arg)
{
	if (isDefined(self.sr_vote))
		return;
	self.sr_vote = true;

	switch (arg)
	{
		case "cjvoteyes": level.voteYes++; break;
		case "cjvoteno":  level.voteNo++;  break;
	}
}

searchBox()
{
	self endon("disconnect");
	self endon("votemap_close");
	previousSearch = "";

	while (true)
	{
		wait 0.2;

		self.voteSearch = toLower(self getUserInfo("sr_vote_search"));
		if (previousSearch == self.voteSearch)
			continue;
		previousSearch = self.voteSearch;

		self.votePage = 0;
		self display();

		wait 1;
	}
}

getMaps()
{
	if (self.voteMode == "admin" && self hasVoteAdminAccess())
		return self getAdminMaps();

	maps = [];
	for (i = 0; i < level.rotation.size; i++)
	{
		if (isSubStr(level.rotation[i], self.voteSearch))
			maps[maps.size] = level.rotation[i];
	}
	return Chunk(maps, level.voteMaxEntries);
}

getAdminMaps()
{
	maps = [];
	adminMaps = scripts\mp\ngx_admin_generated::get_maps();
	search = toLower(self.voteSearch);

	for (i = 0; i < adminMaps.size; i++)
	{
		if (!isDefined(adminMaps[i]) || !isDefined(adminMaps[i].name))
			continue;

		searchable = toLower(adminMaps[i].name + " " + IfUndef(adminMaps[i].label, ""));
		if (!isSubStr(searchable, search))
			continue;

		entry = spawnStruct();
		entry.value = adminMaps[i].name;
		entry.text = IfUndef(adminMaps[i].label, adminMaps[i].name) + " ^8[" + adminMaps[i].name + "]";
		maps[maps.size] = entry;
	}

	return Chunk(maps, level.voteMaxEntries);
}

getMapEntryValue(entry)
{
	if (isDefined(entry) && isDefined(entry.value))
		return entry.value;

	return entry;
}

getMapEntryText(entry)
{
	if (isDefined(entry) && isDefined(entry.text))
		return entry.text;

	return entry;
}

openAdminMapMenu()
{
	if (!self hasVoteAdminAccess())
	{
		self pm("No admin access");
		return;
	}

	self.voteMode = "admin";
	self.votePage = 0;
	self.voteSelected = "";
	self.voteSelectedLabel = "";
	self.voteSearch = "";
	self.ngx_admin_menu_open = true;
	self display();
	self openMenu("sr_votemap");
}

hasVoteAdminAccess()
{
	return self sr\commands\_admin::hasMenuAdminAccess();
}

adminToggleFallDamage()
{
	enabled = getDvar("ngx_admin_fall_damage") != "0";
	newValue = Ternary(enabled, "0", "1");
	stateText = Ternary(newValue == "0", "^1OFF", "^2ON");

	setDvar("ngx_admin_fall_damage", newValue);
	self adminBroadcast("^2Admin ^7" + self.name + " ^7set fall damage to " + stateText);
}

adminRespawnSelf()
{
	if (game["state"] == "end")
	{
		self iprintln("^1Respawn is disabled while the map is ending.");
		return;
	}

	if (self.sessionstate == "playing")
	{
		self iprintln("^3You are already alive.");
		return;
	}

	if (!isDefined(self.pers["team"]) || self.pers["team"] == "spectator")
	{
		self sr\game\_teams::setTeam("allies");
	}

	self sr\utils\_common::respawn();
	self iprintlnbold("^2Respawned.");
}

adminRestartCurrentMap()
{
	mapName = getDvar("mapname");
	mapLabel = self getAdminMapLabel(mapName);

	self thread adminRotateToMap(mapName, mapLabel);
}

adminRotateToMap(mapName, mapLabel)
{
	if (isDefined(level.ngx_admin_mapchange_in_progress) && level.ngx_admin_mapchange_in_progress)
	{
		self pm("^3A map change is already in progress.");
		return;
	}

	level.ngx_admin_mapchange_in_progress = true;

	if (IsNullOrEmpty(mapLabel))
		mapLabel = mapName;

	players = getEntArray("player", "classname");

	for (i = 0; i < players.size; i++)
	{
		if (isDefined(players[i]))
		{
			players[i] iprintlnbold("^2Admin ^7" + self.name + " ^7loaded ^5" + mapLabel);
		}
	}

	setDvar("g_gametype", "deathrun");
	setDvar("sv_mapRotationCurrent", "gametype deathrun map " + mapName);

	wait 0.25;
	exitLevel(false);
}

getAdminMapLabel(mapName)
{
	adminMaps = scripts\mp\ngx_admin_generated::get_maps();

	for (i = 0; i < adminMaps.size; i++)
	{
		if (!isDefined(adminMaps[i]) || !isDefined(adminMaps[i].name))
			continue;

		if (adminMaps[i].name == mapName)
			return IfUndef(adminMaps[i].label, mapName);
	}

	return mapName;
}

adminBroadcast(text)
{
	players = getEntArray("player", "classname");

	for (i = 0; i < players.size; i++)
	{
		if (isDefined(players[i]))
			players[i] iprintlnbold(text);
	}
}

start(type, value)
{
	if (type == "map" && IsNullOrEmpty(value))
		return;
	if (type == "src" && IsNullOrEmpty(level.sr_map))
		return;

	label = IfUndef(level.voteLabels[type], value);
	if (!vote(label))
		return;

	wait 2;
	switch (type)
	{
		case "endmap":	thread sr\game\_map::end();				break;
		case "map":		thread sr\game\_map::end(value);		break;
		case "src":		thread sr\game\_map::end(level.sr_map);	break;
		case "add10":	thread sr\game\_map::addTime(10);		break;
		case "add20":	thread sr\game\_map::addTime(20);		break;
	}
}

vote(label)
{
	if (level.voteProgress || game["state"] == "end")
		return false;

	level.voteProgress = true;
	level.voteTimer = 20;
	level.voteYes = 0;
	level.voteNo = 0;

	players = GetEntArray("player", "classname");
	for (i = 0; i < players.size; i++)
	{
		players[i].sr_vote = undefined;
		players[i] thread hud(label);
	}
	while (level.voteTimer > 0)
	{
		level.voteTimer--;
		wait 1;
	}
	level notify("vote_ended");
	for (i = 0; i < players.size; i++)
		players[i] clean();

	level.voteProgress = false;
	if (level.voteYes <= level.voteNo)
	{
		level sr\sys\_notifications::show("^1Vote Failed");
		return false;
	}
	level sr\sys\_notifications::show("^2Vote Passed");
	return true;
}

hud(message)
{
    self.huds["vote"]["time"] = addHud(self, 160, -42, 1, "left", "bottom", 1.4, 96);
    self.huds["vote"]["title"] = addHud(self, 5, -42, 1, "left", "bottom", 1.4, 96);
	self.huds["vote"]["title"] setText(message);

    self.huds["vote"]["background"] = addHud(self, -10, 0, 1, "left", "bottom", 1.8);
    self.huds["vote"]["background"].color = (0, 0, 0);
    self.huds["vote"]["background"] setShader("sr_bokeh_multiply", 200, 60);

    self.huds["vote"]["header"] = addHud(self, -10, -40, 0.5, "left", "bottom", 1.8);
    self.huds["vote"]["header"] setShader("black", 200, 20);

    self.huds["vote"]["yes"] = addHud(self, 40, 0, 1, "left", "bottom", 1.4, 96);
    self.huds["vote"]["yes_label"] = addHud(self, 25, -20, 1, "left", "bottom", 1.4, 96);
    self.huds["vote"]["yes_label"] setText("Yes: (^2[{openscriptmenu cjvote cjvoteyes}]^7)");

    self.huds["vote"]["no"] = addHud(self, 125, 0, 1, "left", "bottom", 1.4, 96);
    self.huds["vote"]["no_label"] = addHud(self, 110, -20, 1, "left", "bottom", 1.4, 96);
    self.huds["vote"]["no_label"] setText("No: (^1[{openscriptmenu cjvote cjvoteno}]^7)");

    self hudUpdate();
}

hudUpdate()
{
	self endon("disconnect");
	level endon("vote_ended");

	while (true)
	{
		self.huds["vote"]["yes"] setValue(level.voteYes);
		self.huds["vote"]["no"] setValue(level.voteNo);
		self.huds["vote"]["time"] setValue(level.voteTimer);
		wait 0.1;
	}
}

clean()
{
	if (isDefined(self) && isDefined(self.huds["vote"]))
	{
		keys = getArrayKeys(self.huds["vote"]);
		for (i = 0; i < keys.size; i++)
		{
			if (isDefined(self.huds["vote"][keys[i]]))
				self.huds["vote"][keys[i]] destroy();
		}
	}
}
