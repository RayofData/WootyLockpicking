-- Exercise the visible UI through the mock event bus, including the sequence
-- that showed only the first line of the old receipt in the game client.
return function(A,eq,fire,advance,trade,pick,finish,pay,hear,units,card,invites,clock,objects)
    local r=WootyLockpickingReceipt
    local function click(button) button.scripts.OnClick(button) end
    local function checkRow(i,name,skill,qty)
        local row=r.rows[i]
        eq(row.box:IsShown() and row.skill:IsShown() and row.qty:IsShown(),true,"visible item fields")
        eq(row.box.txt,name,"box name")
        eq(row.skill.txt,tostring(skill),"lockpicking rank")
        eq(row.qty.txt,tostring(qty),"quantity")
        eq(row.box.point[3],row.skill.point[3],"name and skill aligned")
        eq(row.skill.point[3],row.qty.point[3],"skill and quantity aligned")
    end
    local function layout()
        local controls=-r.thank.point[3]
        local prior=0
        for _,f in ipairs(objects) do
            if f.parent==r and f.kind=="FontString" and f:IsShown() then
                eq(f.txt:find("\n",1,true),nil,"no label needs a second explicit line")
                eq(f:GetHeight()>=f:GetStringHeight(),true,"visible field has enough height")
                eq(-f.point[3]+f:GetHeight()<=controls,true,"field fits above footer")
            end
        end
        for _,row in ipairs(r.rows) do
            if row.box:IsShown() then
                local y=-row.box.point[3]
                eq(y>=prior,true,"no box rows overlap")
                prior=y+row.box:GetStringHeight()
            end
        end
        eq(controls+24<r:GetHeight(),true,"buttons inside panel")
    end
    local who="Bob Smith"
    local first={"Strong Iron Lockbox","|Hitem:4636|h[Strong Iron Lockbox]|h"}
    local oldAuto=A.db.autoInvite
    A.db.autoInvite=false
    hear("Please open my Strong Iron Lockbox in SW",who)
    local q=A.bar.queue
    eq(q.txt,"Hide Jobs (1)","row count when visible")
    click(q)
    eq(q.txt,"Show Jobs (1)","row count when collapsed")
    eq(card(who),nil,"collapsed board hides cards")
    click(q)
    local inv=card(who).inv
    local send=C_PartyInfo.InviteUnit
    C_PartyInfo.InviteUnit=function() return false end
    click(inv)
    eq(inv.txt,"Invite","client rejection leaves button available")
    C_PartyInfo.InviteUnit=send
    local sends=#invites
    click(inv)
    eq(inv.txt,"Invited","invited immediately")
    eq(inv.enabled,false,"repeat clicks disabled")
    advance(29);clock();click(inv)
    eq(#invites,sends+1,"guarded at 29 seconds")
    eq(inv.txt,"Invited","pending at 29 seconds")
    advance(1);clock()
    eq(inv.txt,"Invite","manual invite available at 30 seconds")
    eq(inv.enabled,true,"button ready at cooldown end")
    click(inv)
    eq(#invites,sends+2,"explicit re-invite even with auto-retries off")
    local oldCount,oldGrouped=GetNumSubgroupMembers,IsInGroup
    units.party1={"Bob","Smith",42}
    GetNumSubgroupMembers=function() return 1 end
    IsInGroup=function() return true end
    fire("GROUP_ROSTER_UPDATE")
    eq(inv.txt,"In Party","joined")
    eq(inv.enabled,false,"in-party invite disabled")
    click(inv);eq(#invites,sends+2,"no duplicate party invite")
    GetNumSubgroupMembers,IsInGroup=oldCount,oldGrouped
    units.party1=nil
    fire("GROUP_ROSTER_UPDATE")
    eq(inv.txt,"Invite","party exit restores button")
    local before=#A.db.jobs
    trade("Bob","Smith");pick(first);finish(false)
    local job=A.lastReceipt
    eq(r:IsShown(),true,"first receipt appears")
    eq(r.title.txt:find(who,1,true)~=nil,true,"full name displayed")
    eq(r.customer.txt,"Level 42   ·   Stormwind City","level and transaction location")
    eq(r.stamp.txt,date("%b %d, %Y   %I:%M %p",time()):gsub("   0","   "),"date and time")
    eq(r.total.txt,"1 box   ·   1 trade","singular tally")
    eq(r.ad:IsShown(),false,"Trade ask has no ad button")
    eq(job.adResponse,false,"Trade ask is explicitly false")
    eq(A.history.attribute(job,true),nil,"no back door to mark Trade")
    checkRow(1,first[1],125,1)
    eq(r.rows[2].box:IsShown(),false,"no stale extra rows")
    click(r.close)
    eq(r:IsShown(),false,"close hides")
    advance(299);trade("Bob","Smith");pick();finish(true)
    eq(r.job,job,"second receipt, same job")
    eq(r.total.txt,"2 boxes   ·   2 trades","second trade adds its box")
    checkRow(1,first[1],125,1)
    checkRow(2,"Steel Lockbox",175,1)
    click(r.thank)
    eq(r:IsShown(),false,"thank hides")
    advance(300);trade("Bob","Smith");pick();pay(20000);finish(false)
    eq(#A.db.jobs,before+1,"three trades over 599 seconds share one rolling visit")
    eq(r:IsShown(),true,"new box reopens after thanking")
    eq(r.job,job,"third receipt, same job")
    eq(r.stamp.txt,date("%b %d, %Y   %I:%M %p",time()):gsub("   0","   "),"latest trade time")
    local dispatch=C_ChatInfo.SendChatMessage
    C_ChatInfo.SendChatMessage=function() return false end
    click(r.thank)
    eq(r:IsShown(),true,"receipt stays open when thank-you fails")
    C_ChatInfo.SendChatMessage=dispatch
    eq(r.total.txt,"3 boxes   ·   3 trades","three boxes recorded")
    eq(r.tip.txt,"Tip  2g","one cumulative tip")
    eq(r.thank.enabled,true,"tip increase enables paid thanks")
    eq(r.ad:IsShown(),false,"Trade attribution survives queue removal")
    checkRow(1,first[1],125,1)
    checkRow(2,"Steel Lockbox",175,2)
    eq(r.rows[3].box:IsShown(),false,"duplicate boxes grouped")
    layout()
    click(r.close)
    A.init(A.db)
    click(A.bar.last)
    eq(r.job.id,job.id,"last receipt after reload")
    eq(r.ad:IsShown(),false,"Trade attribution survives reload")
    checkRow(2,"Steel Lockbox",175,2)
    click(r.close)
    advance(301);trade("Bob","Smith");pick();finish(true)
    eq(#A.db.jobs,before+2,"new visit outside five minutes")
    eq(r.ad:IsShown(),true,"new walk-up can be attributed")
    eq(r.total.txt,"1 box   ·   1 trade","fresh counts for return visit")
    click(r.ad)
    eq(r.job.adResponse,true,"one click marks response")
    eq(WootyLockpickingAdPicker,nil,"no separate picker")
    A.showSummary(job)
    eq(r.adChoices,nil,"no stale ad choices on Trade job")
    click(r.close)
    SlashCmdList.WOOTYLOCKPICKING("last")
    eq(r.job.id,A.lastReceipt.id,"reviewing older job keeps latest receipt")
    local many={id=900,name=who,boxes=8,level=42,tip=0,zone="Stormwind City",trades={},last=time()}
    for i=1,8 do many.trades[i]={box={id=A.catalog[i][1]}} end
    A.showSummary(many)
    layout()
    eq(r.next:IsShown() and r.next.enabled,true,"many distinct types have paging")
    click(r.next)
    checkRow(1,A.catalog[7][3],A.catalog[7][2],1)
    eq(r.rows[3].box:IsShown(),false,"second page removes stale rows")
    click(r.prev)
    checkRow(1,A.catalog[1][3],A.catalog[1][2],1)
    click(r.close)
    -- Follow a real whisper through the shop, trade events and receipt.
    local ad=A.history.ad("General","ad","Opening lockboxes in town")
    fire("CHAT_MSG_WHISPER","I got 5","Ash Moss")
    local entry=card("Ash Moss")
    eq(entry.ask:IsShown(),true,"unknown type has Ask boxes")
    eq(entry.original.txt,"I got 5","customer's actual wording")
    eq(entry.info.txt:find("5 boxes · Type unknown",1,true)~=nil,true,"estimate visible on card")
    A.history.ad("SAY","yell","By the bank")
    trade("Ash","Moss");pick();pay(1300);finish(false)
    eq(r.job.name,"Ash Moss","whisper reached receipt")
    eq(r.job.adID,ad.id,"later ad in the same second ignored")
    eq(r.job.boxes,1,"one real box regardless of estimate")
    eq(r.job.tip,1300,"paid tip")
    eq(r.job.adID,ad.id,"automatically credited on receipt")
    layout()
    click(r.close)
    advance(301)
    A.db.autoInvite=oldAuto
end
