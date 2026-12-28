AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Ящик с лутом"
ENT.Category = "GTarkov"
ENT.Spawnable = false
ENT.AdminOnly = false

-- Наш собственный ящик лута: НЕ зависит от ZDL (ent_zd_loot_chest).
-- Вся начинка считается нашей логикой: E.OpenChestContainer -> E._zdfExtGrid.
if SERVER then
    -- Модели — только те, что есть почти в любой сборке GMod (HL2-контент).
    -- Материалы моделей НЕ подменяем никогда: SetMaterial красит весь меш одним
    -- цветом (получается «зелёный картон»). У моделей свои нормальные текстуры.
    -- КРАСНЫЙ ERROR = модель не найдена на этой сборке (GMod подставляет models/error.mdl).
    -- Поэтому путь проверяем через util.IsValidModel и берём первый существующий.
    -- Размер ящика = тир лута, чтобы мелочь не содержала баллон с пропаном:
    --   тир1 / ammo / med  -> маленькая коробка
    --   mixed / тир2       -> средний деревянный ящик
    --   тир3 / rare        -> большой ящик
    local SIZE_BY_MODE = {
        tier1 = "small", ammo = "small", med = "small",
        mixed = "medium", tier2 = "medium",
        tier3 = "large", rare = "large",
    }
    local MODELS_BY_SIZE = {
        small  = { "models/props_junk/cardboard_box004a.mdl", "models/props_junk/wood_crate001a.mdl" },
        medium = { "models/props_junk/wood_crate001a.mdl" },
        large  = { "models/props_junk/wood_crate002a.mdl" },
    }

    local function validVariant(v)
        if not v or not isstring(v.model) then return false end
        if util and util.IsValidModel then return util.IsValidModel(v.model) and true or false end
        return true
    end

    local function pickVariant(mode)
        local size = SIZE_BY_MODE[string.lower(tostring(mode or "mixed"))] or "medium"
        local list = MODELS_BY_SIZE[size] or MODELS_BY_SIZE.medium
        local ok = {}
        for _, m in ipairs(list) do
            if validVariant({ model = m }) then ok[#ok + 1] = m end
        end
        if #ok == 0 then return { model = "models/props_junk/wood_crate001a.mdl" } end
        return { model = ok[math.random(#ok)] }
    end

    function ENT:Initialize()
        self.PresetLootMode = self.PresetLootMode or "mixed"
        local v = pickVariant(self.PresetLootMode)
        self:SetModel(v.model)
        if util and util.IsValidModel and not util.IsValidModel(v.model) then
            self:SetModel("models/props_junk/wood_crate001a.mdl")
        end
        -- Коллизия ровно по габаритам модели (OBB), иначе ящик «парит» над землёй
        -- или проваливается: у моделей разный размер и разный центр.
        local bmin, bmax = self:OBBMins(), self:OBBMaxs()
        if not bmin or not bmax or bmax.z - bmin.z < 4 then
            bmin, bmax = Vector(-22, -22, -17), Vector(22, 22, 17)
        end
        self._obbMin, self._obbMax = bmin, bmax
        self:PhysicsInitBox(bmin, bmax)
        self:SetCollisionBounds(bmin, bmax)
        -- ПОСАДКА: origin модели обычно в центре, поэтому ставим не «pos», а так,
        -- чтобы НИЖНЯЯ грань коллизии лежала на полу (раньше ящик уходил в землю).
        self:SnapToGround()
        self:SetMoveType(MOVETYPE_NONE)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        self:SetUseType(SIMPLE_USE)
        self:SetNWBool("ZDF_CrateOpened", false)
        self.PresetLootMode = self.PresetLootMode or "mixed"
        self._zdfExtGrid = nil
        self._zdfSearchedBy = {}
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then
            phys:EnableMotion(false)
            phys:Sleep()
        end
        self:SetNWString("ZDF_CrateMode", tostring(self.PresetLootMode))
        self:SetNWFloat("ZDF_CrateTop", (bmax and bmax.z) or 20)
    end

    function ENT:SnapToGround()
        local bmin = self._obbMin or Vector(0, 0, -17)
        local start = self:GetPos() + Vector(0, 0, 24)
        local tr = util.TraceLine({
            start = start,
            endpos = start - Vector(0, 0, 400),
            mask = MASK_SOLID_BRUSHONLY,
            filter = self,
        })
        if not tr.Hit then
            tr = util.TraceLine({
                start = start,
                endpos = start - Vector(0, 0, 400),
                mask = MASK_SOLID,
                filter = self,
            })
        end
        if tr.Hit and not tr.StartSolid then
            self:SetPos(tr.HitPos - Vector(0, 0, bmin.z))
        end
    end

    function ENT:GetLootMode()
        return self.PresetLootMode or "mixed"
    end

    -- Анимация вскрытия: ящик приподнимается и наклоняется, как открытая крышка.
    -- Срабатывает, когда обыск закончен (все предметы найдены).
    function ENT:PlayOpenAnim()
        if self._openAnim then return end
        self._openAnim = true
        local baseAng = self:GetAngles()
        local basePos = self:GetPos()
        local steps = 8
        for i = 1, steps do
            timer.Simple(i * 0.05, function()
                if not IsValid(self) then return end
                local k = i / steps
                local ang = Angle(baseAng.p + 9 * k, baseAng.y, baseAng.r)
                self:SetAngles(ang)
                self:SetPos(basePos + Vector(0, 0, 2 * k))
            end)
        end
        self:EmitSound("physics/wood/wood_crate_break" .. math.random(1, 3) .. ".wav", 58, 96, 0.5)
        self:SetNWBool("ZDF_CrateOpened", true)
    end

    function ENT:Use(activator)
        if not IsValid(activator) or not activator:IsPlayer() or not activator:Alive() then return end
        if activator:GetPos():DistToSqr(self:GetPos()) > 190 * 190 then return end
        local E = ZDF and ZDF.Extract
        if E and E.OpenChestContainer then
            E.OpenChestContainer(activator, self)
        end
        -- после обыска ящик «вскрыт»: анимация крышки, второй раз не открывается настежь
        timer.Simple(0.2, function()
            if not IsValid(self) then return end
            local E2 = ZDF and ZDF.Extract
            local st = self._zdfSearchedBy and self._zdfSearchedBy[E2.SearchOwnerId(activator)]
            if st and st.done then self:PlayOpenAnim() end
        end)
    end
end

if CLIENT then
    -- Плашка с ТИРОМ над ящиком: видно, что за контейнер, ещё до обыска.
    local TIER_BY_MODE = {
        tier1 = { n = 1, col = Color(150, 196, 150) },
        mixed = { n = 2, col = Color(224, 196, 108) },
        tier2 = { n = 2, col = Color(224, 196, 108) },
        tier3 = { n = 3, col = Color(224, 138, 72) },
        rare  = { n = 3, col = Color(232, 96, 72) },
        ammo  = { n = 2, col = Color(196, 180, 128) },
        med   = { n = 2, col = Color(150, 196, 196) },
    }

    function ENT:Draw()
        self:DrawModel()
        -- рисуем плашку только в разумной близости, чтобы не грузить кадр
        local lp = LocalPlayer()
        if not IsValid(lp) then return end
        local bmax = self:OBBMaxs()
        local top = (bmax and bmax.z) or self:GetNWFloat("ZDF_CrateTop", 20) or 20
        local base = self:GetPos() + Vector(0, 0, top + 14)
        if lp:GetPos():DistToSqr(base) > 220 * 220 then return end

        local opened = self:GetNWBool("ZDF_CrateOpened", false)
        local mode = string.lower(tostring(self:GetNWString("ZDF_CrateMode", "mixed")))
        local info = TIER_BY_MODE[mode] or TIER_BY_MODE.mixed
        local label = opened and "ОБЫСКАН" or ("ТИР " .. tostring(info.n))
        local col = opened and Color(140, 146, 136) or info.col

        -- билборд: плашка всегда развернута к игроку и стоит вертикально
        local ang = Angle(0, lp:EyeAngles().y - 90, 90)
        cam.Start3D2D(base, ang, 0.12)
            surface.SetFont("DermaLarge")
            local tw, th = surface.GetTextSize(label)
            local w, h = tw + 22, th + 12
            surface.SetDrawColor(10, 12, 10, 205)
            surface.DrawRect(-w / 2, -h / 2, w, h)
            surface.SetDrawColor(col.r, col.g, col.b, 230)
            surface.DrawOutlinedRect(-w / 2, -h / 2, w, h, 2)
            draw.SimpleText(label, "DermaLarge", 0, 0, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        cam.End3D2D()
    end
end
