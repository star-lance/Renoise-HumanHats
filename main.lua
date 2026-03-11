-- Human Hats for Renoise
-- Humanizes hihat tracks with per-step velocity patterns and delay randomization.

math.randomseed(os.time())

-- ============================================================
-- STATE
-- ============================================================

local NUM_STEPS = 8
-- Velocity values on Renoise's internal 0-128 scale (128 = max volume)
local velocity_values = {100, 50, 75, 50, 95, 50, 75, 50}
local deviance_values = {5,   5,  5,  5,  5,  5,  5,  5}
local delay_variance  = 8  -- max random delay ticks (0-255)

local dialog = nil
local vb = nil


-- ============================================================
-- CORE LOGIC
-- ============================================================

local function apply_humanization()
  local song = renoise.song()

  local sel = song.selection_in_pattern
  if not sel then
    renoise.app():show_warning(
      "Nothing selected.\nSelect some notes in the pattern editor first, then apply."
    )
    return
  end

  local pattern = song.selected_pattern
  local step_index = 1

  for track_idx = sel.start_track, sel.end_track do
    local track = pattern:track(track_idx)

    for line_idx = sel.start_line, sel.end_line do
      local line = track:line(line_idx)

      for col_idx = 1, renoise.song().tracks[track_idx].visible_note_columns do
        local note_col = line:note_column(col_idx)

        if note_col.note_value < 120 then
          -- Velocity
          local target = velocity_values[step_index]
          local dev    = deviance_values[step_index]
          local vel    = target
          if dev > 0 then
            vel = target + math.random(-dev, dev)
          end
          note_col.volume_value = math.max(0, math.min(128, vel))

          -- Delay
          if delay_variance > 0 then
            note_col.delay_value = math.random(0, delay_variance)
          else
            note_col.delay_value = 0
          end

          step_index = (step_index % NUM_STEPS) + 1
        end
      end
    end
  end

  renoise.app():show_status("Human Hats: humanization applied.")
end


-- ============================================================
-- GUI
-- ============================================================

local function show_dialog()
  if dialog and dialog.visible then
    return
  end

  vb = renoise.ViewBuilder()

  local vboxes = {}
  local dboxes = {}

  local header_row = vb:row{ spacing = 4 }
  local vel_row    = vb:row{ spacing = 4 }
  local dev_row    = vb:row{ spacing = 4 }

  header_row:add_child(vb:text{ text = "",    width = 35 })
  vel_row:add_child   (vb:text{ text = "Vel", width = 35 })
  dev_row:add_child   (vb:text{ text = "±",   width = 35 })

  for i = 1, NUM_STEPS do
    local idx = i

    local vel_box = vb:valuebox{
      min = 0, max = 128,
      value = velocity_values[idx],
      width = 56, height = 22,
      notifier = function(val) velocity_values[idx] = val end
    }

    local dev_box = vb:valuebox{
      min = 0, max = 64,
      value = deviance_values[idx],
      width = 56, height = 22,
      notifier = function(val) deviance_values[idx] = val end
    }

    vboxes[i] = vel_box
    dboxes[i] = dev_box

    header_row:add_child(vb:text{ text = "S"..i, align = "center", width = 56 })
    vel_row:add_child(vel_box)
    dev_row:add_child(dev_box)
  end

  local function load_preset(vel, dev)
    for i = 1, NUM_STEPS do
      velocity_values[i] = vel[i]
      deviance_values[i] = dev[i]
      vboxes[i].value = vel[i]
      dboxes[i].value = dev[i]
    end
  end

  -- Velocity on Renoise's internal 0-128 scale (128 = max)
  -- { label, velocity_table, deviance_table }
  local presets = {
    { "Downbeat",   {110, 45,  65, 45, 100, 45,  65, 45},  {5,  8,  6,  8,  5,  8,  6,  8}  },
    { "4-on-floor", {110, 50, 110, 50, 110, 50, 110, 50},  {4,  8,  4,  8,  4,  8,  4,  8}  },
    { "Ghosted",    { 75, 30,  45, 30,  70, 30,  45, 30},  {8,  10, 8,  10, 8,  10, 8,  10} },
    { "Flat",       { 80, 80,  80, 80,  80, 80,  80, 80},  {0,  0,  0,  0,  0,  0,  0,  0}  },
    { "Humanized",  { 90, 60,  75, 55,  85, 60,  75, 55},  {15, 12, 12, 12, 15, 12, 12, 12} },
    { "Swing",      {110, 42,  80, 42, 105, 42,  80, 42},  {6,  12, 8,  12, 6,  12, 8,  12} },
    { "Trap",       {115, 35,  50, 75, 100, 35,  60, 85},  {8,  15, 18, 20, 8,  15, 18, 20} },
    { "Jazz",       { 85, 50,  70, 45,  80, 50,  70, 45},  {18, 15, 15, 15, 18, 15, 15, 15} },
    { "Rock",       {110, 55,  75, 55, 105, 55,  75, 55},  {5,  7,  6,  7,  5,  7,  6,  7}  },
    { "Loose",      {100, 65,  80, 60,  95, 65,  80, 60},  {25, 20, 22, 20, 25, 20, 22, 20} },
  }

  local presets_row1 = vb:row{ spacing = 4 }
  local presets_row2 = vb:row{ spacing = 4 }

  for i, preset in ipairs(presets) do
    local btn = vb:button{
      text = preset[1],
      width = 72,
      pressed = function() load_preset(preset[2], preset[3]) end
    }
    if i <= 5 then presets_row1:add_child(btn)
    else           presets_row2:add_child(btn) end
  end

  local delay_box = vb:valuebox{
    min = 0, max = 255,
    value = delay_variance,
    width = 56, height = 22,
    notifier = function(val) delay_variance = val end
  }

  local content = vb:column{
    margin = 12,
    spacing = 10,

    vb:text{ text = "Human Hats", font = "bold" },
    vb:text{ text = "Vel: 0–128 (128 = max). Steps skip empty rows." },

    header_row,
    vel_row,
    dev_row,

    vb:row{
      spacing = 8,
      vb:text{ text = "Delay ±", width = 55 },
      delay_box,
      vb:text{ text = "(0–255 ticks)" },
    },

    vb:space{ height = 4 },

    vb:text{ text = "Presets:" },
    presets_row1,
    presets_row2,

    vb:space{ height = 4 },

    vb:button{
      text = "Apply to Selection",
      height = 28,
      pressed = apply_humanization
    }
  }

  dialog = renoise.app():show_custom_dialog("Human Hats", content)
end


-- ============================================================
-- REGISTER WITH RENOISE
-- ============================================================

renoise.tool():add_menu_entry{
  name = "Pattern Editor:Tools:Human Hats...",
  invoke = show_dialog
}

renoise.tool():add_menu_entry{
  name = "Main Menu:Tools:Human Hats...",
  invoke = show_dialog
}

renoise.tool():add_keybinding{
  name = "Pattern Editor:Tools:Open Human Hats",
  invoke = show_dialog
}
