-- SHANG-CHI | OS DEZ ANEIS
-- LocalScript (so cliente). Efeitos e aneis aparecem apenas na sua tela.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer

-- Se executar de novo, limpa a versao anterior
if _G.ShangChiLimpar then pcall(_G.ShangChiLimpar) end

local COR = Color3.fromRGB(255, 170, 40)
local COR_CLARA = Color3.fromRGB(255, 225, 140)

local conexoes = {}
local function ligar(sinal, fn)
	local c = sinal:Connect(fn)
	table.insert(conexoes, c)
	return c
end

local fx = Instance.new("Folder")
fx.Name = "ShangChiFX"
fx.Parent = workspace

local tamanho = 1.8          -- tamanho inicial dos aneis (bem grandes)
local modo = "BRACOS"
local ampliado = false
local voando, rapido = false, false
local velocidadeOriginal = 16
local barreira, aura, voarVel, voarGiro
local remotoPos = nil
local portais = {}
local aguardandoToque = nil

local function corpo()
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return end
	return char, hum, root
end

local function forca()
	return ampliado and 1.8 or 1
end

----------------------------------------------------------------- EFEITOS
local function peca(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = COR
	for k, v in pairs(props) do p[k] = v end
	p.Parent = props.Parent or fx
	return p
end

local function animar(p, dur, alvo)
	TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), alvo):Play()
	Debris:AddItem(p, dur + 0.05)
end

local function esfera(pos, diametro, dur)
	local p = peca({Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), Position = pos, Transparency = 0.2})
	animar(p, dur, {Size = Vector3.new(1, 1, 1) * diametro, Transparency = 1})
end

local function disco(pos, diametro, dur)
	local p = peca({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2, 2),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
		Transparency = 0.3,
	})
	animar(p, dur, {Size = Vector3.new(0.2, diametro, diametro), Transparency = 1})
end

local function feixe(a, b, largura, dur)
	local dist = (b - a).Magnitude
	if dist < 0.5 then return end
	local p = peca({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(dist, largura, largura),
		CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0),
		Transparency = 0.15,
		Color = COR_CLARA,
	})
	animar(p, dur, {Size = Vector3.new(dist, 0.1, 0.1), Transparency = 1})
end

----------------------------------------------------------------- ANEIS
local SEGMENTOS = 14
local aneis = {}

local function dimensionar(anel)
	local cf = anel.model:GetPivot()
	local raio = tamanho
	local comprimento = 2 * math.pi * raio / SEGMENTOS * 1.1
	local espessura = math.max(0.12, raio * 0.16)
	for i, s in ipairs(anel.segs) do
		local a = i / SEGMENTOS * math.pi * 2
		s.Size = Vector3.new(comprimento, espessura, espessura)
		s.CFrame = cf * CFrame.new(math.cos(a) * raio, math.sin(a) * raio, 0)
			* CFrame.Angles(0, 0, a + math.pi / 2)
	end
end

for n = 1, 10 do
	local model = Instance.new("Model")
	model.Name = "Anel" .. n
	local centro = peca({Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1, Parent = model})
	model.PrimaryPart = centro
	local anel = {model = model, segs = {}}
	for i = 1, SEGMENTOS do
		anel.segs[i] = peca({Parent = model})
	end
	model.Parent = fx
	dimensionar(anel)
	aneis[n] = anel
end

local function mudarTamanho(delta)
	tamanho = math.clamp(tamanho + delta, 0.6, 6)
	for _, anel in ipairs(aneis) do dimensionar(anel) end
end

local function lancarAnel(n, pos, dur)
	local anel = aneis[n]
	local origem = anel.model:GetPivot().Position
	if (pos - origem).Magnitude < 0.5 then return end
	anel.alvo = CFrame.lookAt(pos, pos + (pos - origem).Unit)
	anel.ate = os.clock() + dur
	feixe(origem, pos, 0.5 * forca(), 0.25)
end

local function posicaoDoAnel(i, t, char, root)
	local a = (i - 1) / 10 * math.pi * 2
	local esp = math.max(1, tamanho)
	if remotoPos then
		local p = remotoPos + Vector3.new(math.cos(a + t * 2) * 4 * esp, 3 + math.sin(t * 3 + i), math.sin(a + t * 2) * 4 * esp)
		return CFrame.lookAt(p, remotoPos), false
	elseif modo == "ORBITA" then
		local p = root.Position + Vector3.new(math.cos(a + t * 2) * 4 * esp, math.sin(t * 3 + i) * 0.8, math.sin(a + t * 2) * 4 * esp)
		return CFrame.lookAt(p, root.Position), false
	elseif modo == "ESCUDO" then
		local raio = (i == 10) and 0 or 2.6 * esp
		local b = i / 9 * math.pi * 2 + t * 1.5
		return root.CFrame * CFrame.new(math.cos(b) * raio, math.sin(b) * raio, -5), false
	elseif modo == "COSTAS" then
		local b = a + t * 0.8
		return root.CFrame * CFrame.new(math.cos(b) * 3 * esp, 1.5 + math.sin(b) * 3 * esp, 3), false
	end
	-- BRACOS: 5 em cada antebraco
	local direito = i <= 5
	local braco = char:FindFirstChild(direito and "RightLowerArm" or "LeftLowerArm")
	local ajuste = 0
	if not braco then
		braco = char:FindFirstChild(direito and "Right Arm" or "Left Arm")
		ajuste = -0.4
	end
	if not braco then return root.CFrame, false end
	local y = 0.4 - ((i - 1) % 5) * 0.25 + ajuste
	return braco.CFrame * CFrame.new(0, y, 0) * CFrame.Angles(math.pi / 2, 0, 0), true
