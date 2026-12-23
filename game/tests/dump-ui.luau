-- Starts the real client on several screen sizes, opens every window and writes the GUI trees as JSON.
-- render-ui.mjs lays them out with Roblox rules, checks for overlaps and draws them.
local fs = require("@lune/fs")
local H = require("./harness")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local OUT = "/tmp/ui"
if not fs.isDir(OUT) then
	fs.writeDir(OUT)
end

local PROPERTIES = {
	"Size", "Position", "AnchorPoint", "Visible", "BackgroundColor3", "BackgroundTransparency", "Rotation", "ZIndex",
	"LayoutOrder", "ClipsDescendants", "AutomaticSize", "Text", "TextSize", "TextColor3", "TextScaled", "TextWrapped",
	"TextXAlignment", "TextYAlignment", "TextTransparency", "FontFace", "CornerRadius", "Thickness", "Color", "Scale",
	"PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom", "Padding", "CellSize", "CellPadding", "FillDirection",
	"HorizontalAlignment", "VerticalAlignment", "MaxTextSize", "Enabled", "Active",
}

local function plain(value: any): any
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Color3" then
		return { math.round(value.R * 255), math.round(value.G * 255), math.round(value.B * 255) }
	elseif kind == "ColorSequence" then
		return plain(value.Keypoints[1].Value)
	elseif kind == "EnumItem" then
		return value.Name
	elseif kind == "Font" then
		return value.Family
	end
	return value
end

local function dump(instance: any): any
	local node: any = { Class = instance.ClassName, Name = instance.Name, Children = {} }
	for _, name in PROPERTIES do
		local ok, value = pcall(function()
			return instance[name]
		end)
		if ok and value ~= nil and type(value) ~= "function" then
			node[name] = plain(value)
		end
	end
	if instance.ClassName == "ViewportFrame" then
		return node
	end
	for _, child in instance:GetChildren() do
		table.insert(node.Children, dump(child))
	end
	return node
end

for _, screen in {
	{ "phone-small", 667, 375, true, "ru" },
	{ "phone", 844, 390, true, "en" },
	{ "tablet", 1024, 768, true, "ru" },
	{ "pc", 1280, 720, false, "en" },
} do
	local server = H.server({ name = "UI", full = true, studio = true })
	server.touch = screen[4]
	server.viewport = roblox.Vector2.new(screen[2], screen[3])
	H.advance(0.5)
	for id, name in { "Alice", "SuperGooberFan2016", "Bob", "Masha_kotik", "xX_Dragon_Xx", "Tim", "Olya", "NoodleKing" } do
		server:join(id, name)
	end
	H.advance(3)
	local player = server.online[1]
	for index, other in server.online do
		server:session(other).Data.Coins = 1234567 * (9 - index) ^ 3
	end
	local session = server:session(player)
	session.Data.Settings.Language = screen[5]
	session.Data.Upgrades.Base = 3
	session.Data.Upgrades.Income = 4
	server:service("PlayerService"):PublishSettings(session)
	for index, id in { "Jelly", "CactusCat", "DiscoDuck", "KingBublik", "RainbowGoober" } do
		server:service("CreatureService"):Create(session, id, "Normal")
		server:service("DiscoveryService"):Register(session, id, if index == 3 then "Golden" else "Normal")
	end
	server:service("EconomyService"):Recalculate(session)
	server:service("PlayerService"):Publish(session)
	server:startClient(player)
	H.advance(6)
	local gui = player.PlayerGui.MainUI
	local windows = server.clientRequire(server.place:GetService("StarterPlayer").StarterPlayerScripts.UI.Windows)
	for _, name in { "HUD", "Collection", "Shop", "Upgrades", "Settings", "Events", "Rebirth" } do
		if name ~= "HUD" then
			windows.Open(name)
			H.advance(1)
		else
			server.clientRequire(server.place:GetService("StarterPlayer").StarterPlayerScripts.Controllers.EffectController).OnTheft(true, "Jelly", "Bob")
			H.advance(0.3)
		end
		fs.writeFile(`{OUT}/{screen[1]}-{name}.json`, serde.encode("json", {
			screen = screen[1], window = name, width = screen[2], height = screen[3], touch = screen[4], tree = dump(gui),
		}))
	end
	H.client = nil
	server:crash()
	H.advance(0.1)
	print(screen[1] .. " dumped, script errors: " .. #H.errors .. " " .. tostring(H.errors[1] or ""))
end
