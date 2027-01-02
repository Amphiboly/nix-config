# home/modules/desktop-integration/shell.nix
#
# Which desktop shell this host runs, for the modules that talk to it
# (2027-01-01, when datum moved to Pollen): Umbriel's keybinds (umbriel.nix),
# kitty's colours (kitty.nix), the prompt (starship.nix), fastfetch. Each
# shell's own module, noctalia.nix or pollen.nix, sets the name and reads
# the templates; hosts/<name>/home.nix imports one of the two.
{lib, ...}: {
  options.local.shell = {
    name = lib.mkOption {
      type = lib.types.enum ["noctalia" "pollen"];
      description = "The desktop shell. Also the name its rendered theme files carry.";
    };
    templates = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {};
      description = ''
        [theme.templates.user.*] entries for the shell's settings. Both
        shells read the same format.
      '';
    };
  };
}
