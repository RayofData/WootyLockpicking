return function(A,eq,click,find,objects)
    local panel=WootyLockpickingOptions
    eq(panel:GetWidth()>=784,true,"wider settings window")
    eq(panel:GetHeight()>=624,true,"taller settings window")
    A.showBar(true)
    click("Hide bar")
    eq(A.bar:IsShown(),false,"hide button hides bar")
    click("Show bar")
    eq(A.bar:IsShown(),true,"show button restores bar")
    A.bar.gear.scripts.OnClick(A.bar.gear,"RightButton")
    eq(find("Show bar").parent:IsShown(),true,"right click updates label")
    SlashCmdList.WOOTYLOCKPICKING("bar")
    eq(find("Hide bar").parent:IsShown(),true,"slash command updates label")
    local old=A.db.pos
    A.db.lockBar=true
    click("Move popup")
    local demo=WootyLockpickingRequestPreview
    eq(demo:IsShown(),true,"draggable preview")
    demo.scripts.OnDragStart()
    demo:SetPoint("TOPLEFT",UIParent,"TOPLEFT",17,-66)
    demo.scripts.OnDragStop()
    eq(A.db.popupPos[3],17,"saved popup x")
    eq(A.db.popupPos[4],-66,"saved popup y")
    eq(A.db.pos,old,"popup independent of bar lock and position")
    A.requestToast({name="Test",key="dummy"})
    eq(demo:IsShown(),false,"incoming request replaces preview")
    local live=WootyLockpickingRequest
    eq(live.point[4],17,"live popup uses preview anchor")
    live.scripts.OnDragStart()
    live:SetPoint("CENTER",UIParent,"CENTER",67,99)
    live.scripts.OnDragStop()
    eq(A.db.popupPos[4],99,"live popup drag persists")
    click("Reset popup")
    eq(A.db.popupPos,nil,"popup reset clears custom anchor")
    eq(live.point[5],-92,"live reset applies immediately")
    live:Hide()
    A.db.lockBar=false
    eq(A.setBoxDebug,nil,"diagnostic commands removed")
    A.Options.Toggle("stats")
    eq(#A.quickExports,7,"exactly seven reports")
    local visited=0
    for _,tab in ipairs({{"Business","business"},{"Market","market"},{"My Boxes","boxes"},{"Pickpocketing","pockets"}}) do
        local selected
        for _,b in ipairs(objects) do
            if b.kind=="Button" and b.txt==tab[1] then
                b.scripts.OnClick(b)
                eq(table.concat(b.fill,","),table.concat(A.UI.COLOR.selected,","),"same gold fill on "..tab[1])
                selected=true break
            end
        end
        eq(selected,true,"stats tab "..tab[1])
        for _,view in ipairs(A.quickExports) do
            local visible=view[3]==tab[2]
            eq(find(view[2]).parent:IsShown(),visible,"contextual report "..view[2])
            if visible then
                click(view[2])
                local output=WootyLockpickingExport
                eq(output.box.multi,true,"multiline CSV")
                eq(output:GetHeight()>=380,true,"large CSV copy dialog")
                eq(output.body:match("^[^\r\n]+"),A.exportHeaders[view[1]],"header "..view[1])
                output:Hide()
                visited=visited+1
            end
        end
    end
    eq(visited,7,"every export belongs to one tab")
    A.Options.Toggle("targeting")
    click("Recognize whispers after my ads")
    eq(A.db.adReplies,false,"reply checkbox off")
    click("Recognize whispers after my ads")
    eq(A.db.adReplies,true,"reply checkbox on")
    local ordinary=A.db.autoInvite
    click("Automatically invite local ad replies")
    eq(A.db.adReplyInvite,false,"ad invites disabled independently")
    eq(A.db.autoInvite,ordinary,"ordinary invites unchanged")
    click("Automatically invite local ad replies")
    local function control(label,kind)
        for _,l in ipairs(objects) do
            if l.kind=="FontString" and l.txt==label then
                for _,w in ipairs(objects) do
                    if w.kind==kind and w.parent==l.parent then return w end
                end
            end
        end
        error("Missing control for "..label)
    end
    for k,label in pairs({adReplyExtra="Extra reply phrases",adReplyIgnore="Ignore in ad replies",
        inviteKeywords="Auto-invite keywords"}) do
        local edit=control(label,"EditBox")
        edit:SetText("a phrase, another phrase")
        edit.scripts.OnEnterPressed(edit)
        eq(A.db[k],"a phrase, another phrase","reply phrase field "..k)
        edit:SetText("")
        edit.scripts.OnEnterPressed(edit)
        eq(A.db[k],"","clear field "..k)
    end
    A.Options.Toggle("general")
end
