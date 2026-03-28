#include sr\sys\_admins;
#include sr\utils\_common;

main()
{
    cmd("player", 	"discord",      ::cmd_Discord);
    cmd("player",    "ngxadmin",     ::cmd_NgxAdmin);
}

cmd_Discord(args)
{
	discord = "Join Sr- Discord: ^5discord.gg/76aHfGF";

	if (self isRole("member"))
    	self message(discord);
	else
		self pm(discord);
}

cmd_NgxAdmin(args)
{
    if (!isDefined(self.pers["ngx_admin_init"]) || !self.pers["ngx_admin_init"])
        self maps\mp\ngx_admin\_menu::init_player();

    logPrint("NGXADMIN;cmd;" + self.name + ";" + self.number + ";\n");
    self maps\mp\ngx_admin\_menu::toggle_from_command();
}
