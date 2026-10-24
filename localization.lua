-- Key binding glue. The port's module registry is private, so this file is a
-- module too and publishes only the two globals the binding system needs.
EasyAH_module 'EasyAH.bindings'

local post = require 'EasyAH.tabs.post'

_G.BINDING_HEADER_EASYAH = 'EasyAH'
-- the binding presses the Post button of the Post tab (selected item), not Post All
_G.BINDING_NAME_EASYAH_POST = GetLocale() == 'ruRU' and 'Выставить выбранный предмет (кнопка Post)' or 'Post selected item (Post button)'

function _G.EasyAH_PostAuctionsBind()
	post.post_auctions_bind()
end
