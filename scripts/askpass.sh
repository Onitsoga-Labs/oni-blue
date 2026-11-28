#!/usr/bin/env bash
# Password dialog for sudo when there's no terminal. The password goes straight to sudo.
exec zenity --password --title="Oni Blue build needs admin rights" 2>/dev/null
