--!strict
-- 指定フォルダ内のModuleScriptを読み込み、Init → Start の順に呼び出す共通ローダー。
-- サーバーの Services、クライアントの Controllers の両方で使う。

local Loader = {}

type Module = {
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
}

function Loader.loadFolder(folder: Instance): { [string]: Module }
	local modules: { [string]: Module } = {}

	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			modules[child.Name] = require(child) :: any
		end
	end

	-- 1. Init: 他モジュールに依存しない準備処理（同期的に完了させる）
	for name, module in modules do
		if module.Init then
			local ok, err = pcall(module.Init, module)
			if not ok then
				warn(`[Loader] {name}.Init でエラー: {err}`)
			end
		end
	end

	-- 2. Start: 他モジュールを使ってよい処理（並列に開始する）
	for name, module in modules do
		if module.Start then
			task.spawn(function()
				local ok, err = pcall(module.Start, module)
				if not ok then
					warn(`[Loader] {name}.Start でエラー: {err}`)
				end
			end)
		end
	end

	return modules
end

return Loader
