local function BarycentricCoordinates(A, B, C)
    local v0 = C - A
    local v1 = B - A
    local dot00 = v0:Dot(v0)
    local dot01 = v0:Dot(v1)
    local dot11 = v1:Dot(v1)
    local det = dot00 * dot11 - dot01 * dot01
    if det == 0 then return function() return -1, -1 end end
    local scale = 1 / det
    return function(P)
        local v2 = P - A
        local dot02 = v0:Dot(v2)
        local dot12 = v1:Dot(v2)
        local u = (dot11*dot02 - dot01*dot12)*scale
        local v = (dot00*dot12 - dot01*dot02)*scale
        return u, v
    end
end

local function NewTriangleTester(a, b, c)
    local coords = BarycentricCoordinates(a, b, c)
    return function(p)
        local u, v = coords(p)
        return u >= 0 and v >= 0 and u + v <= 1
    end
end

local function NewQuadrilateralTester(a, b, c, d)
    local t1, t2 = NewTriangleTester(a, b, c), NewTriangleTester(c, d, a)
    return function(p) return t1(p) or t2(p) end
end

local function ContainsXZ(a, b, c, d, x, z)
    local ab = (b.x - a.x) * (z - a.z) - (b.z - a.z) * (x - a.x)
    local bc = (c.x - b.x) * (z - b.z) - (c.z - b.z) * (x - b.x)
    local cd = (d.x - c.x) * (z - c.z) - (d.z - c.z) * (x - c.x)
    local da = (a.x - d.x) * (z - d.z) - (a.z - d.z) * (x - d.x)
    return (ab >= 0 and bc >= 0 and cd >= 0 and da >= 0)
        or (ab <= 0 and bc <= 0 and cd <= 0 and da <= 0)
end

return {
    BarycentricCoordinates = BarycentricCoordinates,
    NewTriangleTester = NewTriangleTester,
    NewQuadrilateralTester = NewQuadrilateralTester,
    ContainsXZ = ContainsXZ,
}