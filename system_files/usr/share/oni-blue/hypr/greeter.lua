-- Oni Blue: the login screen's Hyprland defaults, loaded by /etc/greetd/dms-hypr.lua.
-- Updates with the OS. Only settings nobody picks for the login screen live here.
-- No "Hyprland was updated" screen or donation pop-up before anyone has logged in
pcall(hl.config, { ecosystem = { no_update_news = true, no_donation_nag = true } })
