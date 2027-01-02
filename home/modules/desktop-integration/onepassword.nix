# home/modules/desktop-integration/onepassword.nix
#
# Start 1Password at login, minimised to the tray.
#
# The 1Password SSH agent is not a daemon of its own: it lives inside the
# desktop app and only listens on ~/.1password/agent.sock while that app is
# running. The socket file survives the app exiting, so a stale one sits there
# looking healthy while every connection to it is refused — which is exactly
# how deploy.sh failed on 2026-08-23, with ssh falling back to the (now
# deleted) ~/.ssh/id_* files and thus to no keys at all.
#
# Autostarting closes that gap: the agent is up before anything wants it.
#
# The package itself comes from programs._1password-gui at the system level
# (see modules/nixos/onepassword.nix), so Exec deliberately names the bare
# binary and picks up the polkit-wrapped build from the session PATH rather
# than pinning an unwrapped store path.
_: {
  xdg.configFile = {
    "autostart/1password.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=1Password
      Comment=Start 1Password minimised so its SSH agent socket is available
      Exec=1password --silent
      Terminal=false
      X-GNOME-Autostart-enabled=true
    '';

    # Bring it back when it dies: systemd's XDG autostart generator turns the
    # entry above into app-1password@autostart.service with Restart=no, so one
    # crash left no tray icon and no SSH agent until the next login (2027-01-01:
    # the Wayland connection dropped while an SSH approval was pending).
    # `always`, because 1Password exits 0 even then; on-failure would miss it.
    # So quitting from the tray brings it back too. To keep it closed:
    #   systemctl --user stop app-1password@autostart.service
    # The start limit ends the loop if another copy already runs (started from a
    # terminal, say): the service's copy then hands over to it and exits at once.
    "systemd/user/app-1password@autostart.service.d/restart.conf".text = ''
      [Unit]
      StartLimitIntervalSec=120
      StartLimitBurst=5

      [Service]
      Restart=always
      RestartSec=5
    '';

    # Which keys the SSH agent offers. Without this file it offers only keys in
    # the Personal/Private vault; the keys were moved to the "1Password" vault
    # (account "Our Family") on 2026-11-21, and the agent went silently empty
    # ("The agent has no identities"). The file replaces the default rather than
    # adding to it, so any vault that holds SSH keys must be listed here.
    "1Password/ssh/agent.toml".text = ''
      [[ssh-keys]]
      vault = "1Password"
    '';
  };

  # With gcr-ssh-agent switched off system-side, nothing else sets this, so
  # tools that consult SSH_AUTH_SOCK instead of parsing ssh_config find the
  # right agent. `ssh` does not depend on this — IdentityAgent in
  # ~/.ssh/config already covers it — this is for everything else.
  home.sessionVariables.SSH_AUTH_SOCK = "$HOME/.1password/agent.sock";
}
