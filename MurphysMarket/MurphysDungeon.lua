-- Dungeon receipt recorder; independent of world coordinates.
local f=CreateFrame('Frame')
local db,active,seen=nil,nil,{}
local function public(v) return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v)) end
local function sync()
 if not db then return end
 local name,kind,_,_,_,_,_,id=GetInstanceInfo()
 if not public(name) or not public(kind) or not public(id) then return end
 if kind~='party' or type(name)~='string' then active=nil; return end
 local key=tostring(id or name)..':'..name
 if active and active.key==key then return end
 active={key=key,name=name,started=time(),last=time(),items={}}
 table.insert(db.sessions,active)
 print("Murphy's Advisor: recording "..name)
end
local function receipt(...)
 sync(); if not active then return end
 local msg=...; local line,guid=select(11,...); local player=UnitGUID('player')
 if not public(msg) or not public(line) or not public(guid) or not public(player) then return end
 if type(msg)~='string' or type(guid)~='string' or guid~=player then return end
 -- English receipt prefixes only; exclude roll messages and created items.
 if not (msg:find('^You receive loot:') or msg:find('^You receive item:')) then return end
 if line and seen[line] then return end
 local id=tonumber(msg:match('|Hitem:(%d+)')); if not id then return end
 local qty=tonumber(msg:match('|h|r%s*[xX]%s*(%d+)') or msg:match('|h%s*[xX]%s*(%d+)')) or 1
 if qty<1 then return end
 if line then seen[line]=true end
 local a=active.items[id] or {id=id,name=msg:match('|h%[(.-)%]|h') or ('Item '..id),quantity=0}
 a.quantity=a.quantity+qty; active.items[id]=a; active.last=time()
end
f:RegisterEvent('PLAYER_LOGIN'); f:RegisterEvent('PLAYER_ENTERING_WORLD'); f:RegisterEvent('ZONE_CHANGED_NEW_AREA'); f:RegisterEvent('CHAT_MSG_LOOT')
f:SetScript('OnEvent',function(_,e,...)
 if e=='PLAYER_LOGIN' then MurphysDungeonDB=MurphysDungeonDB or {sessions={}}; db=MurphysDungeonDB; db.sessions=db.sessions or {}; sync()
 elseif e=='CHAT_MSG_LOOT' then receipt(...) else sync() end
end)
SLASH_MURPHYDUNGEON1='/mdungeon'
SlashCmdList.MURPHYDUNGEON=function()
 if not db then return end
 sync(); local s=active or db.sessions[#db.sessions]; if not s then print("Murphy: no dungeon observations yet."); return end
 print(s.name..' - '..(active and 'recording' or 'last visit'))
 local n=0; for _,a in pairs(s.items) do n=n+1; print(a.name..' x'..a.quantity) end
 print(n..' distinct items; '..#db.sessions..' recorded visits.')
end
function MurphysDungeonAdvice()
 local by={}; local market=MurphysMarketDB; local key=GetRealmName()..' / '..(UnitFactionGroup('player') or 'Unknown'); local snap=market and market.markets and market.markets[key]; local prices=snap and snap.items or {}
 for _,s in ipairs(db and db.sessions or {}) do for id,it in pairs(s.items) do
  local k=s.key..':'..id; local a=by[k]
  if not a then
   local name,_,quality,_,_,_,_,_,_,_,vendor,class,_,bind=C_Item.GetItemInfo(id)
   local price=prices[id] and prices[id].medianBuyout
   local useMarket=public(class) and public(bind) and class==7 and bind~=1 and public(price) and type(price)=='number' and price>0
   local v=useMarket and price or (public(vendor) and type(vendor)=='number' and vendor or 0)
   a={id=id,name=it.name,zone=s.name,source=useMarket and 'AH' or 'Vendor',price=math.floor(v+.5),qty=0}; by[k]=a
  end
  a.qty=a.qty+it.quantity
 end end
 local out={}; for _,a in pairs(by) do out[#out+1]=a end
 table.sort(out,function(a,b) return a.price*a.qty>b.price*b.qty end); return out
end
