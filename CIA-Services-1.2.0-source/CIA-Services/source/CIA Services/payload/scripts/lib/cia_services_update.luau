-- Tells the player that a newer CIA Services is out. Scripts have no web access: the
-- phone page asks GitHub, this part checks the answer, keeps it and shows the message.
-- Nothing is downloaded or installed.
return function(C,RELEASE,REPO)
 local M={KEY="cia_update_v1",DELAY=10,age=0,latest=nil,told=nil}
 -- "v1.2.3" or "1.2.3", with "-rcN" for test versions. Anything else is refused.
 local function parse(text)
  if type(text)~="string" or #text>24 then return end
  local a,b,c,rest=text:match("^v?(%d+)%.(%d+)%.(%d+)(.*)$")
  if not a then return end
  local rc=rest:match("^%-rc(%d+)$")
  if rest~="" and not rc then return end
  -- The final version comes after all of its test versions.
  return {tonumber(a),tonumber(b),tonumber(c),rc and tonumber(rc) or math.huge}
 end
 local function newer(a,b)
  local x,y=parse(a),parse(b);if not x or not y then return false end
  for i=1,4 do if x[i]~=y[i] then return x[i]>y[i] end end
  return false
 end
 -- Asked at every step: the two versions are only compared again when the answer changes.
 local checked,fresh=nil,false
 local function available()
  if M.latest~=checked then checked=M.latest;fresh=newer(checked,RELEASE) end
  return fresh
 end
 function M.restore()
  if M.loaded then return end
  local ok,r=C.get(M.KEY);if not ok then return end
  M.loaded=true
  if not M.latest and type(r)=="table" and parse(r.latest) then M.latest=r.latest;C.changed() end
 end
 -- From the phone page: the tag of the latest official release.
 function M.heard(tag)
  if not parse(tag) then C.log("UPDATE | answer ignored");return end
  tag=tag:gsub("^v","")
  C.log("UPDATE | installed="..RELEASE.." | latest="..tag.." | newer="..tostring(newer(tag,RELEASE)))
  if tag==M.latest then return end
  M.latest=tag;C.changed()
  local ok,saved=pcall(vise.storage.set,M.KEY,{latest=tag})
  if not ok or saved==false then C.log("UPDATE | not saved") end
 end
 function M.state()
  if available() then return {latest=M.latest,at="github.com/"..REPO} end
 end
 -- Once per game session and version, in free roam only.
 function M.step(dt)
  M.restore()
  if M.told==M.latest or not available() then return end
  if not C.player(false) then M.age=0;return end
  M.age=M.age+dt;if M.age<M.DELAY then return end
  M.told=M.latest
  C.say("Update "..M.latest.." is available. Download it at github.com/"..REPO..".",12)
 end
 return M
end
