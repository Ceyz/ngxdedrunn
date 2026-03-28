isPresent(player)
{
	return isDefined(player) && isPlayer(player);
}

isActive(player)
{
	return maps\mp\_activator_guard::isPresent(player) && isDefined(player.sessionstate) && player.sessionstate == "playing";
}

isUsable(player)
{
	return maps\mp\_activator_guard::isActive(player) && isAlive(player);
}

hasOrigin(player)
{
	return maps\mp\_activator_guard::isUsable(player) && isDefined(player.origin);
}

hasTeam(player)
{
	return maps\mp\_activator_guard::isPresent(player) && isDefined(player.pers) && isDefined(player.pers["team"]);
}

hasLoadout(player)
{
	return maps\mp\_activator_guard::hasTeam(player) && isDefined(player.class);
}

getName(player, fallback)
{
	if (!isDefined(fallback))
		fallback = "Activator";

	if (maps\mp\_activator_guard::isPresent(player) && isDefined(player.name))
		return player.name;

	return fallback;
}
