fx_version 'cerulean'
game 'gta5'

author 'Zyra Development'
description 'Zyra Development | https://discord.gg/EbxjF6zTZP'
version '2.0.0'

ui_page 'nui/ui.html'

files {
    'nui/**',
}

shared_script '@ox_lib/init.lua'

client_scripts {
    'config.lua',
    'client/client.lua'
}

server_scripts {
    'config.lua',
    'server/server.lua'
}