-- SparkleCamera: gives the parked SparkleButt a real place in the world. Experimental; /sb ar
--
-- WoW does not tell addons where the camera points. This estimates it, without map pins:
--   heading  GetPlayerFacing() is exact while right-dragging. Left-drag orbiting is added from
--            mouse movement and fades as the camera swings back behind a moving character.
--   tilt     Mouse movement (GetCursorDelta) while the camera is being dragged. Sensitivity is
--            never guessed for long: every right-drag compares mouse travel with how far the
--            character really turned. Tilt is clamped where the game clamps it, so dragging
--            all the way up or down also removes any drift.
-- Camera constants and projection follow Starfall Trail (PxPerfectMike, MIT), which fitted them
-- from in-game samples. World axes as there: x grows west, y north, angles counterclockwise.
local C={}
SparkleCamera=C
local sin,cos,atan2,exp,sqrt=math.sin,math.cos,math.atan2,math.exp,math.sqrt
local abs,min,max,pi=math.abs,math.min,math.max,math.pi
if not atan2 then atan2=math.atan end
local rad,deg=math.rad,math.deg

local FOV,PIVOT,DIST_K,DIST_B=rad(52.98),2.556,0.8782,1.889
local TILT_LIMIT=rad(88)
local SIDE,DROP=180,-90     -- his usual spot, in UI units from the screen centre
local DEFAULT_GAIN=0.0045   -- radians per unit of mouse travel until the first right-drag
local FOLLOW=4              -- how briskly he returns to your side once you move

local db
local cam={tilt=rad(18),orbit=0,heading=0,zoom=10,ok=false}
local spot                  -- {a=world angle, r=yards out, z=height, h=his heading, depth=usual depth}
local samples,win={},{x=0,f=0,t=0}
local seen={look=0,silent=0,cx=0,cy=0}
local lastFacing,lastZoom,leftDrag,leftWas,lastX,lastY
local settle=0
C.scale=1

