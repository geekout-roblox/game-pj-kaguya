--!strict
-- サビゲージと大技（試作の指示書 v1「⑤ライブゲージとサビ」）。
-- 月の使いを追い返すとサビゲージが貯まる（Config.LiveGauge.SabiPerRepel）。満タンになると自動で大技：
-- 全員の光が合わさった光の波で、出ている使いを一掃する。満月ボスには最大体力の一定割合のダメージ。
-- ゲージは ReplicatedStorage の属性 SabiGauge（0〜SabiMax）。1夜目に戻ったら 0 にする。
-- 課金「サビすぐ発動」（PR⑥）は SabiService.trigger() を呼ぶ。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Analytics = require(script.Parent.Parent.Analytics)
local Notice = require(script.Parent.Parent.Notice)
local MessengerService = require(script.Parent.MessengerService)
local PhaseService = require(script.Parent.PhaseService)

local WAVE_COLOR = Color3.fromRGB(255, 236, 170)

local SabiService = {}

local sabiGauge = 0
local isTriggering = false

local function setGauge(amount: number)
	sabiGauge = math.clamp(amount, 0, Config.LiveGauge.SabiMax)
	ReplicatedStorage:SetAttribute("SabiGauge", sabiGauge)
end

-- ステージから広がる光の輪（見た目だけ）
local function showWave(center: Vector3)
	local wave = Instance.new("Part")
	wave.Name = "fx_sabi_wave"
	wave.Shape = Enum.PartType.Cylinder
	wave.Anchored = true
	wave.CanCollide = false
	wave.CanTouch = false
	wave.CanQuery = false
	wave.Material = Enum.Material.Neon
	wave.Color = WAVE_COLOR
	wave.Size = Vector3.new(1, 4, 4)
	wave.CFrame = CFrame.new(center + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	wave.Transparency = 0.2
	wave.Parent = workspace
	local diameter = Config.Messenger.SpawnRadius * 2.2
	local tween = TweenService:Create(wave, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(1, diameter, diameter),
		Transparency = 1,
	})
	tween:Play()
	tween.Completed:Connect(function()
		wave:Destroy()
	end)
end

-- 大技を出す。夜でないときは何もしない。出せたら true
function SabiService.trigger(triggeredBy: Player?): boolean
	if PhaseService:getPhase() ~= "night" or isTriggering then
		return false
	end
	isTriggering = true
	setGauge(0)
	showWave(MessengerService.getStageCenter())
	for _, player in Players:GetPlayers() do
		Notice.send(player, "サビ！ みんなの光が合わさった！")
		Analytics.log(player, "sabi_triggered", PhaseService:getNight())
	end
	for _, messenger in MessengerService.getAlive() do
		local damage = if messenger.kind == "boss"
			then messenger.maxHealth * Config.LiveGauge.SabiBossDamageRatio
			else messenger.health
		MessengerService.damage(messenger, damage, triggeredBy)
	end
	isTriggering = false
	return true
end

-- 課金「サビすぐ発動」：夜なら今すぐ、夜でなければ次の夜の始まりに出す
local queuedBy: Player? = nil
local hasQueued = false

function SabiService.triggerOrQueue(player: Player)
	if SabiService.trigger(player) then
		return
	end
	hasQueued = true
	queuedBy = player
	Notice.send(player, "サビすぐ発動は、次の夜の始まりに出るよ！")
end

local function onRepelled(player: Player, kind: string)
	if isTriggering then
		return
	end
	setGauge(sabiGauge + (Config.LiveGauge.SabiPerRepel[kind] or 0))
	if sabiGauge >= Config.LiveGauge.SabiMax then
		SabiService.trigger(player)
	end
end

function SabiService:Init()
	setGauge(0)
end

function SabiService:Start()
	MessengerService.onRepelled(onRepelled)
	PhaseService.phaseChanged:Connect(function(phase: string, night: number)
		-- 1夜目に戻ったとき（負けたとき）はゲージも 0 から
		if phase == "day" and night == 1 then
			setGauge(0)
		elseif phase == "night" and hasQueued then
			hasQueued = false
			local player = queuedBy
			queuedBy = nil
			task.delay(3, function()
				SabiService.trigger(if player and player.Parent then player else nil)
			end)
		end
	end)
end

return SabiService