end

----------------------------------------------------------------- ANIMACOES
-- angulos em graus {x, y, z}: x = para frente, y = girar, z = abrir para o lado
-- cada quadro = {duracao, pose}; "p" desloca o corpo
local function juntar(a, b)
	local r = {}
	for k, v in pairs(a) do r[k] = v end
	for k, v in pairs(b) do r[k] = v end
	return r
end

local GUARDA = {
	p = {0, -0.35, 0}, Root = {0, -25}, Waist = {0}, Neck = {0, 25},
	LeftShoulder = {75, 0, -10}, LeftElbow = {25},
	RightShoulder = {20, 0, 15}, RightElbow = {110},
	LeftHip = {30, 0, -10}, LeftKnee = {-35},
	RightHip = {-20, 0, 12}, RightKnee = {-25},
}
local SOCO_D = juntar(GUARDA, {Root = {0, 0}, Waist = {-8, 35}, Neck = {0, -25},
	RightShoulder = {95}, RightElbow = {0}, LeftShoulder = {20, 0, -15}, LeftElbow = {110}})
local SOCO_E = juntar(GUARDA, {Root = {0, 0}, Waist = {-8, -35}, Neck = {0, 25},
	LeftShoulder = {95}, LeftElbow = {0}, RightShoulder = {20, 0, 15}, RightElbow = {110}})
local JOELHO = juntar(GUARDA, {p = {0, 0, 0}, Root = {8, 0}, Neck = {0},
	RightHip = {75}, RightKnee = {-105}, LeftHip = {0}, LeftKnee = {-10}})
local CHUTE = juntar(JOELHO, {Root = {18, 0}, RightHip = {105}, RightKnee = {0},
	RightShoulder = {-30, 0, 30}, RightElbow = {30}})
local function giro(angulo, altura)
	return {p = {0, altura, 0}, Root = {0, angulo}, Waist = {10}, Neck = {0},
		LeftShoulder = {30, 0, -80}, RightShoulder = {-20, 0, 70}, LeftElbow = {30}, RightElbow = {30},
		RightHip = {20, 0, 90}, RightKnee = {0}, LeftHip = {20}, LeftKnee = {-75}}
end

local CRUZADO = {p = {0, -0.6, 0}, Waist = {-18}, Neck = {-10},
	RightShoulder = {70, 0, -40}, LeftShoulder = {70, 0, 40}, RightElbow = {75}, LeftElbow = {75},
	LeftHip = {35, 0, -10}, LeftKnee = {-60}, RightHip = {35, 0, 10}, RightKnee = {-60}}
local ABERTO = {p = {0, 0, 0}, Waist = {15}, Neck = {20},
	RightShoulder = {20, 0, 110}, LeftShoulder = {20, 0, -110}, RightElbow = {0}, LeftElbow = {0},
	LeftHip = {0, 0, -18}, LeftKnee = {0}, RightHip = {0, 0, 18}, RightKnee = {0}}

local POUSO = {p = {0, -1.4, 0}, Waist = {-30}, Neck = {25},
	RightShoulder = {45, 0, 10}, RightElbow = {0}, LeftShoulder = {-40, 0, -40}, LeftElbow = {20},
	LeftHip = {85, 0, -10}, LeftKnee = {-105}, RightHip = {-5, 0, 10}, RightKnee = {-100}}

local function braco(x, z)
	return juntar(GUARDA, {Root = {0, 0}, Neck = {0},
		RightShoulder = {x, 0, z}, RightElbow = {10}, LeftShoulder = {80, 0, 10}, LeftElbow = {45}})
end

-- forma lenta de Ta Lo
local function taichi(yaw, dx, dz, dy, rx, rz, re, lx, lz, le)
	return {p = {dx, dy, dz}, Root = {0, yaw}, Waist = {0, yaw * 0.5}, Neck = {0, -yaw * 0.5},
		RightShoulder = {rx, 0, rz}, RightElbow = {re}, LeftShoulder = {lx, 0, lz}, LeftElbow = {le},
		LeftHip = {20, 0, -18}, LeftKnee = {-30}, RightHip = {20, 0, 18}, RightKnee = {-30}}
end

