AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Предмет (выброшенный)"
ENT.Category = "GTarkov"
ENT.Spawnable = false

if SERVER then
    local function isOffsetGearModel(mdl, slot)
        local ml = string.lower(mdl or "")
        if string.find(ml, "models/eft_modular/gear/", 1, true) then return true end
        if slot == "armor" or slot == "rig" or slot == "backpack" or slot == "helmet" or slot == "headset" or slot == "nvg" or slot == "facecover" then return true end
        return false
    end

    local function isSmallPropModel(mdl, slot, cat)
        local ml = string.lower(mdl or "")
        if slot == "mag" or slot == "attachment" or cat == "mag" or cat == "attachment" or cat == "ammo" or cat == "loot" then
            return true
        end
        if string.find(ml, "models/viper/mw/attachments/", 1, true) then return true end
        if string.find(ml, "models/weapons/arc9/darsu_eft/mods/", 1, true) then return true end
        return false
    end

    local function gearBoxFor(mdl, slot, cat)
        local ml = string.lower(mdl or "")
        if slot == "helmet" or slot == "nvg" or slot == "headset" or slot == "facecover"
           or string.find(ml, "/helmets/", 1, true) or string.find(ml, "/nvg/", 1, true)
           or string.find(ml, "/headsets/", 1, true) or string.find(ml, "/facecover/", 1, true) then
            return Vector(-7, -7, -1), Vector(7, 7, 10), 0.8
        end
        if slot == "armor" or slot == "rig" or slot == "backpack"
           or string.find(ml, "/armor/", 1, true)
           or string.find(ml, "/rigs/", 1, true)
           or string.find(ml, "/backpacks/", 1, true) then
            return Vector(-11, -10, -1), Vector(11, 10, 18), 2.8
        end
        if isSmallPropModel(mdl, slot, cat) then
            return Vector(-6, -6, -2.5), Vector(6, 6, 4.5), 0.35
        end
        return Vector(-5, -4, -4), Vector(5, 4, 6), 0.4
    end

    function ENT:Initialize()
        if not self._itemData then
            self:SetModel("models/props_junk/cardboard_box004a.mdl")
        end
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        self:SetUseType(SIMPLE_USE)
        if self.UseTriggerBounds then self:UseTriggerBounds(true, 18) end
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then phys:Wake() end
        self._expire = CurTime() + 600
    end

    function ENT:SetupItem(item)
        self._itemData = table.Copy(item)
        local d = ZDF and ZDF.Extract and ZDF.Extract.GetDef(item.id)
        local mdl = (d and d.model and d.model ~= "") and d.model or "models/props_junk/cardboard_box004a.mdl"
        if file and file.Exists and file.Exists(mdl, "GAME") and util.IsValidModel(mdl) then
            self:SetModel(mdl)
        else
            mdl = "models/props_junk/cardboard_box004a.mdl"
            self:SetModel(mdl)
        end
        local cat = d and d.cat or ""
        local slot = d and (d.slot or d.cat) or ""
        local isGear = isOffsetGearModel(mdl, slot)
        local isSmall = isSmallPropModel(mdl, slot, cat)
        local itemId = tostring(item.id or "")
        local isCustomLoot = (itemId == "loot_bolts" or itemId == "loot_tape" or itemId == "loot_wire"
            or itemId == "loot_reagent" or itemId == "loot_dogtag" or itemId == "tool_speedloader")
        local useCustomMesh = isCustomLoot and not string.find(string.lower(mdl), "models/zdf_extract/loot/", 1, true)
        local useBox = isGear or isSmall or useCustomMesh
        local phys
        if not useBox then
            self:PhysicsInit(SOLID_VPHYSICS)
            self:SetSolid(SOLID_VPHYSICS)
            self:SetMoveType(MOVETYPE_VPHYSICS)
            phys = self:GetPhysicsObject()
            if not IsValid(phys) then useBox = true end
        end
        if useBox then
            -- Модели брони/разгрузок/рюкзаков/шлемов/ПНВ из EFT имеют origin у ног игрока (z=0),
            -- а мелкие магазины/обвесы (MW/EFT) дают крошечную VPhysics-коробку, в которую трудно попасть [E]!
            -- Задаём плотный наземный хитбокс в (0,0,0) и сдвигаем визуал прямо в него.
            local bmin, bmax, mass
            if useCustomMesh then
                bmin, bmax, mass = Vector(-6, -6, 0), Vector(6, 6, 7), 0.55
            else
                bmin, bmax, mass = gearBoxFor(mdl, slot, cat)
            end
            self:PhysicsInitBox(bmin, bmax)
            self:SetSolid(SOLID_VPHYSICS)
            self:SetCollisionBounds(bmin, bmax)
            self:SetMoveType(MOVETYPE_VPHYSICS)
            self:SetAngles(Angle(0, math.random(0, 359), 0))
            phys = self:GetPhysicsObject()
            if IsValid(phys) then
                phys:SetMass(math.max(1.0, mass))
                phys:SetDamping(1.2, 4.0)
                phys:SetAngleDragCoefficient(60)
                phys:SetAngleVelocity(vector_origin)
                phys:EnableMotion(true)
            end
        end
        self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        self:SetUseType(SIMPLE_USE)
        if useCustomMesh then self:DrawShadow(false) end
        if self.UseTriggerBounds then self:UseTriggerBounds(true, 18) end
        if IsValid(phys) then phys:Wake() end
        self:SetNWString("ZDF_ItemId", itemId)
        self:SetNWString("ZDF_ItemName", d and d.name or item.id)
        self:SetNWInt("ZDF_ItemAmt", item.amt or 1)
        self:SetNWString("ZDF_ItemSlot", slot)
        self:SetNWBool("ZDF_IsGearOffset", isGear)
        self._isGear = isGear or useCustomMesh
    end

    function ENT:Use(activator)
        if self._picked then return end
        if not IsValid(activator) or not activator:IsPlayer() or not activator:Alive() then return end
        if not self._itemData or not ZDF or not ZDF.Extract then return end
        if (activator._zdfLastPickupAt or 0) + 0.12 > CurTime() then return end
        self._picked = true
        activator._zdfLastPickupAt = CurTime()
        local ok, reason = ZDF.Extract.TryAddItemToPlayer(activator, self._itemData, true)
        if ok then
            if ZDF and ZDF.Extract and ZDF.Extract.PlayUISound then
                ZDF.Extract.PlayUISound("item_pickup", activator)
            else
                activator:EmitSound("items/itempickup.wav", 65, 100, 0.8)
            end
            ZDF.Extract.Notify(activator, "Подобрано: " .. self:GetNWString("ZDF_ItemName", "предмет"))
            if ZDF.Extract.IsBunkerMap and ZDF.Extract.IsBunkerMap() and ZDF.Extract.SaveProfile then
                ZDF.Extract.SaveProfile(activator)
            end
            self:Remove()
        else
            self._picked = nil
            ZDF.Extract.Notify(activator, reason == "overweight" and "Критический перегруз!" or "Нет места в инвентаре!", "err")
        end
    end

    -- Умный подбор [E] по конусу взгляда (чтобы мелкие магазины, патроны и обвесы всегда брались с первого раза)
    hook.Add("KeyPress", "ZDF_Ext_SmartWorldPickup", function(ply, key)
        if key ~= IN_USE then return end
        if not IsValid(ply) or not ply:Alive() then return end
        if (ply._zdfLastPickupAt or 0) + 0.12 > CurTime() then return end
        local eyePos = ply:EyePos()
        local aim = ply:GetAimVector()
        -- Если игрок смотрит в упор на дверь/контейнер/терминал — не перехватываем [E]
        local tr = util.TraceLine({
            start = eyePos,
            endpos = eyePos + aim * 115,
            filter = ply,
            mask = MASK_SOLID,
        })
        if IsValid(tr.Entity) then
            local tc = tr.Entity:GetClass()
            if tc == "ent_zdf_world_item" then
                tr.Entity:Use(ply, ply, USE_ON, 1)
                return
            elseif not tr.Entity:IsWorld() and tc ~= "prop_physics" then
                return
            end
        end
        local best, bestScore = nil, -1
        for _, ent in ipairs(ents.FindInSphere(eyePos, 138)) do
            if IsValid(ent) and ent:GetClass() == "ent_zdf_world_item" and not ent._picked then
                local delta = ent:WorldSpaceCenter() - eyePos
                local dist = delta:Length()
                if dist > 0.1 and dist <= 138 then
                    local dot = (delta / dist):Dot(aim)
                    local needDot = (dist <= 78) and 0.62 or 0.85
                    if dot >= needDot then
                        local score = dot - dist * 0.0018
                        if score > bestScore then
                            bestScore = score
                            best = ent
                        end
                    end
                end
            end
        end
        if IsValid(best) then
            best:Use(ply, ply, USE_ON, 1)
        end
    end)

    function ENT:Think()
        if self._expire and CurTime() >= self._expire then self:Remove(); return end
        local pos = self:GetPos()
        if not util.IsInWorld(pos) or pos.z < -15000 then
            local back = (IsValid(self._dropper) and (self._dropper:GetPos() + Vector(0, 0, 22))) or self._safePos
            if back then
                self:SetPos(back)
                local phys = self:GetPhysicsObject()
                if IsValid(phys) then
                    phys:SetVelocity(vector_origin)
                    phys:SetAngleVelocity(vector_origin)
                    phys:Wake()
                end
            end
        end
        if self._isGear then
            local a = self:GetAngles()
            if math.abs(math.NormalizeAngle(a.p)) > 12 or math.abs(math.NormalizeAngle(a.r)) > 12 then
                self:SetAngles(Angle(0, a.y, 0))
                local phys = self:GetPhysicsObject()
                if IsValid(phys) then phys:SetAngleVelocity(vector_origin) end
            end
            self:NextThink(CurTime() + 0.5)
            return true
        end
        self:NextThink(CurTime() + 1.0)
        return true
    end
