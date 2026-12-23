local Camera = {}
local tracks = {
  mabelCGEncounter = {
    {
      0,
      944,
      -17,
      15
    },
    {
      470,
      950,
      -16,
      12
    },
    {
      1690,
      987,
      -4,
      -3
    },
    {
      2740,
      1000,
      0,
      0
    }
  },
  mabelCGFive = {
    {
      0,
      950,
      16,
      12
    },
    {
      665,
      986,
      3,
      -6
    },
    {
      920,
      981,
      1,
      3
    },
    {
      1520,
      1000,
      0,
      0
    }
  },
  mabelCGTen = {
    {
      0,
      956,
      -10,
      13
    },
    {
      540,
      964,
      -6,
      8
    },
    {
      1280,
      990,
      3,
      -4
    },
    {
      1880,
      1000,
      0,
      0
    }
  },
  BSCG04 = {
    {
      0,
      949,
      21,
      -11
    },
    {
      770,
      958,
      15,
      -8
    },
    {
      2310,
      987,
      -4,
      5
    },
    {
      3860,
      1000,
      0,
      0
    }
  },
  mabelCGTwentyTwo = {
    {
      0,
      972,
      1,
      -9
    },
    {
      1500,
      981,
      -1,
      8
    },
    {
      3370,
      978,
      -2,
      -8
    },
    {
      5130,
      988,
      1,
      5
    },
    {
      7100,
      1000,
      0,
      0
    }
  },
  mabelCGTwentyThree = {
    {
      0,
      944,
      -22,
      12
    },
    {
      820,
      951,
      20,
      -13
    },
    {
      1770,
      956,
      -17,
      15
    },
    {
      2950,
      966,
      14,
      -8
    },
    {
      4190,
      977,
      -9,
      7
    },
    {
      5160,
      989,
      4,
      -3
    },
    {
      6030,
      1000,
      0,
      0
    }
  },
  mabelCGTwentyFive = {
    {
      0,
      940,
      0,
      23
    },
    {
      470,
      989,
      -3,
      -5
    },
    {
      715,
      980,
      2,
      6
    },
    {
      1300,
      1000,
      0,
      0
    }
  },
  wineFlash = {
    {
      0,
      940,
      -23,
      10
    },
    {
      62,
      952,
      19,
      -16
    },
    {
      127,
      966,
      -11,
      6
    },
    {
      201,
      976,
      6,
      -4
    },
    {
      272,
      988,
      -2,
      1
    },
    {
      333,
      1000,
      0,
      0
    }
  },
  mabelCGInvite = {
    {
      0,
      945,
      -19,
      5
    },
    {
      560,
      958,
      -15,
      1
    },
    {
      1370,
      989,
      4,
      -4
    },
    {
      2220,
      1000,
      0,
      0
    }
  },
  mabelCGTruth = {
    {
      0,
      952,
      0,
      -16
    },
    {
      1250,
      959,
      0,
      -14
    },
    {
      3810,
      1000,
      0,
      0
    }
  },
  mabelCGNight = {
    {
      0,
      959,
      -9,
      14
    },
    {
      1710,
      986,
      4,
      -3
    },
    {
      3170,
      1000,
      0,
      0
    }
  },
  mystery = {
    {
      0,
      936,
      0,
      25
    },
    {
      620,
      948,
      0,
      19
    },
    {
      2070,
      991,
      0,
      -3
    },
    {
      3000,
      1000,
      0,
      0
    }
  },
  calm = {
    {
      0,
      976,
      1,
      9
    },
    {
      770,
      980,
      -2,
      -6
    },
    {
      2090,
      986,
      1,
      5
    },
    {
      4200,
      1000,
      0,
      0
    }
  },
  farewell = {
    {
      0,
      1000,
      0,
      0
    },
    {
      860,
      1000,
      0,
      0
    },
    {
      3310,
      979,
      0,
      -8
    },
    {
      5920,
      957,
      0,
      -11
    },
    {
      7960,
      947,
      0,
      -6
    }
  },
  hoodCall = {
    {
      0,
      935,
      16,
      20
    },
    {
      96,
      976,
      -8,
      -11
    },
    {
      187,
      966,
      6,
      9
    },
    {
      300,
      984,
      -3,
      -5
    },
    {
      477,
      991,
      1,
      3
    },
    {
      816,
      1000,
      0,
      0
    }
  }
}
local beats = {
  mabelCGEncounter = {line9 = "check"},
  mabelCGFive = {line4 = "shock"},
  BSCG04 = {line4 = "tilt"},
  mabelCGTwentyTwo = {line6 = "check"},
  mabelCGTwentyThree = {line4 = "sway"},
  mabelCGTwentyFive = {
    line13 = "gasp",
    line17 = "catchBreath"
  }
}
local reactions = {
  check = {
    {
      0,
      1000,
      0,
      0
    },
    {
      115,
      986,
      4,
      5
    },
    {
      242,
      993,
      -2,
      -2
    },
    {
      470,
      1000,
      0,
      0
    }
  },
  shock = {
    {
      0,
      1000,
      0,
      0
    },
    {
      65,
      975,
      -10,
      6
    },
    {
      125,
      982,
      7,
      -4
    },
    {
      191,
      988,
      -4,
      2
    },
    {
      256,
      994,
      2,
      -1
    },
    {
      330,
      1000,
      0,
      0
    }
  },
  tilt = {
    {
      0,
      1000,
      0,
      0
    },
    {
      465,
      982,
      7,
      4
    },
    {
      1230,
      1000,
      0,
      0
    }
  },
  sway = {
    {
      0,
      1000,
      0,
      0
    },
    {
      194,
      974,
      11,
      -4
    },
    {
      438,
      978,
      -10,
      4
    },
    {
      762,
      986,
      5,
      -3
    },
    {
      1220,
      1000,
      0,
      0
    }
  },
  gasp = {
    {
      0,
      1000,
      0,
      0
    },
    {
      102,
      974,
      -1,
      12
    },
    {
      214,
      986,
      1,
      -6
    },
    {
      358,
      980,
      0,
      9
    },
    {
      518,
      991,
      0,
      -3
    },
    {
      816,
      1000,
      0,
      0
    }
  },
  catchBreath = {
    {
      0,
      1000,
      0,
      0
    },
    {
      144,
      980,
      1,
      9
    },
    {
      292,
      990,
      0,
      -4
    },
    {
      624,
      1000,
      0,
      0
    }
  }
}