local ANIMS = {
	postura = {loop = true, {1, GUARDA}, {1, juntar(GUARDA, {p = {0, -0.45, 0}})}},
	combo = {
		{0.18, SOCO_D}, {0.18, SOCO_E}, {0.18, SOCO_D}, {0.16, JOELHO}, {0.17, CHUTE},
		{0.14, giro(90, 0.8)}, {0.12, giro(180, 1.4)}, {0.12, giro(270, 1.1)}, {0.12, giro(360, 0.3)},
		{0.3, juntar(POUSO, {Root = {0, 360}})},
	},
	chute = {
		{0.2, juntar(GUARDA, {p = {0, -0.8, 0}})}, {0.15, giro(90, 0.9)}, {0.13, giro(180, 1.7)},
		{0.13, giro(270, 1.4)}, {0.14, giro(360, 0.4)}, {0.3, juntar(GUARDA, {Root = {0, 360}})},
	},
	rajada = {
		{0.25, juntar(GUARDA, {Root = {0, 0}, Waist = {0, -40}, RightShoulder = {-35, 0, 20}, RightElbow = {100}})},
		{0.12, juntar(SOCO_D, {RightShoulder = {92}})}, {0.45, juntar(SOCO_D, {RightShoulder = {92}})},
	},
	explosao = {{0.3, CRUZADO}, {0.12, ABERTO}, {0.5, ABERTO}},
	onda = {
		{0.3, juntar(ABERTO, {p = {0, 0.8, 0}, RightShoulder = {170, 0, 15}, LeftShoulder = {170, 0, -15}})},
		{0.15, juntar(POUSO, {LeftShoulder = {60, 0, -20}, RightShoulder = {60, 0, 20}})},
		{0.5, juntar(POUSO, {LeftShoulder = {60, 0, -20}, RightShoulder = {60, 0, 20}})},
	},
	multiplo = {
		{0.2, braco(155, 15)}, {0.15, braco(85, 0)}, {0.2, braco(140, 50)},
		{0.15, braco(85, 0)}, {0.4, braco(95, 0)},
	},
	barreira = {
		{0.2, juntar(CRUZADO, {RightShoulder = {92, 0, -8}, LeftShoulder = {92, 0, 8}, RightElbow = {15}, LeftElbow = {15}})},
		{0.7, juntar(CRUZADO, {RightShoulder = {92, 0, -8}, LeftShoulder = {92, 0, 8}, RightElbow = {15}, LeftElbow = {15}})},
	},
	portal = {
		{0.2, braco(90, 0)}, {0.18, braco(135, 30)}, {0.18, braco(90, 65)}, {0.18, braco(45, 30)},
		{0.18, braco(90, 0)}, {0.18, braco(135, 30)}, {0.18, braco(90, 65)}, {0.25, braco(90, 0)},
	},
	teleporte = {{0.15, CRUZADO}, {0.25, CRUZADO}},
	poder = {
		{0.35, juntar(CRUZADO, {RightShoulder = {0, 0, 30}, LeftShoulder = {0, 0, -30}, RightElbow = {110}, LeftElbow = {110}})},
		{0.2, ABERTO}, {0.5, ABERTO},
	},
	dash = {{0.35, {Waist = {-25}, Root = {-25}, Neck = {25},
		RightShoulder = {-55, 0, 15}, LeftShoulder = {-55, 0, -15}, RightElbow = {10}, LeftElbow = {10},
		LeftHip = {55}, LeftKnee = {-60}, RightHip = {-30}, RightKnee = {-20}}}},
	impulso = {{0.12, CRUZADO}, {0.5, {p = {0, 0, 0}, Neck = {25},
		RightShoulder = {-15, 0, 25}, LeftShoulder = {-15, 0, -25}, RightElbow = {0}, LeftElbow = {0},
		LeftHip = {45}, LeftKnee = {-80}, RightHip = {-5}, RightKnee = {-10}}}},
	pouso = {{0.1, POUSO}, {0.45, POUSO}},
	reverencia = {
		{0.4, {Waist = {0}, Neck = {0}, RightShoulder = {70, 0, -35}, LeftShoulder = {70, 0, 35}, RightElbow = {65}, LeftElbow = {65}}},
		{0.5, {Waist = {-35}, Neck = {-15}, RightShoulder = {70, 0, -35}, LeftShoulder = {70, 0, 35}, RightElbow = {65}, LeftElbow = {65}}},
		{0.6, {Waist = {-35}, Neck = {-15}, RightShoulder = {70, 0, -35}, LeftShoulder = {70, 0, 35}, RightElbow = {65}, LeftElbow = {65}}},
		{0.4, {Waist = {0}, Neck = {0}, RightShoulder = {70, 0, -35}, LeftShoulder = {70, 0, 35}, RightElbow = {65}, LeftElbow = {65}}},
	},
	forma = {
		parar = true,
		{0.8, taichi(0, 0, 0, -0.2, 20, 5, 20, 20, -5, 20)},
		{1.4, taichi(0, 0, 0, 0, 90, 0, 10, 90, 0, 10)},
		{1.4, taichi(-35, 0.3, 0, -0.6, 95, 35, 30, 45, -5, 90)},
		{1.4, taichi(0, 0, -0.3, -0.5, 45, -20, 90, 110, -30, 30)},
		{1.4, taichi(35, -0.3, 0, -0.6, 45, 5, 90, 95, -35, 30)},
		{1.4, taichi(0, 0, 0, -0.9, 30, 100, 10, 30, -100, 10)},
		{1.4, taichi(0, 0, 0, 0, 170, 25, 20, 170, -25, 20)},
		{1.2, taichi(0, 0, 0, -0.2, 45, -15, 80, 45, 15, 80)},
	},
	pairar = {loop = true,
		{1, {p = {0, 0, 0}, Root = {0}, Neck = {0}, RightShoulder = {10, 0, 28}, LeftShoulder = {10, 0, -28},
			RightElbow = {20}, LeftElbow = {20}, RightHip = {25}, RightKnee = {-60}, LeftHip = {0}, LeftKnee = {-10}}},
		{1, {p = {0, 0.4, 0}, Root = {0}, Neck = {0}, RightShoulder = {10, 0, 36}, LeftShoulder = {10, 0, -36},
			RightElbow = {20}, LeftElbow = {20}, RightHip = {20}, RightKnee = {-50}, LeftHip = {0}, LeftKnee = {-10}}},
	},
	voar = {loop = true,
		{1, {p = {0, 0, 0}, Root = {-75}, Neck = {60}, RightShoulder = {175}, LeftShoulder = {-10, 0, -10},
			RightElbow = {0}, LeftElbow = {10}, RightHip = {0}, RightKnee = {-5}, LeftHip = {-5}, LeftKnee = {-10}}},
	},
}

