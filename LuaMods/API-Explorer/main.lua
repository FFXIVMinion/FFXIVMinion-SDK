-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local app = App.Create(MainPanel.Create())
-- The running app, so a console or agent can read what the panel shows.
ApiExplorer = app
-- The verification run and its mode on the MinionCore panel. Its files
-- (framework/Verify*.lua) are left out of the customer copy, so both are optional.
if Verify and VerifyMode then
    app.verify = Verify.Create(app)
    app.verifyMode = VerifyMode.Create(app.verify)
end

function OnLoad()
    app:OnLoad()
    if app.verifyMode then
        app.verifyMode:Register()
    end
end

function OnUpdate()
    app:OnUpdate()
end

function OnRender()
    app:OnRender()
end

function OnUnload()
    app:OnUnload()
end
end
