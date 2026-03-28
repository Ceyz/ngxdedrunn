#include sr\sys\_events;
#include sr\utils\_common;
#include sr\utils\_math;

main()
{
	level.forceBhopEverywhere = isDefined(level.dvar["bunnyhoop"]) && level.dvar["bunnyhoop"];
	event("spawn", ::onSpawn);
}

onSpawn()
{
	self endon("spawned");
	self endon("disconnect");
	self endon("death");

	self.drDoingBH = false;
	self.drBH = 0;

	lastOrigin = self.origin;
	lastDoingBH = false;
	lastCount = 0;

	while (true)
	{
		if (!self canGlobalBhop())
		{
			self resetGlobalBhop();
			lastOrigin = self.origin;
			lastDoingBH = false;
			lastCount = 0;
			wait 0.1;
			continue;
		}

		dist = distance(self.origin, lastOrigin);
		lastOrigin = self.origin;

		lastDoingBH = self.drDoingBH;
		wait 0.1;

		stance = self getStance();
		useButton = self useButtonPressed();
		onGround = self isOnGround();
		fraction = bulletTrace(self getEye(), self getEye() + vectorScale(anglesToForward(self.angles), 32), true, self)["fraction"];

		if (!self.drDoingBH && useButton && !onGround && fraction == 1)
		{
			self setBhopViewkick(false);
			self.drDoingBH = true;
			lastCount = 0;
		}

		if (self.drDoingBH && useButton && onGround && stance != "prone" && fraction == 1)
		{
			lastCount++;
			if (self.drBH < 120)
				self.drBH += 30;
		}

		if ((self.drDoingBH && !useButton) || (self.drDoingBH && stance == "prone") || (self.drDoingBH && fraction < 1))
		{
			self resetGlobalBhop();
			lastCount = 0;
			continue;
		}

		if (self.drBH && self.drDoingBH && onGround && fraction == 1)
		{
			bounceFrom = (self.origin - vectorScale(anglesToForward(self.angles), 50)) - (0, 0, 42);
			bounceFrom = vectorNormalize(self.origin - bounceFrom);
			self doBounce(bounceFrom, self.drBH);
			self doBounce(bounceFrom, self.drBH);
			wait 0.1;
		}
	}
}

canGlobalBhop()
{
	if (!isAlive(self) || !self isPlaying())
		return false;
	if (self isDemo())
		return false;
	if (isDefined(self.is_bhopping) && self.is_bhopping)
		return false;

	return IfUndef(level.forceBhopEverywhere, false) || (isDefined(level.dvar["bunnyhoop"]) && level.dvar["bunnyhoop"]);
}

resetGlobalBhop()
{
	if (self.drDoingBH || self.drBH)
		self setBhopViewkick(true);

	self.drDoingBH = false;
	self.drBH = 0;
}

setBhopViewkick(restore)
{
	self.pers["viewkick"] = IfUndef(self.pers["viewkick"], true);

	if (!restore)
	{
		self setClientDvars(
			"bg_viewKickMax", 0,
			"bg_viewKickMin", 0,
			"bg_viewKickRandom", 0,
			"bg_viewKickScale", 0
		);
		return;
	}

	if (self.pers["viewkick"] && !self isDefrag())
	{
		self setClientDvars(
			"bg_viewKickMax", 90,
			"bg_viewKickMin", 5,
			"bg_viewKickRandom", 0.4,
			"bg_viewKickScale", 0.2
		);
		return;
	}

	self setClientDvars(
		"bg_viewKickMax", 0,
		"bg_viewKickMin", 0,
		"bg_viewKickRandom", 0,
		"bg_viewKickScale", 0
	);
}

doBounce(pos, power)
{
	oldhp = self.health;
	self.health = self.health + power;
	self setBhopViewkick(false);
	self finishPlayerDamage(self, self, power, 0, "MOD_PROJECTILE", "none", undefined, pos, "none", 0);
	self.health = oldhp;
	self thread bounceRecover();
}

bounceRecover()
{
	self endon("disconnect");
	wait 0.05;

	if (!isAlive(self))
		return;

	self setBhopViewkick(true);
}
