--!strict
-- サーバー側のエントリーポイント。Services フォルダ内のサービスをすべて起動する。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Loader)

Loader.loadFolder(script.Parent.Services)