end

if CLIENT then
    local worldOffsetCache = {}

    local function getGroundVisualOffset(ent, mdl)
        local cached = worldOffsetCache[mdl]
        if cached then return cached.off, cached.labelZ, cached.rmin, cached.rmax, cached.isEftGear end

        local ml = string.lower(mdl or "")
        local isEftGear = string.find(ml, "models/eft_modular/gear/", 1, true) ~= nil

        local bmin, bmax
        if util and util.GetModelMeshes and mdl and mdl ~= "" then
            local ok, meshes = pcall(util.GetModelMeshes, mdl, 0, 0)
            if ok and istable(meshes) and #meshes > 0 then
                local minX, minY, minZ = math.huge, math.huge, math.huge
                local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
                local count = 0
                local zVals = isEftGear and {} or nil
                for _, m in ipairs(meshes) do
                    local tris = m and m.triangles
                    if istable(tris) and #tris > 0 then
                        local step = isEftGear and math.max(1, math.floor(#tris / 900)) or math.max(1, math.floor(#tris / 450))
                        for i = 1, #tris, step do
                            local p = tris[i] and tris[i].pos
                            if p then
                                -- Отбрасываем одиночные нулевые вершины bindpose у EFT bonemerge-шмота
                                if isEftGear and math.abs(p.x) < 0.05 and math.abs(p.y) < 0.05 and math.abs(p.z) < 0.05 then
                                    -- skip origin sentinel
                                else
                                    if p.x < minX then minX = p.x end
                                    if p.y < minY then minY = p.y end
                                    if p.z < minZ then minZ = p.z end
                                    if p.x > maxX then maxX = p.x end
                                    if p.y > maxY then maxY = p.y end
                                    if p.z > maxZ then maxZ = p.z end
                                    if zVals then zVals[#zVals + 1] = p.z end
                                    count = count + 1
                                end
                            end
                        end
                    end
                end
                if count >= 3 and maxZ > minZ then
                    if zVals and #zVals >= 40 then
                        table.sort(zVals)
                        local lowIdx = math.max(1, math.floor(#zVals * 0.02))
                        minZ = zVals[lowIdx]
                    end
                    bmin = Vector(minX, minY, minZ)
                    bmax = Vector(maxX, maxY, maxZ)
                end
            end
        end
        if not bmin then
            local lo, hi = ent:GetModelBounds()
            if lo and hi and hi.z > lo.z then bmin, bmax = lo, hi end
        end

        local off = nil
        local labelZ = 14
        local rmin, rmax = Vector(-28, -28, -16), Vector(28, 28, 32)
        if bmin and bmax then
            local cx = (bmin.x + bmax.x) * 0.5
            local cy = (bmin.y + bmax.y) * 0.5
            if isEftGear or bmin.z > 6 or bmax.z < -6 or math.abs(cx) > 8 or math.abs(cy) > 8 then
                -- Прижимаем нижний край меша прямо к земле (self:GetPos().z), с защитой от битых/выброшенных вершин!
                local oz = math.Clamp(-bmin.z - 1, -85, 85)
                off = Vector(math.Clamp(-cx, -24, 24), math.Clamp(-cy, -24, 24), oz)
                labelZ = math.Clamp((bmax.z - bmin.z) + 4, 14, 30)
                rmin = Vector(-40, -40, -16)
                rmax = Vector(40, 40, math.Clamp(bmax.z + 18, 40, 96))
            else
                labelZ = math.Clamp(bmax.z + 6, 12, 26)
            end
        elseif isEftGear then
            local zShift = (string.find(ml, "/helmets/", 1, true) or string.find(ml, "/nvg/", 1, true) or string.find(ml, "/headsets/", 1, true) or string.find(ml, "/facecover/", 1, true)) and -64 or -44
            off = Vector(0, 0, zShift)
            labelZ = 18
            rmin, rmax = Vector(-40, -40, -16), Vector(40, 40, 82)
        end

        worldOffsetCache[mdl] = { off = off or false, labelZ = labelZ, rmin = rmin, rmax = rmax, isEftGear = isEftGear }
        return off or false, labelZ, rmin, rmax, isEftGear
    end

    function ENT:Draw()
        local mdl = self:GetModel()
        local itemId = self:GetNWString("ZDF_ItemId", "")
        local cm = ZDF and ZDF.Extract and ZDF.Extract.CustomMeshes
        if cm and cm.ShouldDraw and cm.ShouldDraw(itemId, mdl) then
            local info = cm.GetInfo(itemId)
            if info then
                if self._zdfCachedCustom ~= itemId then
                    self._zdfCachedCustom = itemId
                    self._zdfLabelZ = info.labelZ
                    self:SetRenderBounds(info.bmin - Vector(6, 6, 4), info.bmax + Vector(6, 6, 10))
                end
                cm.DrawWorld(itemId, self:GetPos(), self:GetAngles())
                local ply = LocalPlayer()
                if not IsValid(ply) or self:GetPos():DistToSqr(ply:GetPos()) > 220 * 220 then return end
                local sc = (self:GetPos() + Vector(0, 0, self._zdfLabelZ or 12)):ToScreen()
                if sc.visible then
                    local nm = self:GetNWString("ZDF_ItemName", "")
                    local amt = self:GetNWInt("ZDF_ItemAmt", 1)
                    local label = (amt > 1) and (nm .. " x" .. amt .. " [E]") or (nm .. " [E]")
                    cam.Start2D()
                        draw.SimpleTextOutlined(label, "ZDF_Ext_Small", sc.x, sc.y, Color(235, 245, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
                    cam.End2D()
                end
                return
            end
        end

        if mdl and mdl ~= "" and self._zdfCachedMdl ~= mdl then
            local off, lz, rmin, rmax, eg = getGroundVisualOffset(self, mdl)
            self._zdfCachedMdl = mdl
            self._zdfVisOff = off or nil
            self._zdfLabelZ = lz
            self._zdfIsEftGear = eg
            self:SetRenderBounds(rmin, rmax)
        end
        if self._zdfVisOff then
            local targetRO
            if self._zdfIsEftGear then
                -- Для EFT-экипировки (рюкзаки/броники/разгрузки/шлемы) держим вертикально в мировом Z,
                -- чтобы на склонах и крышах оффсет не уносило вбок и предмет не висел над тенью!
                local yawAng = Angle(0, self:GetAngles().y, 0)
                local xy = Vector(self._zdfVisOff.x, self._zdfVisOff.y, 0)
                xy:Rotate(yawAng)
                targetRO = self:GetPos() + Vector(xy.x, xy.y, self._zdfVisOff.z)
                self:SetRenderAngles(yawAng)
            else
                targetRO = self:LocalToWorld(self._zdfVisOff)
                self:SetRenderAngles()
            end
            if not self._zdfLastRO or self._zdfLastRO:DistToSqr(targetRO) > 0.25 then
                self._zdfLastRO = targetRO
                self:SetRenderOrigin(targetRO)
                self:InvalidateBoneCache()
            else
                self:SetRenderOrigin(targetRO)
            end
            self:SetupBones()
        else
            self._zdfLastRO = nil
            self:SetRenderOrigin()
            self:SetRenderAngles()
        end
        self:DrawModel()

        local ply = LocalPlayer()
        if not IsValid(ply) or self:GetPos():DistToSqr(ply:GetPos()) > 220 * 220 then return end
        local sc = (self:GetPos() + Vector(0, 0, self._zdfLabelZ or 14)):ToScreen()
        if sc.visible then
            local nm = self:GetNWString("ZDF_ItemName", "")
            local amt = self:GetNWInt("ZDF_ItemAmt", 1)
            local label = (amt > 1) and (nm .. " x" .. amt .. " [E]") or (nm .. " [E]")
            cam.Start2D()
                draw.SimpleTextOutlined(label, "ZDF_Ext_Small", sc.x, sc.y, Color(235, 245, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
            cam.End2D()
        end
    end

    function ENT:OnRemove()
        self:SetRenderOrigin()
        self:SetRenderAngles()
    end
end
