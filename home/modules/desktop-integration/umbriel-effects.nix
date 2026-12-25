# home/modules/desktop-integration/umbriel-effects.nix
#
# rik's Umbriel shader effects, added 2026-12-08: a few to play with, one
# active per slot. Adds to programs.umbriel.settings (umbriel.nix);
# the module system merges the two, and include.files ends up in the
# generated config.toml.
#
# Each effect.toml names its shader relative to itself, so it is included
# straight from the store and nothing is copied into ~/.config. Bundled
# effects come from the umbriel package's share/umbriel/effects, the
# community ones from the community-umbriel-shaders input (flake = false).
#
# Loaded presets cost nothing until selected. Umbriel allows one preset
# per animation slot (pools only work for border/window/screen/cursor),
# so open/close has three candidates and one is active. To try another
# without a rebuild (in memory only, gone at the next login):
#   umbriel config set animation.windows_in.effect "'reveal'"
#   umbriel config set animation.windows_out.effect "'reveal'"
# To change the default, edit openClose below and switch.
{
  lib,
  pkgs,
  inputs,
  ...
}: let
  bundled = "${inputs.umbriel.packages.${pkgs.stdenv.hostPlatform.system}.default}/share/umbriel/effects";
  community = inputs.community-umbriel-shaders;

  # "reveal" (bundled), "wobbly-lifecycle" or "sky-manipulation"
  # (community; the latter is publish = false upstream, i.e. not in their
  # catalogue yet).
  openClose = "wobbly-lifecycle";

  # Durations and curves from each community effect's config.toml; the
  # bundled reveal has none, so it gets Umbriel's defaults.
  timings = {
    wobbly-lifecycle = {
      "in" = {
        duration_ms = 620;
        curve = "linear";
      };
      out = {
        duration_ms = 460;
        curve = "linear";
      };
    };
    sky-manipulation = {
      "in" = {
        duration_ms = 550;
        curve = "easeout";
      };
      out = {
        duration_ms = 450;
        curve = "ease";
      };
    };
    reveal = {
      "in" = {};
      out = {};
    };
  };
  timing = timings.${openClose};
in {
  programs.umbriel.settings = {
    include.files = [
      "${bundled}/animation/reveal/effect.toml" # open/close: wipe from the left
      "${bundled}/animation/squash/effect.toml" # move/resize: squash and settle
      "${bundled}/animation/workspace_wipe/effect.toml" # workspace switch: hard wipe
      "${community}/cursor/shake-locator/effect.toml" # rings when the mouse is shaken
      "${community}/animation/sky-manipulation/effect.toml" # open/close: space fold
      "${community}/animation/wobbly-lifecycle/effect.toml" # open/close: elastic sheet
      "${bundled}/backdrop/liquid-glass/effect.toml" # backdrop: liquid glass (rules below)
    ];

    effects.cursor = "cursor.shake-locator";

    # Liquid glass (added 2026-12-26, on trial): a backdrop effect, chosen
    # per surface by backdrop_effect in a layer or window rule rather than
    # under [effects]. It replaces the native blur behind those surfaces
    # and samples the live scene, so it costs more than the optimized blur
    # umbriel.nix keeps elsewhere (which datum's 4K panel needed); try it
    # on nostrum before datum. Its lens settings live in the preset's own
    # [effects.preset.liquid-glass.glass] table (defaults: refraction 24,
    # bezel 24, dispersion 0.1, highlight 0.5, outline 0.5, tint
    # "#FFFFFF0F"), and its frosting in backdrop_input.blur_radius (0 =
    # clear, 5 = frosted); upstream tunes them in a copy of the preset.
    # To switch it off, set backdrop_effect = "off" in the rules below.
    # https://docs.noctalia.dev/umbriel/effects/ (Liquid glass)
    #
    # mkAfter: these rules come after umbriel.nix's, so that where both
    # set a key, these win.
    #
    # Not the bar (2026-12-26): it has no background and opaque capsules,
    # so the glass has nothing to show through. With blur_ignore_alpha at
    # 0.0 (upstream's example) its whole transparent rectangle became one
    # lens, whose edge showed as a thin border; at umbriel.nix's 0.4 the
    # lens sat behind the opaque capsules, invisible. The bar keeps its
    # native blur.
    layer_rule = lib.mkAfter [
      {
        match.namespace = "^noctalia-(notification|dock|panel|attached-panel|osd)$";
        backdrop_effect = "liquid-glass";
      }
    ];
    window_rule = lib.mkAfter [
      # kitty is the one translucent window (background_opacity 0.95).
      {
        match.app_id = "^kitty$";
        backdrop_effect = "liquid-glass";
      }
    ];

    animation = {
      windows_in = {effect = openClose;} // timing."in";
      windows_out = {effect = openClose;} // timing.out;
      windows_move.effect = "squash";
      workspaces = {
        style = "reveal";
        effect = "workspace_wipe";
      };
    };
  };
}
