--!strict
-- 昼・夜・朝の切り替え（終わりなし）。7夜ごとに満月の夜。
-- 状態は ReplicatedStorage の属性（Phase / Night / PhaseEndsAt / LiveGauge / IsBossNight）に置き、クライアントが読む。
-- 他のサービスは PhaseService.phaseChanged を購読し、ライブゲージは PhaseService:damageLiveGauge() で減らす。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Notice = require(script.Parent.Parent.Notice)

export type Phase = "day" | "night" | "morning"

local PhaseService = {}

local phaseChangedEvent = Instance.new("BindableEvent")
-- (phase: Phase, night: number) で発火する
PhaseService.phaseChanged = phaseChangedEvent.Event

local currentPhase: Phase = "day"
local currentNight = 1
local liveGaugeMax = Config.LiveGauge.Max
local liveGauge = liveGaugeMax

local phaseChangedRemote: RemoteEvent
local runFailedRemote: RemoteEvent

local function setAttributes(endsAt: number)
	ReplicatedStorage:SetAttribute("Phase", currentPhase)
	ReplicatedStorage:SetAttribute("Night", currentNight)
	ReplicatedStorage:SetAttribute("PhaseEndsAt", endsAt)
	ReplicatedStorage:SetAttribute("LiveGauge", liveGauge)
	ReplicatedStorage:SetAttribute("LiveGaugeMax", liveGaugeMax)
	ReplicatedStorage:SetAttribute("IsBossNight", PhaseService:isBossNight())
end

function PhaseService:getPhase(): Phase
	return currentPhase
end

function PhaseService:getNight(): number
	return currentNight
end

function PhaseService:isBossNight(): boolean
	return currentNight % Config.Messenger.BossEveryNights == 0
end

function PhaseService:getLiveGauge(): number
	return liveGauge
end

-- ライブゲージの最大値を変える（ステージ強化）。増えた分は今のゲージにも足す
function PhaseService:setLiveGaugeMax(max: number)
	max = math.max(1, math.floor(max + 0.5))
	if max == liveGaugeMax then
		return
	end
	liveGauge = math.clamp(liveGauge + (max - liveGaugeMax), 1, max)
	liveGaugeMax = max
	ReplicatedStorage:SetAttribute("LiveGauge", liveGauge)
	ReplicatedStorage:SetAttribute("LiveGaugeMax", liveGaugeMax)
end

-- 月の使いがステージに着いたときなどに呼ぶ（夜だけ有効）
function PhaseService:damageLiveGauge(amount: number)
	if currentPhase ~= "night" or amount <= 0 then
		return
	end
	liveGauge = math.max(0, liveGauge - amount)
	ReplicatedStorage:SetAttribute("LiveGauge", liveGauge)
end

local function runPhase(phase: Phase, duration: number): boolean
	currentPhase = phase
	local endsAt = workspace:GetServerTimeNow() + duration
	setAttributes(endsAt)
	phaseChangedRemote:FireAllClients(phase, currentNight, endsAt)
	phaseChangedEvent:Fire(phase, currentNight)
	while workspace:GetServerTimeNow() < endsAt do
		if phase == "night" and liveGauge <= 0 then
			return false
		end
		task.wait(0.25)
	end
	return true
end

local function resetRun()
	runFailedRemote:FireAllClients(currentNight)
	for _, player in Players:GetPlayers() do
		Notice.send(
			player,
			`ライブが止まってしまった…（{currentNight}夜目まで）1夜目からもう一度！`
		)
	end
	currentNight = 1
	liveGauge = liveGaugeMax
end

function PhaseService:Init()
	phaseChangedRemote = Remotes.getEvent(Remotes.PHASE_CHANGED)
	runFailedRemote = Remotes.getEvent(Remotes.RUN_FAILED)
	setAttributes(0)
end

function PhaseService:Start()
	-- Studio で確認するときだけ短い時間にする（公開サーバーでは本番の時間）
	local isFast = RunService:IsStudio() and Config.Debug.FastPhases
	local dayDuration = if isFast then Config.Debug.FastDay else Config.Phase.DayDuration
	local nightDuration = if isFast then Config.Debug.FastNight else Config.Phase.NightDuration
	local morningDuration = if isFast then Config.Debug.FastMorning else Config.Phase.MorningDuration
	if RunService:IsStudio() and Config.Debug.StartNight > 1 then
		currentNight = Config.Debug.StartNight
	end

	while true do
		runPhase("day", dayDuration)
		local isSurvived = runPhase("night", nightDuration)
		if isSurvived then
			runPhase("morning", morningDuration)
			currentNight += 1
		else
			-- PR⑥で「復活」（課金）をここに差し込む
			resetRun()
		end
	end
end

return PhaseService
