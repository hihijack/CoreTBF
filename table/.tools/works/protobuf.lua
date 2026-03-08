local pb = require 'pb'
pb.option('encode_order')	---编码时保证pb的字段顺序稳定
pb.option('map_order')		---编码时保证map字段的KV顺序稳定
local protoc = require 'works/protoc'.new()

protoc.include_imports = true
function protoc:unknown_import(name)
	local source = io.open(name, 'r')
	if source then
		return protoc:parse(source, name)
	end
	return nil
end

local module = {}

function module.load(name)
	local source = io.open(name, 'r')
	if source then
		protoc:load(source)
	end
end

function module.getProtoc()
    return protoc
end

function module.encode(name, data)
	return pb.encode(name, data)
end

function module.decode(name, bytes)
	return pb.decode(name, bytes)
end

--[[
function module.test()
	pb.test();
end--]]

function module.enum(name, num)
	return pb.enum(name, num)
end

function module.field(name, key)
	return pb.field(name, key)
end
function module.fields(name)
	return pb.fields(name)
end

function module.clear()
	pb.clear()
end

return module