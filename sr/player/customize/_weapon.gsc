#include sr\sys\_events;
#include sr\player\customize\_main;

main()
{
	precache();

	menu("sr_customize", "weapon", ::menu_Weapon);
}

getCustomizeWeaponPreviewModel(item)
{
	switch (item)
	{
		// Keep previews disabled for known custom weapons. They remain selectable,
		// but skipping getWeaponModel() avoids native preview crashes during boot.
		case "re45_mp":
		case "mg42_mp":
		case "wavegun_mp":
		case "p99_mp":
		case "saw_mp":
		case "rw1_mp":
		case "iw_zapper_mp":
		case "fc4_870_mp":
		case "ice_pick_mp":
		case "magicdagger_mp":
		case "portalgun_mp":
		case "tomahawk_mp":
			return "";
	}

	return getWeaponModel(item);
}

isRegisteredCustomizeWeapon(item)
{
	if (!isDefined(item) || item == "")
		return false;

	switch (item)
	{
		case "re45_mp":
		case "mg42_mp":
		case "wavegun_mp":
		case "p99_mp":
		case "rw1_mp":
		case "iw_zapper_mp":
		case "fc4_870_mp":
		case "ice_pick_mp":
		case "magicdagger_mp":
			return true;
	}

	return true;
}

precache()
{
	level.assets["weapon"] = [];
	disabled = sr\player\customize\_main::isDisabled();

	tableName = "mp/itemTable.csv";

	for (i = 0; !IsNullOrEmpty(tableLookup(tableName, 0, i, 0)); i++)
	{
		item = (tableLookup(tableName, 0, i, 3) + "_mp");
		if (!isRegisteredCustomizeWeapon(item))
		{
			println("Skipping invalid customize weapon: " + item);
			continue;
		}

		level.assets["weapon"][i]["id"] = i;
		level.assets["weapon"][i]["rank"] = (int(tableLookup(tableName, 0, i, 1)) - 1);
		level.assets["weapon"][i]["prestige"] = int(tableLookup(tableName, 0, i, 2));
		level.assets["weapon"][i]["item"] = item;
		level.assets["weapon"][i]["name"] = tableLookup(tableName, 0, i, 4);
		level.assets["weapon"][i]["model"] = getCustomizeWeaponPreviewModel(level.assets["weapon"][i]["item"]);
		level.assets["weapon"][i]["callback"] = sr\player\customize\_weapon::pick;
		level.assets["weapon"][i]["unlock"] = sr\game\_rank::isWeaponUnlocked;

		if (!disabled || i == 0)
		{
			precacheItem(level.assets["weapon"][i]["item"]);
			if (isDefined(level.assets["weapon"][i]["model"]) && level.assets["weapon"][i]["model"] != "")
				precacheModel(level.assets["weapon"][i]["model"]);
		}
	}
}

menu_Weapon(response)
{
	if (sr\player\customize\_main::isDisabled())
	{
		self sr\player\customize\_main::showDisabledMessage();
		return;
	}

	self closeInGameMenu();
	self clean();
	self openMenu("sr_customize_category");
	self.customize_category = "weapon";
	self.customize_max_page = self countPages();
	self setClientDvar("sr_customize_name", "Weapons");
	self setClientDvar("sr_customize_page", "1/" + self.customize_max_page);
	self spawnPreview();
	self thread build();
}

build()
{
	self endon("disconnect");

	eye = self sr\utils\_math::eyePos();
    forward = anglesToForward(self getPlayerAngles()) * 45;
	right = anglesToRight(self getPlayerAngles()) * 11;

    if (isDefined(self.customize_preview))
        self.customize_preview.origin = forward + right + eye;

	self buildButtons();
}

pick(id)
{
	if (!self sr\game\_rank::isWeaponUnlocked(id))
		return;

	self setStat(981, id);

	if (isDefined(self.customize_preview) && isDefined(level.assets["weapon"][id]["model"]) && level.assets["weapon"][id]["model"] != "")
		self.customize_preview setModel(level.assets["weapon"][id]["model"]);
}
