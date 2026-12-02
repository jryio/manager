{ ... }:

# Local pi packages live in assets/pi and are loaded by path from ~/.pi/agent/settings.json.
{
  home.file.".local/bin/tuicap".source = ./assets/pi/tools/tuicap;
}