for _, def in pairs(ANIMS) do
	def.total, def.juntas = 0, {}
	for _, quadro in ipairs(def) do
		def.total = def.total + quadro[1]
		for nome in pairs(quadro[2]) do
			if nome ~= "p" then def.juntas[nome] = true end
		end
	end
end

local juntas, estado = {}, {}
local charMapeado, ultimoMapa = nil, 0
local animAtual, postura, pousar, modoAntes = nil, false, nil, nil

local function mapear(char)
	juntas = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			local nome = d.Name:gsub(" ", "")
			if nome == "RootJoint" then nome = "Root" end
			juntas[nome] = d
		end
	end
	charMapeado, ultimoMapa = char, os.clock()
end

local function fimDaForma()
	if modoAntes then modo, modoAntes = modoAntes, nil end
end

local function tocar(nome)
	fimDaForma()
	animAtual = {def = ANIMS[nome], inicio = os.clock()}
end

local ZERO = {0, 0, 0}
local function mistura(a, b, k)
	local r = {}
	for i = 1, 3 do
		local x = a[i] or 0
		r[i] = x + ((b[i] or 0) - x) * k
	end
	return r
end

local function amostrar(def, t)
	local antes = def[1][2]
	if def.loop then
		t = t % def.total
		antes = def[#def][2]
	end
	for _, quadro in ipairs(def) do
		if t <= quadro[1] then
			local k = t / quadro[1]
			return antes, quadro[2], k * k * (3 - 2 * k)
		end
		t = t - quadro[1]
		antes = quadro[2]
	end
	return antes, antes, 1
end

-- converte o angulo para o eixo de cada junta (funciona em R6 e R15)
local function transformar(j, ang, pos)
	local eixo = CFrame.new()
	if j:IsA("Motor6D") then
		eixo = j.C0 - j.C0.Position
	elseif j.Attachment0 then
		eixo = j.Attachment0.CFrame - j.Attachment0.CFrame.Position
	end
	local cf = CFrame.Angles(math.rad(ang[1]), math.rad(ang[2]), math.rad(ang[3]))
	if pos then cf = CFrame.new(pos[1], pos[2], pos[3]) * cf end
	return eixo:Inverse() * cf * eixo
end

----------------------------------------------------------------- CHAT
local ultimaFala = 0
local function dizer(msg)
	if os.clock() - ultimaFala < 1.5 then return end
	ultimaFala = os.clock()
	pcall(function()
		if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
			local canais = TextChatService:FindFirstChild("TextChannels")
			local geral = canais and canais:FindFirstChild("RBXGeneral")
			if geral then geral:SendAsync(msg) end
		else
			local ev = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
			local say = ev and ev:FindFirstChild("SayMessageRequest")
			if say then say:FireServer(msg, "All") end
		end
	end)
end

local function falar(texto)
	dizer("———``" .. texto)
end

local function agir(texto)
	dizer(". " .. texto .. " .")
end

----------------------------------------------------------------- PODERES
local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Exclude

local function raio(origem, direcao)
	filtro.FilterDescendantsInstances = {player.Character, fx}
	return workspace:Raycast(origem, direcao, filtro)
end

-- ponto no centro da tela (mira)
local function mira()
	local cam = workspace.CurrentCamera
	local vp = cam.ViewportSize
	local r = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
	local hit = raio(r.Origin, r.Direction * 250)
	return hit and hit.Position or (r.Origin + r.Direction * 120)
end

local function combo()
	falar("Sinta o estilo de Ta Lo!")
	tocar("combo")
	for _, hit in ipairs({{0.18, 1}, {0.36, 6}, {0.54, 2}, {0.87, 7}}) do
		task.delay(hit[1], function()
			local _, _, root = corpo()
			if not root then return end
			local ponto = root.Position + root.CFrame.LookVector * 9
			lancarAnel(hit[2], ponto, 0.2)
			esfera(ponto, 5 * forca(), 0.3)
		end)
	end
	task.delay(1.55, function()
		local _, _, root = corpo()
		if root then disco(root.Position - Vector3.new(0, 2.5, 0), 30 * forca(), 0.5) end
	end)
end

local function rajada()
	local _, _, root = corpo()
	if not root then return end
	falar("Os Dez Anéis obedecem a mim!")
	tocar("rajada")
	task.delay(0.35, function()
		local origem = aneis[1].model:GetPivot().Position
		local alvo = mira()
		feixe(origem, alvo, 2 * forca(), 0.5)
		esfera(alvo, 12 * forca(), 0.5)
	end)
end

local function explosao()
	local _, _, root = corpo()
	if not root then return end
	tocar("explosao")
	agir("Libera uma explosão de energia com os Dez Anéis")
	task.delay(0.35, function()
		esfera(root.Position, 35 * forca(), 0.7)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			lancarAnel(i, root.Position + Vector3.new(math.cos(a) * 18, 1, math.sin(a) * 18), 0.5)
		end
	end)
end

local function onda()
	tocar("onda")
	agir("Golpeia o chão e solta uma onda de choque")
	task.spawn(function()
		task.wait(0.45)
		for i = 1, 3 do
			local _, _, root = corpo()
			if not root then return end
			disco(root.Position - Vector3.new(0, 2.5, 0), (20 + i * 12) * forca(), 0.6)
			task.wait(0.15)
		end
	end)
end

local function chuva()
	falar("Anéis, ataquem!")
	tocar("multiplo")
	local alvo = mira()
	task.spawn(function()
		for i = 1, 10 do
			local p = alvo + Vector3.new(math.random(-6, 6), math.random(0, 4), math.random(-6, 6))
			lancarAnel(i, p, 0.4)
			esfera(p, 7 * forca(), 0.35)
			task.wait(0.09)
		end
	end)
end

local function impulso()
	local _, hum, root = corpo()
	if not root then return end
	disco(root.Position - Vector3.new(0, 2.5, 0), 16 * forca(), 0.4)
	tocar("impulso")
	agir("Se lança para o alto com a força dos anéis")
	pousar = os.clock()
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, 90 * forca(), v.Z)
end