local function prepareCamera(collection)
  for _, rows in pairs(collection) do
    for i = 2, #rows - 1 do
      local a, b, c = rows[i - 1], rows[i], rows[i + 1]
      local l, r = b[1] - a[1], c[1] - b[1]
      local d = {0}
      for j = 2, 4 do
        local u, v = (b[j] - a[j]) / l, (c[j] - b[j]) / r
        d[j] = 0 < u * v and 2 * u * v / (u + v) or 0
      end
      local limit = 1
      for _, v in ipairs({
        -l / 3,
        r / 3
      }) do
        for j = 3, 4 do
          for side = -2, 2, 4 do
            local delta = v * (d[2] + side * d[j])
            if 0 < delta then
              limit = math.min(limit, (1000 - b[2] - side * b[j]) / delta)
            end
          end
        end
      end
      for j = 2, 4 do
        d[j] = d[j] * limit
      end
      b.velocity = d
    end
  end
end

prepareCamera(tracks)
prepareCamera(reactions)

local function coordinate(a, b, j, u, v, t, k)
  return (a[j] + (b[j] - a[j]) * t + k * (v * (a.velocity and a.velocity[j] or 0) - u * (b.velocity and b.velocity[j] or 0))) / 1000
end

local function pose(track, ms)
  local i = 2
  while track[i] and ms >= track[i][1] do
    i = i + 1
  end
  local a, b = track[i - 1], track[i]
  if not b then
    return a[2] / 1000, a[3] / 1000, a[4] / 1000, true
  end
  local span = b[1] - a[1]
  local u = math.max(0, (ms - a[1]) / span)
  local v, t, k = 1 - u, u * u * (3 - 2 * u), u * (1 - u) * span
  return coordinate(a, b, 2, u, v, t, k), coordinate(a, b, 3, u, v, t, k), coordinate(a, b, 4, u, v, t, k), false
end

function Camera.pose(key, ms)
  if not tracks[key] then
    return 1, 0, 0, true
  end
  return pose(tracks[key], ms)
end

function Camera.line(take, session, now)
  local id = session.opening and session.opening.textId
  if not id or take.line == id then
    return
  end
  local cue = take.line and beats[take.key] and beats[take.key][id]
  take.line = id
  if not cue then
    return
  end
  take.reaction, take.at = reactions[cue], now
  if cue == "shock" or cue == "gasp" then
    session.sound:play("fxMabelFilmLow", cue == "shock" and 0.31 or 0.24)
  end
end

function Camera.take(take, now)
  local s, x, y, done = Camera.pose(take.key, now - take.start)
  if not take.reaction then
    return s, x, y, done
  end
  local r, dx, dy, over = pose(take.reaction, now - take.at)
  if over then
    take.reaction = nil
  end
  return s * r, x + s * dx, y + s * dy, done and over
end

local Color = CS.UnityEngine.Color
local rim = Color(0.38823529411764707, 0.3411764705882353, 0.4588235294117647, 1)
local lining = Color(0.0784313725490196, 0.0784313725490196, 0.15294117647058825, 1)

local function surround(screen, id, x, y, w, h, t, color)
  screen:box(id .. "Top", x - t, y - t, w + 2 * t, t, color)
  screen:box(id .. "Bottom", x - t, y + h, w + 2 * t, t, color)
  screen:box(id .. "Left", x - t, y, t, h, color)
  screen:box(id .. "Right", x + w, y, t, h, color)
end