local function num(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return type(v)=="number" and v==v and v or nil
end
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return num(a),num(b) end
end
local function wrap(a) return (a+pi)%(2*pi)-pi end
local function cvar(name,default)
    local get=C_CVar and C_CVar.GetCVar or GetCVar
    local ok,v=pcall(get,name)
    v=ok and tonumber(v)
    return v or default
end

function C.Init(saved)
    db=saved; spot=nil
    if db.ar==nil then db.ar=true end -- on unless /sb ar off was chosen
end
function C.On() return db and db.ar and true or false end
function C.Reset() spot=nil; settle=0 end

-- Distance from camera to the point it circles. First person sits at the eyes.
local function Distance(zoom,tilt)
    local t=max(0,min(1,zoom/2)); t=t*t*(3-2*t)
    local d=(DIST_K*zoom+DIST_B)*t
    -- Looking up from behind, the ground stops the camera and pushes it closer.
    if tilt<0 then d=min(d,(PIVOT-0.3)/max(0.02,-sin(tilt))) end
    return d
end
local function Focal() return UIParent:GetHeight()/2/math.tan(FOV/2) end

-- Where he belongs for this view: the familiar place beside you, as a world spot.
local function Home(facing)
    local tilt=cam.zoom>1 and max(rad(4),min(rad(45),cam.tilt)) or 0
    local d=Distance(cam.zoom,tilt)
    local depth=max(4.5,d+1.5)
    local f=Focal()
    local right=(db.petSide=="left" and -SIDE or SIDE)/f*depth
    local up=DROP/f*depth
    local st,ct=sin(tilt),cos(tilt)
    local forward=-d*ct+depth*ct+up*st
    local z=max(0.6,PIVOT+d*st-depth*st+up*ct)
    -- forward/right of the character, turned into the world
    return wrap(facing+atan2(-right,forward)),sqrt(forward*forward+right*right),z,depth
end

local function CursorSigns(dx,dy)
    -- With a free cursor its position shows which way the deltas count.
    local x,y=read(GetCursorPosition)
    if x and y and lastX then
        seen.cx=max(-900,min(900,seen.cx+(x-lastX)*dx))
        seen.cy=max(-900,min(900,seen.cy+(y-lastY)*dy))
        if abs(seen.cx)>400 then db.arSignX=seen.cx>0 and 1 or -1 end
        if abs(seen.cy)>400 then db.arSignY=seen.cy>0 and 1 or -1 end
    end
    lastX,lastY=x,y
end

-- Mouse travel against real turning, judged over short stretches; the median shrugs off
-- stretches where the character was also turned by keyboard.
local function Learn(dx,turned,dt)
    win.x=win.x+dx; win.f=win.f+turned; win.t=win.t+dt
    if abs(win.x)>=80 and win.t>=0.1 then
        local g=-win.f/win.x
        if g>0.0002 and g<0.05 then
            samples[#samples+1]=g
            if #samples>9 then table.remove(samples,1) end
            local s={}; for i,v in ipairs(samples) do s[i]=v end
            table.sort(s); db.arGain=s[math.floor((#s+1)/2)]
        end
        win.x,win.f,win.t=0,0,0
    elseif win.t>1.5 then win.x,win.f,win.t=0,0,0 end
end

local function OverWorld()
    if GetMouseFoci then
        local ok,list=pcall(GetMouseFoci)
        if ok and type(list)=="table" then return list[1]==nil or list[1]==WorldFrame end
    end
    if GetMouseFocus then
        local ok,f=pcall(GetMouseFocus)
        if ok then return f==nil or f==WorldFrame end
    end
    return true
end

-- Call once per frame.
function C.Update(dt)
    if not C.On() then cam.ok=false; C.scale=1; return end
    local facing=read(GetPlayerFacing)
    if not facing then cam.ok=false; C.scale=1; spot=nil; lastFacing=nil; return end
    cam.zoom=read(GetCameraZoom) or cam.zoom
    local dx,dy=read(GetCursorDelta); dx,dy=(dx or 0),(dy or 0)
    local looking=IsMouselooking and IsMouselooking() and true or false
    local left=IsMouseButtonDown and IsMouseButtonDown("LeftButton") and true or false
    if left and not leftWas then leftDrag=OverWorld() elseif not left then leftDrag=false end
    leftWas=left
    local right=IsMouseButtonDown and IsMouseButtonDown("RightButton") and true or false
    if not looking and not left and not right then CursorSigns(dx,dy) else lastX,lastY=nil,nil end
    dx,dy=dx*(db.arSignX or 1),dy*(db.arSignY or 1)
    cam.dx,cam.dy=dx,dy

    local turned=lastFacing and wrap(facing-lastFacing) or 0
    lastFacing=facing
    if looking then
        seen.look=seen.look+1
        -- The first frames include the character snapping round to the camera.
        if seen.look>3 then
            Learn(dx,turned,dt)
            if dx==0 and dy==0 then seen.silent=seen.silent+abs(turned) else seen.silent=0; seen.works=true end
        end
        cam.orbit=0
    else
        seen.look=0; win.x,win.f,win.t=0,0,0
    end
    local gain=db.arGain or DEFAULT_GAIN
    if looking or leftDrag then
        if not looking then cam.orbit=wrap(cam.orbit-dx*gain) end
        local ratio=cvar("cameraPitchMoveSpeed",90)/max(1,cvar("cameraYawMoveSpeed",180))
        local invert=cvar("mouseInvertPitch",0)==1 and -1 or 1
        cam.tilt=max(-TILT_LIMIT,min(TILT_LIMIT,cam.tilt-dy*gain*ratio*invert*(db.arPitch or 1)))
    end
    local speed=read(GetUnitSpeed,"player") or 0
    local moving=speed>0.1
    if moving and not looking and not leftDrag then cam.orbit=cam.orbit*exp(-1.5*dt) end
    cam.heading=wrap(facing+cam.orbit)
    cam.ok=true

    -- He holds his spot while you look around, and comes along when you move or zoom.
    if lastZoom and abs(cam.zoom-lastZoom)>0.02 then settle=0.5 end
    lastZoom=cam.zoom
    settle=max(0,settle-dt)
    local a,r,z,depth=Home(facing)
    if not spot or spot.side~=db.petSide then
        spot={a=a,r=r,z=z,h=facing,depth=depth,side=db.petSide}
    elseif moving or settle>0 then
        local k=1-exp(-FOLLOW*dt)
        -- Swing round you, never straight through you.
        spot.a=wrap(spot.a+wrap(a-spot.a)*k)
        spot.r=spot.r+(r-spot.r)*k; spot.z=spot.z+(z-spot.z)*k
        spot.h=wrap(spot.h+wrap(facing-spot.h)*k); spot.depth=spot.depth+(depth-spot.depth)*k
    end

    -- Project the spot through the estimated camera.
    local d=Distance(cam.zoom,cam.tilt)
    local hx,hy=sin(cam.heading),cos(cam.heading)
    local st,ct=sin(cam.tilt),cos(cam.tilt)
    local vx=spot.r*sin(spot.a)+d*ct*hx
    local vy=spot.r*cos(spot.a)+d*ct*hy
    local vz=spot.z-PIVOT-d*st
    local along=vx*hx+vy*hy
    local xc,yc,zc=vy*hx-vx*hy,st*along+ct*vz,ct*along-st*vz
    local w,h,f=UIParent:GetWidth(),UIParent:GetHeight(),Focal()
    local edgeX,edgeY=w/2+260,h/2+260
    if zc>0.3 then
        C.x=w/2+max(-edgeX,min(edgeX,f*xc/zc))
        C.y=h/2+max(-edgeY,min(edgeY,f*yc/zc))
        C.scale=max(0.6,min(1.6,spot.depth/zc))
        cam.behind=false
    else -- behind the camera: wait just outside the side he left by
        C.x=w/2+(xc<0 and -edgeX or edgeX)
        C.scale=1; cam.behind=true
    end
end

-- Screen position of his spot (UIParent units from bottom left), or nil when AR is not running.
function C.Position() if cam.ok and spot and C.x and C.y then return C.x,C.y end end
-- Model facing that keeps him looking the same way in the world (pi = away from the viewer).
function C.Facing() if cam.ok and spot then return pi+wrap(spot.h-cam.heading) end end

---------------------------------------------------------------- readout and commands
local live
local function Lines()
    local mouse=type(GetCursorDelta)~="function" and "GetCursorDelta MISSING"
        or seen.works and "works while looking" or seen.silent>0.5 and "SILENT while looking" or "not tested yet: right-drag the camera"
    return {
        "AR "..(C.On() and (cam.ok and "running" or "paused (no facing here)") or "off").."   mouse: "..mouse,
        string.format("tilt %.0f (down is +)   heading %.0f   orbit %.0f   zoom %.1f",deg(cam.tilt),deg(cam.heading),deg(cam.orbit),cam.zoom),
        string.format("sensitivity %.5f (%s, %d samples)   tilt trim %.2f   signs %d %d",db.arGain or DEFAULT_GAIN,db.arGain and "learned" or "default",#samples,db.arPitch or 1,db.arSignX or 1,db.arSignY or 1),
        string.format("mouse speed settings: yaw %s pitch %s invert %s   he is %s",tostring(cvar("cameraYawMoveSpeed")),tostring(cvar("cameraPitchMoveSpeed")),tostring(cvar("mouseInvertPitch")),cam.behind and "behind you" or C.x and string.format("at %.0f, %.0f",C.x,C.y) or "unplaced"),
    }
end
local function Live()
    if not live then
        live=CreateFrame("Frame",nil,UIParent); live:SetSize(520,80); live:SetPoint("TOP",UIParent,"TOP",0,-120); live:Hide()
        local bg=live:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0,0,0,0.55)
        live.text=live:CreateFontString(nil,"OVERLAY","GameFontHighlight"); live.text:SetPoint("CENTER")
        live:SetScript("OnUpdate",function(self) self.text:SetText(table.concat(Lines(),"\n")) end)
    end
    live:SetShown(not live:IsShown())
end
function C.Command(arg,Say)
    local word,rest=arg:match("^(%S*)%s*(.-)$")
    if word=="" or word=="on" or word=="off" then
        if word=="" then db.ar=not db.ar else db.ar=word=="on" end
        C.Reset()
        Say(db.ar and "AR on: while parked beside you, I keep my place in the world. Look away and I leave your view; move and I come along. Right-drag side to side a little so I can learn your mouse."
            or "AR off: back to my usual spot on the screen.")
    elseif word=="level" then cam.tilt=0; C.Reset(); Say("Got it: this is straight ahead.")
    elseif word=="tilt" and tonumber(rest) then db.arPitch=max(0.2,min(4,tonumber(rest))); Say("AR tilt strength "..db.arPitch..". Higher moves me more when you look up or down.")
    elseif word=="flip" then db.arPitch=-(db.arPitch or 1); Say("AR up/down flipped.")
    elseif word=="live" then Live()
    elseif word=="forget" then db.arGain,db.arSignX,db.arSignY,db.arPitch=nil,nil,nil,nil; samples={}; seen.works,seen.silent,seen.cx,seen.cy=nil,0,0,0; C.Reset(); Say("AR calibration cleared.")
    elseif word=="status" then for _,l in ipairs(Lines()) do Say(l) end
    else Say("/sb ar | on | off | level (look at the horizon first) | tilt 1.0 | flip | live | status | forget") end
end
