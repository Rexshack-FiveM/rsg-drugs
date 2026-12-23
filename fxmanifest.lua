fx_version 'cerulean'
game 'gta5'
name 'rsg-drugs'
author 'RexShack'
version '1.1.0'
repository 'https://github.com/Rexshack-FiveM/rsg-drugs'
description 'RSG drug production for FiveM for GTA V Enhanced: buy a weed farm, meth lab, cocaine lockup or acid truck, get supplies, make and pack the goods by hand, upgrade it and stay ahead of the police'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/page.lua', 'client/inside.lua', 'client/runs.lua', 'client/truck.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/crops.lua', 'server/truck.lua', 'server/inside.lua', 'server/deals.lua', 'server/runs.lua', 'server/raids.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory', 'oxmysql' }
