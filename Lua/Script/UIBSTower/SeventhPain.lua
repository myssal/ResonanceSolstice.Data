local Train = require("UIBSTower/LateTrain")
local Pain = {}

function Pain.draw(ui, beat, text)
  Train.flashText(ui, beat, text)
end

return Pain
