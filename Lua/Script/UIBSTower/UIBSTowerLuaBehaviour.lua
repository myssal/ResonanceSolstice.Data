local View = require("UIBSTower/UIBSTowerView")
local Session = require("UIBSTower/Session")
local session

local function close()
  if session then
    session:close()
    session = nil
  end
end

return {
  {
    deserialize = function(params)
      close()
      if type(params) ~= "table" then
        params = params and params ~= "" and Json.decode(params) or {}
      end
      session = Session.new(View.self, params)
      session:syncForeground()
    end,
    serialize = function()
      return Json.encode(session and session.params or {})
    end,
    perupdate = function()
      if session then
        session:update()
      end
    end,
    enable = function()
      if session then
        session:syncForeground(true)
      end
    end,
    disenable = function()
      if session then
        session:syncForeground(false)
      end
    end,
    ondestroy = close
  },
  View,
  {}
}
