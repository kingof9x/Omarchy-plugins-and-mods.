-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- Hide bar during screensaver (Omarchy 4.5 workaround)
o.launch_on_start(os.getenv("HOME") .. "/.local/bin/screensaver-hide-bar")

-- Hide bar during screensaver (Omarchy 4.5 workaround)
o.launch_on_start(os.getenv("HOME") .. "/.local/bin/screensaver-hide-bar")

-- Keyboard backlight: match screen brightness again after suspend/hibernate
-- (Pixelbook Go; the Chromebook EC turns the backlight off across sleep).
-- See hardware/pixelbook-go/keyboard-backlight/.
o.launch_on_start(os.getenv("HOME") .. "/.local/bin/kbd-backlight-resume-watch")
