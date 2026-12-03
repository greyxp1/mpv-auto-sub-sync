local mp = require "mp"
local utils = require "mp.utils"
local active
local formats = {srt = "srt", ass = "ass", ssa = "ssa"}
local codecs = {subrip = "srt", ass = "ass", ssa = "ass"}

local function stop()
  if not active then return end
  if active.command then mp.abort_async_command(active.command) end
  -- The standalone ffsubsync can leave its unpacked libraries behind on cancellation.
  mp.command_native({name = "subprocess", playback_only = false, args = {"rm", "-rf", "--", active.dir}})
  active = nil
end

local function selected_subtitle(tracks, secondary)
  local best, ext
  for _, t in ipairs(tracks) do
    if t.type == "sub" and t.id ~= secondary and (not best or t.selected) then
      local format
      if t.external then
        local suffix = (t["external-filename"] or ""):match("%.([^./]+)$")
        format = suffix and formats[suffix:lower()]
      elseif t["ff-index"] then
        format = codecs[t.codec]
      end
      if format then
        if t.selected then return t, format end
        best, ext = t, format
      end
    end
  end
  return best, ext
end

local function selected_audio(tracks, media)
  local previous, index
  for _, t in ipairs(tracks) do
    if t.type == "audio" then
      -- Each external demuxer starts its own set of audio stream indices.
      if not previous or t["external-filename"] ~= previous["external-filename"] or
          (t["ff-index"] or math.huge) <= (previous["ff-index"] or -1) then
        index = 0
      else
        index = index + 1
      end
      if t.selected then
        return t["external-filename"] or media, "0:a:" .. index
      end
      previous = t
    end
  end
end

local function sync()
  stop()
  local media = mp.get_property("path")
  if not media or media:match("^%a[%w+.-]*://") then return end
  local sid = mp.get_property("sid")
  local aid = mp.get_property("aid")
  local secondary = mp.get_property_native("secondary-sid")
  local tracks = mp.get_property_native("track-list") or {}
  local sub, ext = selected_subtitle(tracks, secondary)
  if not sub then return end
  local reference, audio = selected_audio(tracks, media)
  if not audio or reference:match("^%a[%w+.-]*://") then return end

  local tmp = mp.command_native({name = "subprocess", capture_stdout = true, playback_only = false,
    args = {"mktemp", "-d", "-t", "mpv-auto-sub-sync-XXXXXXXXXX"}})
  if not tmp or tmp.status ~= 0 then
    mp.msg.warn("Could not create subtitle synchronization directory")
    return
  end
  local dir = tmp.stdout:gsub("\n$", "")
  local output = dir .. "/synced." .. ext
  local job = {dir = dir}
  active = job

  local function run(args, quiet, warning, done)
    job.command = mp.command_native_async({name = "subprocess", args = args,
      capture_stdout = quiet, capture_stderr = quiet, capture_size = 0}, function(ok, result)
      if active ~= job then return end
      job.command = nil
      if not ok or not result or result.status ~= 0 then
        mp.msg.warn(warning)
        stop()
      elseif media ~= mp.get_property("path") or aid ~= mp.get_property("aid") or
          sid ~= mp.get_property("sid") or secondary ~= mp.get_property_native("secondary-sid") then
        stop()
      else
        done()
      end
    end)
  end

  local cwd = mp.get_property("working-directory")
  reference = utils.join_path(cwd, reference)
  local subtitle = sub["external-filename"]
  if subtitle then subtitle = utils.join_path(cwd, subtitle) end
  local function align()
    run({"env", "TMPDIR=" .. dir, "ffsubsync", reference, "-i", subtitle, "-o", output, "--reference-stream", audio},
      true, "Automatic subtitle synchronization failed", function()
        if job.source then os.remove(job.source) end
        if not sub.selected then
          local current = selected_subtitle(mp.get_property_native("track-list") or {}, secondary)
          if not current or current.id ~= sub.id then stop(); return end
        end
        if mp.commandv("sub-add", output, "select", "auto-synced") then
          mp.set_property_number("sub-delay", 0)
          mp.osd_message("Subtitles synchronized")
        else
          stop()
        end
      end)
  end

  if subtitle and subtitle:sub(-#ext) == ext then align(); return end
  job.source = dir .. "/source." .. ext
  local args = subtitle and {"ln", "-s", "--", subtitle, job.source}
    or {"ffmpeg", "-v", "error", "-i", utils.join_path(cwd, media), "-map", "0:" .. sub["ff-index"], "-c:s", "copy", job.source}
  subtitle = job.source
  run(args, false, "Could not extract subtitle for automatic synchronization", align)
end

mp.register_event("end-file", stop)
mp.register_event("shutdown", stop)
mp.register_event("file-loaded", sync)