function Camera.bounds(screen, entry)
  local l = screen.layout
  local limit = math.min(1840, l.width - 2 * screen.data.config.interface.layout.edgeInset)
  local h = math.min(l.storySide, limit * entry.h / entry.w)
  return h * entry.w / entry.h, h
end

function Camera.frame(screen, entry, scale, dx, dy, alpha)
  local l = screen.layout
  local w, h = Camera.bounds(screen, entry)
  local x = l.width / 2 + w * (dx - scale / 2)
  local y = l.boardTop + h * ((1 - scale) / 2 + dy)
  w, h = w * scale, h * scale
  local pad = 7 * scale
  local edge = math.max(scale, 1 / l.scale)
  surround(screen, "CGRim", x - pad, y - pad, w + 2 * pad, h + 2 * pad, edge, alpha == 1 and rim or Color(0.38823529411764707, 0.3411764705882353, 0.4588235294117647, alpha))
  surround(screen, "CGLining", x, y, w, h, pad, alpha == 1 and lining or Color(0.0784313725490196, 0.0784313725490196, 0.15294117647058825, alpha))
  return x, y, w, h
end

function Camera.easeOut(u)
  u = math.max(0, u)
  if 1 <= u then
    return 1
  end
  if u == 0 then
    return 0
  end
  local t = math.sqrt(u)
  for i = 1, 4 do
    t = t - (t * t * (1.74 - 0.74 * t) - u) / (t * (3.48 - 2.22 * t))
  end
  return t * t * (3 - 2 * t)
end

function Camera.opacity(key, ms)
  if key == "wineFlash" then
    return 1
  end
  return Camera.easeOut(ms / 700)
end

local impacts = {
  meteor = {
    310,
    -5,
    10
  },
  wine = {
    280,
    8,
    5
  },
  court = {
    360,
    -7,
    10
  }
}

function Camera.impact(session)
  if not session or session.menu then
    return
  end
  local turn = session.playback
  if turn and (not session.params or not session.params.reducedMotion) then
    local score = turn.score
    local hits = {}
    
    local function add(at, damage, blocked, incoming)
      if at and not blocked and type(damage) == "number" and 0 < damage then
        hits[#hits + 1] = {
          at,
          incoming and -1 or 1
        }
      end
    end
    
    for _, beat in ipairs(score.contacts or {}) do
      add(beat.at, beat.foe, beat.blocked, false)
      add(beat.at, beat.hero, beat.blocked, true)
    end
    if not score.evadeSuccess then
      for _, reply in ipairs(score.replies or {}) do
        for _, beat in ipairs(reply.contacts or {}) do
          add(beat.at, beat.damage, beat.blocked, true)
        end
      end
    end
    if 0 < #hits then
      do
        local strength = session.data.config.strikeFx.recoilPx
        return function()
          if session.playback ~= turn then
            return 0, 0
          end
          local age, side = 165, 0
          for _, hit in ipairs(hits) do
            local dt = turn.age - hit[1]
            if 0 <= dt and age > dt then
              age, side = dt, hit[2]
            end
          end
          if side == 0 then
            return 0, 0
          end
          local a = strength * (side < 0 and 0.55 or 0.32) * (1 - age / 165) ^ 2
          return side * a * math.cos(age * 0.102), a * 0.65 * math.sin(age * 0.15)
        end
      end
    end
  end
  local cut, beat = session.fifthCut, session.storyBeat
  local clock, kind, hit, side
  if cut then
    clock, kind, hit = cut, "meteor", session.data.config.cinematics.mabelFive.hitAtMs
  elseif beat and beat.id == "hood" and not session.world:floor().hoodCutin then
    local lead = require("BSTower/Data").endContacts().hood.lead
    return function()
      local land = beat.age >= lead[2].at
      local age = beat.age - lead[land and 2 or 1].at
      local span = land and 130 or 220
      if age < 0 or age >= span then
        return 0, 0
      end
      local decay = (1 - age / span) ^ 2
      return math.floor((land and 2 or 6) * decay * math.sin(age * 0.1 + 0.8) + 0.5), math.floor((land and 4 or -10) * decay * math.cos(age * 0.083) + 0.5)
    end
  elseif beat and beat.id == "wineStrike" and beat.hitAt then
    clock, kind, hit = beat, "wine", beat.hitAt
    side = session.world:floor().wineStory.seat % 8 < 4 and -1 or 1
  elseif beat and beat.id == "burst" and beat.burstClip then
    clock, kind, hit = beat, "court", beat.burstClip.burst
  else
    return
  end
  local profile = impacts[kind]
  return function()
    local age = clock.age - hit
    if age < 0 or age >= profile[1] then
      return 0, 0
    end
    local recoil = math.max(0, age - 24)
    local fall = (1 - recoil / (profile[1] - 24)) ^ 1.65
    return math.floor((side or 1) * profile[2] * fall * math.cos(recoil * 0.078) + 0.5), math.floor(profile[3] * fall * math.cos(recoil * 0.069) + 0.5)
  end
end

return Camera