local function dash()
	local _, _, root = corpo()
	if not root then return end
	local inicio = root.Position
	tocar("dash")
	agir("Avança em alta velocidade")
	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e5, 0, 1e5)
	bv.Velocity = root.CFrame.LookVector * 120
	bv.Parent = root
	Debris:AddItem(bv, 0.2)
	task.delay(0.2, function()
		if root.Parent then feixe(inicio, root.Position, 2, 0.35) end
	end)
end

local function pararVoo()
	voando = false
	if voarVel then voarVel:Destroy() voarVel = nil end
	if voarGiro then voarGiro:Destroy() voarGiro = nil end
end

local function voar()
	if voando then pararVoo() pousar = os.clock() return false end
	local _, _, root = corpo()
	if not root then return false end
	voando = true
	agir("Levanta voo com os Dez Anéis")
	pousar = nil
	fimDaForma()
	animAtual = nil
	voarVel = Instance.new("BodyVelocity")
	voarVel.MaxForce = Vector3.new(1, 1, 1) * 1e6
	voarVel.Velocity = Vector3.new(0, 15, 0)
	voarVel.Parent = root
	voarGiro = Instance.new("BodyGyro")
	voarGiro.MaxTorque = Vector3.new(1, 1, 1) * 1e6
	voarGiro.P = 1e4
	voarGiro.CFrame = root.CFrame
	voarGiro.Parent = root
	return true
end

local function agilidade()
	local _, hum = corpo()
	if not hum then return rapido end
	rapido = not rapido
	if rapido then
		velocidadeOriginal = hum.WalkSpeed
		hum.WalkSpeed = 34
		agir("Acelera com agilidade sobre-humana")
	else
		hum.WalkSpeed = velocidadeOriginal
	end
	return rapido
end

local function alternarBarreira()
	if barreira then barreira:Destroy() barreira = nil return false end
	barreira = peca({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(12, 12, 12),
		Material = Enum.Material.ForceField,
	})
	tocar("barreira")
	agir("Cria uma barreira de energia ao redor de si")
	return true
end

local function amplificar()
	ampliado = not ampliado
	if aura then aura:Destroy() aura = nil end
	if ampliado then
		local char = corpo()
		aura = Instance.new("Highlight")
		aura.Adornee = char
		aura.FillColor = COR
		aura.FillTransparency = 0.7
		aura.OutlineColor = COR_CLARA
		aura.Parent = fx
		falar("Força dos Dez Anéis!")
		tocar("poder")
	end
	return ampliado
end

local function irPara(pos)
	local _, _, root = corpo()
	if not root then return end
	root.CFrame = root.CFrame - root.Position + pos + Vector3.new(0, 3.5, 0)
	root.AssemblyLinearVelocity = Vector3.new()
