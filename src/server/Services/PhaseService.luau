--!strict
-- 昼・夜・朝の切り替え（終わりなし）。7夜ごとに満月の夜。
-- 夜にライブゲージが0になると「ゲームオーバー」（gameover）。課金「復活」が有効なら Config.Revive.WindowSeconds 待ち、
-- そのあいだに誰かが復活を買えば、ライブゲージ半分でその夜をやり直す（同じ回に1回まで）。買われなければ1夜目へ。
-- 状態は ReplicatedStorage の属性（Phase / Night / PhaseEndsAt / LiveGauge / IsBossNight）に置き、クライアントが読む。
-- 他のサービスは PhaseService.phaseChanged を購読し、ライブゲージは PhaseService:damageLiveGauge() で減らす。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Analytics = require(script.Parent.Parent.Analytics)
local Notice = require(script.Parent.Parent.Notice)

export type Phase = "day" | "night" | "morning" | "gameover"

local PhaseService = {}

local phaseChangedEvent = Instance.new("BindableEvent")
-- (phase: Phase, night: number) で発火する
PhaseService.phaseChanged = phaseChangedEvent.Event

local currentPhase: Phase = "day"
local currentNight = 1
local liveGaugeMax = Config.LiveGauge.Max
local liveGauge = liveGaugeMax

local isReviveUsed = false -- この回（1夜目からの挑戦）で復活を使ったか
local isRevived = false -- ゲームオーバーの待ち時間に復活が買われたか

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

-- 今、復活を受け付けているか（ゲームオーバーの待ち時間で、この回にまだ使っていない）
function PhaseService:canRevive(): boolean
	return currentPhase == "gameover" and not isReviveUsed and not isRevived
end

-- 復活を使う（MonetizationService が購入を確かめてから呼ぶ）。受け付けたら true
function PhaseService:revive(): boolean
	if not PhaseService:canRevive() then
		return false
	end
	isRevived = true
	return true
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
	if phase == "day" or phase == "night" then
		for _, player in Players:GetPlayers() do
			Analytics.log(player, `{phase}_start`, currentNight, { tostring(#Players:GetPlayers()) })
		end
	end
	while workspace:GetServerTimeNow() < endsAt do
		if phase == "night" and liveGauge <= 0 then
			return false
		end
		if phase == "gameover" and isRevived then
			return true
		end
		task.wait(0.25)
	end
	return true
end

local function resetRun()
	for _, player in Players:GetPlayers() do
		Analytics.log(player, "run_failed", currentNight)
	end
	for _, player in Players:GetPlayers() do
		Notice.send(
			player,
			`ライブが止まってしまった…（{currentNight}夜目まで）1夜目からもう一度！`
		)
	end
	currentNight = 1
	liveGauge = liveGaugeMax
	isReviveUsed = false
end

-- 負けたあと：復活を待つ。復活したら true（ライブゲージ半分でその夜をやり直す）
local function waitForRevive(): boolean
	isRevived = false
	-- 商品がまだ作られていない（ID が 0）か、この回で使用済みなら待たない
	if Products.DevProducts.REVIVE.id == 0 or isReviveUsed then
		return false
	end
	runFailedRemote:FireAllClients(currentNight, true)
	for _, player in Players:GetPlayers() do
		Analytics.log(player, "revive_prompt_shown", currentNight)
	end
	runPhase("gameover", Config.Revive.WindowSeconds)
	if not isRevived then
		return false
	end
	isRevived = false
	isReviveUsed = true
	liveGauge = math.max(1, math.floor(liveGaugeMax * Config.Revive.GaugeRatio))
	for _, player in Players:GetPlayers() do
		Notice.send(player, `復活！ ライブゲージ半分で{currentNight}夜目をもう一度！`)
	end
	return true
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

	local isRetryNight = false
	while true do
		-- 復活したときは昼をとばして、同じ夜をやり直す
		if not isRetryNight then
			runPhase("day", dayDuration)
		end
		isRetryNight = false
		local isSurvived = runPhase("night", nightDuration)
		if isSurvived then
			for _, player in Players:GetPlayers() do
				Analytics.log(player, "night_cleared", currentNight)
			end
			runPhase("morning", morningDuration)
			currentNight += 1
		else
			isRetryNight = waitForRevive()
			if not isRetryNight then
				runFailedRemote:FireAllClients(currentNight, false)
				resetRun()
			end
		end
	end
end

return PhaseService
