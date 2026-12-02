--!strict
-- クライアント側のエントリーポイント。Controllers フォルダ内のコントローラーをすべて起動する。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Loader)

Loader.loadFolder(script.Parent.Controllers)
