-- Hostile air-defence sites (standard Export API; nothing is shown when the
-- server does not allow object export). Units of one system in one group form
-- one site (built in export/world.lua). Ring centre = mean of its launchers;
-- state = emitting (1) / radar off or radar destroyed (0).
-- Row: code state bearing_deg distance_m radius_m
return function(C,root)
local M={}
local base=dofile(root..'export/threat_table.lua')
local systems,options={},{}
for k,v in pairs(base.options) do options[k]=v end
local ok,user=pcall(dofile,root..'threat_user.lua')
if ok and type(user)=='table' then
    if type(user.systems)=='table' then for _,s in ipairs(user.systems) do systems[#systems+1]=s end end
    if type(user.options)=='table' then for k,v in pairs(user.options) do options[k]=v end end
end
for _,s in ipairs(base.systems) do systems[#systems+1]=s end
for _,s in ipairs(systems) do
    s.has_radar=false
    for _,p in ipairs(s.p or {}) do if p[2]=='tr' then s.has_radar=true end end
end
local cache={}
local function match(name)
    if type(name)~='string' then return nil end
    local key=name:lower()
    local hit=cache[key]
    if hit==nil then
        hit=false
        for _,s in ipairs(systems) do
            for _,p in ipairs(s.p or {}) do
                if key:find(p[1],1,true) then hit={system=s,role=p[2]};break end
            end
            if hit then break end
        end
        cache[key]=hit
    end
    return hit or nil
end
M.match=match
-- Rows from the air-defence sites kept by the world cache (export/world.lua),
-- placed relative to the current ownship position every cycle.
function M.append(parts,self,now,ctx)
    local rows={}
    local own=self.Position
    local heading=C.num(self.Heading) or 0
    local side=ctx.own_side
    if ctx.world==true and type(ctx.sites)=='table' and type(own)=='table' and C.num(own.x) and C.num(own.z) and (side==1 or side==2) then
        for _,site in ipairs(ctx.sites) do
            local dx,dz=site.x-own.x,site.z-own.z
            local distance=math.sqrt(dx*dx+dz*dz)
            local state=1
            if site.system.has_radar and #site.radars==0 then state=0
            elseif site.flag_seen and not site.emitting then state=0 end
            rows[#rows+1]={site.system.code,state,C.wrap180(math.deg(C.atan2(dz,dx)-heading)),distance,site.system.range or 0}
        end
        table.sort(rows,function(a,b) local ea,eb=a[4]-a[5],b[4]-b[5];if ea~=eb then return ea<eb end return a[4]<b[4] end)
        while #rows>(options.max_rows or 40) do rows[#rows]=nil end
    end
    parts[#parts+1]=string.format('F15THR1 %.3f %d\n',now,#rows)
    for _,r in ipairs(rows) do parts[#parts+1]=string.format('%d %d %.3f %.1f %.1f\n',r[1],r[2],r[3],r[4],r[5]) end
    parts[#parts+1]=string.format('END %.3f\n',now)
end
M.options=options
return M
end