end

local function fecharPortais()
	for _, p in ipairs(portais) do p.model:Destroy() end
	portais = {}
end

local function criarPortal(chao)
	local model = Instance.new("Model")
	model.Parent = fx
	local centro = CFrame.new(chao + Vector3.new(0, 4.5, 0))
	local _, _, root = corpo()
	if root then
		local olhar = Vector3.new(root.Position.X, centro.Y, root.Position.Z)
		if (olhar - centro.Position).Magnitude > 1 then
			centro = CFrame.lookAt(centro.Position, olhar)
		end
	end
	for i = 1, 24 do
		local a = i / 24 * math.pi * 2
		peca({
			Parent = model,
			Size = Vector3.new(1.2, 0.5, 0.5),
			CFrame = centro * CFrame.new(math.cos(a) * 4, math.sin(a) * 4, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
		})
	end
	peca({
		Parent = model,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 7.6, 7.6),
		CFrame = centro * CFrame.Angles(0, math.pi / 2, 0),
		Transparency = 0.55,
		Color = COR_CLARA,
	})
	table.insert(portais, {model = model, pos = centro.Position, chao = chao})
end

----------------------------------------------------------------- INTERFACE
local gui = Instance.new("ScreenGui")
gui.Name = "ShangChiGUI"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function canto(obj, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = obj
end

local function botao(pai, texto)
	local b = Instance.new("TextButton")
	b.Text = texto
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextWrapped = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = Color3.fromRGB(110, 25, 20)
	b.Parent = pai
	canto(b)
	return b
end

local function arrastavel(alca, alvo)
	local arrastando, inicio, origem, moveu = false, nil, nil, false
	ligar(alca.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			arrastando, moveu = true, false
			inicio, origem = input.Position, alvo.Position
		end
	end)
	ligar(UIS.InputChanged, function(input)
		if arrastando and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local d = input.Position - inicio
			if d.Magnitude > 8 then moveu = true end
			alvo.Position = UDim2.new(origem.X.Scale, origem.X.Offset + d.X, origem.Y.Scale, origem.Y.Offset + d.Y)
		end
	end)
	ligar(UIS.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			arrastando = false
		end
	end)
	return function() return moveu end
end

local painel = Instance.new("Frame")
painel.Size = UDim2.new(0, 270, 0, 230)
painel.Position = UDim2.new(1, -280, 0, 50)
painel.BackgroundColor3 = Color3.fromRGB(20, 14, 12)
painel.BackgroundTransparency = 0.15
painel.Parent = gui
canto(painel, 12)

local titulo = Instance.new("TextLabel")
titulo.Size = UDim2.new(1, 0, 0, 26)
titulo.BackgroundTransparency = 1
titulo.Text = "SHANG-CHI - DEZ ANEIS"
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 13
titulo.TextColor3 = COR
titulo.Active = true
titulo.Parent = painel
arrastavel(titulo, painel)

local aviso = Instance.new("TextLabel")
aviso.Size = UDim2.new(1, 0, 0, 22)
aviso.Position = UDim2.new(0, 0, 1, 2)
aviso.BackgroundTransparency = 1
aviso.Text = ""
aviso.Font = Enum.Font.GothamBold
aviso.TextSize = 13
aviso.TextColor3 = COR_CLARA
aviso.TextStrokeTransparency = 0.3
aviso.Parent = painel

local function criarAba()
	local s = Instance.new("ScrollingFrame")
	s.Size = UDim2.new(1, -12, 1, -66)
	s.Position = UDim2.new(0, 6, 0, 60)
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 4
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.Parent = painel
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.new(0, 80, 0, 38)
	g.CellPadding = UDim2.new(0, 5, 0, 5)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = s
	return s
end

local abaPoderes, abaAneis, abaLuta = criarAba(), criarAba(), criarAba()
local abas = {abaPoderes, abaAneis, abaLuta}
for i, nome in ipairs({"PODERES", "ANEIS", "ARTES MARCIAIS"}) do
	abas[i].Visible = i == 1
	local tab = botao(painel, nome)
	tab.Size = UDim2.new(1 / 3, -6, 0, 28)
	tab.Position = UDim2.new((i - 1) / 3, 3, 0, 27)
	tab.TextSize = 10
	ligar(tab.Activated, function()
		for n, aba in ipairs(abas) do aba.Visible = n == i end
	end)
end

local ordem = 0
local botoesLiga = {}
local function acao(aba, texto, fn)
	local b = botao(aba, texto)
	ordem = ordem + 1
	b.LayoutOrder = ordem
	ligar(b.Activated, function() fn(b) end)
	return b
end

local function marcar(b, ligado)
	b.BackgroundColor3 = ligado and Color3.fromRGB(205, 125, 20) or Color3.fromRGB(110, 25, 20)
end

local function alternador(aba, texto, fn)
	local b = acao(aba, texto, function(b) marcar(b, fn()) end)
	table.insert(botoesLiga, b)
end

local function pedirToque(msg, fn)
	aviso.Text = msg
	aguardandoToque = fn
end

acao(abaPoderes, "COMBO KUNG FU", combo)
acao(abaPoderes, "RAJADA", rajada)
acao(abaPoderes, "EXPLOSAO", explosao)
acao(abaPoderes, "ONDA DE CHOQUE", onda)
acao(abaPoderes, "ATAQUE MULTIPLO", chuva)
acao(abaPoderes, "DASH", dash)
acao(abaPoderes, "IMPULSO AEREO", impulso)
alternador(abaPoderes, "VOAR", voar)
alternador(abaPoderes, "AGILIDADE", agilidade)
alternador(abaPoderes, "BARREIRA", alternarBarreira)
alternador(abaPoderes, "AMPLIAR FORCA", amplificar)
acao(abaPoderes, "TELEPORTE", function()
	pedirToque("Toque no lugar para teleportar", function(pos)
		local _, _, root = corpo()
		if root then esfera(root.Position, 10, 0.4) end
		tocar("teleporte")
		agir("Se teletransporta usando os Dez Anéis")
		irPara(pos)
		esfera(pos + Vector3.new(0, 3, 0), 10, 0.4)
	end)
end)
acao(abaPoderes, "PORTAL", function()
	if #portais > 0 then fecharPortais() agir("Fecha o portal") return end
	pedirToque("Toque onde o portal vai sair", function(pos)
		local _, _, root = corpo()
		if not root then return end
		local frente = root.Position + root.CFrame.LookVector * 10
		local hit = raio(frente + Vector3.new(0, 4, 0), Vector3.new(0, -30, 0))
		criarPortal(hit and hit.Position or (frente - Vector3.new(0, 3, 0)))
		criarPortal(pos)
		tocar("portal")
		agir("Abre um portal com os Dez Anéis")
	end)
end)
local function escolherModo(nome, texto)
	return function()
		agir(texto)
		modoAntes = nil
		modo = nome
		remotoPos = nil
	end
end
acao(abaAneis, "NOS BRACOS", escolherModo("BRACOS", "Recolhe os Dez Anéis nos braços"))
acao(abaAneis, "ORBITAR", escolherModo("ORBITA", "Faz os anéis orbitarem ao seu redor"))
acao(abaAneis, "ESCUDO NA FRENTE", escolherModo("ESCUDO", "Forma um escudo com os anéis"))
acao(abaAneis, "AURA NAS COSTAS", escolherModo("COSTAS", "Posiciona os anéis atrás das costas"))
acao(abaAneis, "CONTROLE REMOTO", function()
	pedirToque("Toque onde os aneis devem ir", function(pos)
		remotoPos = pos
		agir("Controla os anéis à distância")
	end)
end)
acao(abaAneis, "CHAMAR DE VOLTA", function()
	remotoPos = nil
	agir("Chama os anéis de volta")
end)
acao(abaAneis, "ANEIS MAIORES +", function() mudarTamanho(0.4) end)
acao(abaAneis, "ANEIS MENORES -", function() mudarTamanho(-0.4) end)

alternador(abaLuta, "POSTURA DE LUTA", function()
	postura = not postura
	if postura then agir("Assume a postura de luta") end
	return postura
end)
acao(abaLuta, "FORMA DE TA LO", function()
	if voando then return end
	tocar("forma")
	agir("Executa a forma de Ta Lo enquanto os anéis orbitam")
	modoAntes, modo = modo, "ORBITA"
	remotoPos = nil
end)
acao(abaLuta, "CHUTE GIRATORIO", function()
	tocar("chute")
	agir("Gira no ar e acerta um chute")
	task.delay(0.35, function()
		local _, _, root = corpo()
		if root then disco(root.Position, 18 * forca(), 0.4) end
	end)
end)
acao(abaLuta, "REVERENCIA", function()
	tocar("reverencia")
	agir("Faz uma reverência")
end)
acao(abaLuta, "POUSO HEROICO", function()
	tocar("pouso")
	local _, _, root = corpo()
	agir("Pousa com impacto no chão")
	if root then disco(root.Position - Vector3.new(0, 2.5, 0), 20 * forca(), 0.5) end
end)

local abrir = botao(gui, "10")
abrir.Size = UDim2.new(0, 46, 0, 46)
abrir.Position = UDim2.new(0, 12, 0.35, 0)
abrir.TextSize = 18
canto(abrir, 23)
local arrastou = arrastavel(abrir, abrir)
ligar(abrir.Activated, function()
	if not arrastou() then painel.Visible = not painel.Visible end
end)

----------------------------------------------------------------- TOQUE NO MAPA
local function tocou(r)
	if not aguardandoToque then return end
	local hit = raio(r.Origin, r.Direction * 500)
	if not hit then return end
	local fn = aguardandoToque
	aguardandoToque = nil
	aviso.Text = ""
	fn(hit.Position)
end

ligar(UIS.TouchTapInWorld, function(pos, processado)
	if not processado then tocou(workspace.CurrentCamera:ViewportPointToRay(pos.X, pos.Y)) end
end)
ligar(UIS.InputBegan, function(input, processado)
	if not processado and input.UserInputType == Enum.UserInputType.MouseButton1 then
		tocou(workspace.CurrentCamera:ScreenPointToRay(input.Position.X, input.Position.Y))
	end
end)

----------------------------------------------------------------- LOOPS
ligar(RunService.Stepped, function(_, dt)
	local char, hum, root = corpo()
	if not char then return end
	local t = os.clock()
	if char ~= charMapeado then
		estado = {}
		mapear(char)
	elseif t - ultimoMapa > 1 then
		mapear(char)
	end

	if pousar and t - pousar > 0.35 and hum.FloorMaterial ~= Enum.Material.Air then
		pousar = nil
		tocar("pouso")
		disco(root.Position - Vector3.new(0, 2.5, 0), 20 * forca(), 0.5)
	end

	local andando = hum.MoveDirection.Magnitude > 0.1
	local def, tempo
	if animAtual then
		tempo = t - animAtual.inicio
		if tempo > animAtual.def.total or (animAtual.def.parar and andando) then
			animAtual = nil
			fimDaForma()
		else
			def = animAtual.def
		end
	end
	if not def then
		if voando then
			def = andando and ANIMS.voar or ANIMS.pairar
		elseif postura and not andando then
			def = ANIMS.postura
		end
		tempo = t
	end

	local alvos = {}
	if def then
		local a, b, k = amostrar(def, tempo)
		for nome in pairs(def.juntas) do
			local j = juntas[nome]
			if j then
				local pos = nome == "Root" and mistura(a.p or ZERO, b.p or ZERO, k) or nil
				alvos[j] = transformar(j, mistura(a[nome] or ZERO, b[nome] or ZERO, k), pos)
			end
		end
		-- R15 desloca o corpo pela junta Root mesmo sem giro
		if juntas.Root and not def.juntas.Root and (a.p or b.p) then
			alvos[juntas.Root] = transformar(juntas.Root, ZERO, mistura(a.p or ZERO, b.p or ZERO, k))
		end
	end

	for j, cf in pairs(alvos) do
		local e = estado[j]
		if not e then
			e = {peso = 0}
			estado[j] = e
		end
		e.cf = cf
		e.peso = math.min(1, e.peso + dt * 12)
	end
	for j, e in pairs(estado) do
		if not alvos[j] then e.peso = e.peso - dt * 7 end
		if not j.Parent then
			estado[j] = nil
		elseif e.peso <= 0 then
			j.Transform = CFrame.new()
			estado[j] = nil
		else
			j.Transform = j.Transform:Lerp(e.cf, e.peso)
		end
	end
end)

local noPortal = false
ligar(RunService.RenderStepped, function(dt)
	local char, hum, root = corpo()
	if not char then return end
	local t = os.clock()

	for i, anel in ipairs(aneis) do
		local destino, grudado
		if anel.ate and t < anel.ate then
			destino = anel.alvo
		else
			destino, grudado = posicaoDoAnel(i, t, char, root)
		end
		if grudado then
			anel.model:PivotTo(destino)
		else
			anel.model:PivotTo(anel.model:GetPivot():Lerp(destino, math.min(1, dt * 14)))
		end
	end

	if barreira then
		barreira.CFrame = CFrame.new(root.Position)
	end

	if voando and voarVel then
		local look = workspace.CurrentCamera.CFrame.LookVector
		local mover = hum.MoveDirection
		local plano = Vector3.new(look.X, 0, look.Z)
		local frente = plano.Magnitude > 0 and mover:Dot(plano.Unit) or 0
		voarVel.Velocity = (mover + Vector3.new(0, look.Y * frente, 0)) * 70 * forca()
		voarGiro.CFrame = CFrame.lookAt(root.Position, root.Position + look)
	end

	-- so teleporta ao ENTRAR no portal, para nao ficar indo e voltando
	if #portais == 2 then
		local dentro
		for i, p in ipairs(portais) do
			if (root.Position - p.pos).Magnitude < 4 then dentro = i end
		end
		if dentro and not noPortal then irPara(portais[3 - dentro].chao) end
		noPortal = dentro ~= nil
	end
end)

----------------------------------------------------------------- RESET / LIMPEZA
local function resetar()
	pararVoo()
	fimDaForma()
	animAtual, postura, pousar = nil, false, nil
	rapido, ampliado = false, false
	remotoPos, aguardandoToque = nil, nil
	aviso.Text = ""
	if barreira then barreira:Destroy() barreira = nil end
	if aura then aura:Destroy() aura = nil end
	fecharPortais()
	for _, b in ipairs(botoesLiga) do marcar(b, false) end
end

ligar(player.CharacterAdded, resetar)

_G.ShangChiLimpar = function()
	local _, hum = corpo()
	if hum and rapido then hum.WalkSpeed = velocidadeOriginal end
	resetar()
	for _, c in ipairs(conexoes) do c:Disconnect() end
	for j in pairs(estado) do j.Transform = CFrame.new() end
	gui:Destroy()
	fx:Destroy()
end
