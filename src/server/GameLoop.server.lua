-- 昼・夜・朝の切り替え（終わりなし）。PR①の範囲
-- 状態は ReplicatedStorage の属性に置き、クライアントが読む
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local State = {
	phase = "day",
	night = 1,
	liveGauge = Config.LiveGauge.Max,
}

-- 他のシステム（光・月の使いなど）から使う入口
local bindable = Instance.new("BindableEvent")
bindable.Name = "PhaseChangedServer"
bindable.Parent = script

local function publish(endsAt)
	ReplicatedStorage:SetAttribute("Phase", State.phase)
	ReplicatedStorage:SetAttribute("Night", State.night)
	ReplicatedStorage:SetAttribute("PhaseEndsAt", endsAt)
	ReplicatedStorage:SetAttribute("LiveGauge", State.liveGauge)
	Remotes.PhaseChanged:FireAllClients(State.phase, State.night, endsAt)
	bindable:Fire(State.phase, State.night)
end

local function isBossNight(night)
	return night % Config.Messenger.BossEveryNights == 0
end

local function resetRun()
	Remotes.RunFailed:FireAllClients(State.night)
	State.night = 1
	State.liveGauge = Config.LiveGauge.Max
end

-- 夜のあいだに他システムがゲージを減らしたら、この属性が0になる
local function nightFailed()
	return (ReplicatedStorage:GetAttribute("LiveGauge") or 1) <= 0
end

local function runPhase(phase, duration)
	State.phase = phase
	local endsAt = workspace:GetServerTimeNow() + duration
	publish(endsAt)
	while workspace:GetServerTimeNow() < endsAt do
		if phase == "night" and nightFailed() then
			return false
		end
		task.wait(0.25)
	end
	return true
end

ReplicatedStorage:SetAttribute("IsBossNight", false)

while true do
	runPhase("day", Config.Phase.DayDuration)

	ReplicatedStorage:SetAttribute("IsBossNight", isBossNight(State.night))
	local survived = runPhase("night", Config.Phase.NightDuration)

	if survived then
		runPhase("morning", Config.Phase.MorningDuration)
		State.night += 1
		State.liveGauge = ReplicatedStorage:GetAttribute("LiveGauge") or State.liveGauge
	else
		-- PR⑥で「復活」（課金）をここに差し込む
		resetRun()
	end
end
