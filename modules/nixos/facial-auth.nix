# modules/nixos/facial-auth.nix
#
# Face unlock via Gaze (https://gaze.gundulabs.com). Upstream ships a proper
# NixOS module — daemon, D-Bus/polkit policy, PAM wiring — so this file only
# carries datum-specific policy: which PAM stacks get a face factor, which
# camera, and how strict the matcher is.
#
# Imports inputs.gaze.nixosModules.default itself, so a host needs only
# this file (datum; hosts/datum/default.nix). Brought over from datum-config
# on 2026-12-21, with the camera's USB_DENYLIST (from datum's
# power-management.nix) and Gaze's state directories (from its
# impermanence.nix and backups.nix lists) moved in here.
#
# CAMERA: the 15-ch's built-in HP Wide Vision FHD module (SunplusIT,
# 0408:5251, hardwired on USB port 1-5), used for both RGB and IR since
# 2026-10-13. It is one USB device with two UVC functions:
#
#   - interface 0: colour, MJPEG only (no raw format), up to 1920x1080
#     (/dev/video0)
#   - interface 2: IR, 8-bit greyscale at 352x352 only (/dev/video2)
#
# The IR function carries Microsoft's camera extension unit (unit 7, GUID
# 0f3f95dc-2632-4c4e-92c9-a04782f43bc8, face-authentication selector 6), and
# its emitter comes up in mode 2, strobing on alternate frames, as soon as the
# IR stream starts. Measured 2026-10-13: lit frames read ~75-90 mean luma on a
# face, unlit ones ~8-9, so the default dark_luma_threshold (20) drops the
# unlit half. Gaze has no ir-profiles entry for 0408:5251 and none is needed:
# emitter_enabled stays off. (Were it on, Gaze's runtime probe would find the
# same unit 7 control and set the same mode.)
#
# IR is what makes this real anti-spoofing: a phone screen or a print shows
# nothing under IR, so it can't match an IR template. The RGB path keeps
# MiniFASNet-V2 liveness; on the IR path Gaze checks for eye movement.
#
# History: the previous datum (Spectre x360 13-ac, until 2026-10-12) had a
# built-in camera whose firmware broke on 2026-08-14 and enumerated as a
# 160x120 SPCA2085 stub, so face auth ran off an external AVerMedia CAM 313
# pinned as usb:07ca:313a. That diagnosis is in commit c2c5199 and this file's
# history; none of it applies to the 15-ch.
{
  config,
  inputs,
  lib,
  ...
}: let
  # The single switch for whether face auth participates in authentication.
  # False still builds and runs the daemon but keeps pam_gaze out of every PAM
  # stack, which is how this sat between 2026-08-22 and 2026-08-23 while the
  # camera situation was unresolved.
  activeInAuthStack = true;

  # Explicit sources rather than the "primary" default. `usb:` and node specs
  # build a v4l2src pipeline, which works in a greeter that has no PipeWire
  # session; "primary" needs one.
  #
  # IR is pinned by USB VID:PID: Gaze picks the mono (GREY) node of the
  # matching device, wherever it lands in /dev/video* numbering.
  #
  # RGB has to be the node itself. Gaze 0.3.9 resolves `usb:` specs with a
  # GStreamer device monitor filtered to video/x-raw, and this camera's colour
  # node offers MJPEG only, so `usb:0408:5251` finds no colour node and the
  # daemon refuses with "no backing /dev/video node" (enrollment failed that
  # way on 2026-10-13; `gaze doctor` uses a different check and passes).
  # Gaze's capture pipeline itself takes image/jpeg fine. /dev/video0 is
  # stable here: the built-in camera is hardwired and probes first at boot,
  # so an external camera gets a higher number. If the numbering ever did
  # shift, the wrong camera simply fails to match and PAM falls through to the
  # password. Switch back to builtinCamera once Gaze's resolver accepts
  # MJPEG-only nodes.
  builtinCamera = "usb:0408:5251";
  builtinRgbNode = "/dev/video0";
in {
  imports = [inputs.gaze.nixosModules.default];

  # Preserved across the root wipe (impermanence.nix) and, where they hold
  # anything worth restoring, backed up (backups.nix); see local.nix.
  #   /var/lib/gaze: face templates. Their key is sealed to this machine's
  #     TPM (below), so they're only good on the same board with an
  #     uncleared TPM; anywhere else, re-enroll.
  #   /var/cache/gaze: the ML models, 18 MB. Re-downloading them stalls face
  #     login, so they're kept; the backup leaves /var/cache out.
  local.stateDirectories = [
    {
      directory = "/var/lib/gaze";
      mode = "0700";
    }
    {
      directory = "/var/cache/gaze";
      mode = "0700";
    }
  ];

  # Keep USB autosuspend away from the built-in RGB+IR camera (HP Wide
  # Vision FHD, 0408:5251), which Gaze depends on. Insurance, not a known
  # fault: the previous datum hardware's camera broke after a suspend/resume
  # on 2026-08-14 (its firmware stopped loading; see datum-config commit
  # c2c5199), and power management was a suspect, never a proven cause. Its
  # IDs (064e:3401, 1bcf:0b09) were listed here until the 2026-10-12
  # hardware swap. TLP itself is set up in power-management.nix.
  services.tlp.settings.USB_DENYLIST = "0408:5251";

  services.gaze = {
    enable = true;

    # GTK4 enrollment/settings app. `gaze add-face` does the same job from a
    # terminal if you'd rather not carry GTK4 on this machine.
    gui.enable = true;

    # Keep /etc/gaze/config.toml owned by this repo rather than seeded once
    # and then left mutable (upstream's default, matching deb/rpm noreplace).
    # The cost is that the GUI's *settings* page can no longer write — set
    # this back to true if you'd rather tune thresholds from the GUI. Face
    # enrollment is unaffected either way; templates live in /var/lib/gaze.
    mutableConfig = false;

    # Upstream defaults this to ["sudo" "polkit-1"]. Emptying it withholds the
    # face factor from every service at once.
    pam.defaultServices =
      lib.optionals activeInAuthStack ["sudo" "polkit-1"];

    settings = {
      cameras = {
        rgb = builtinRgbNode;
        ir = builtinCamera;
        # Capture RGB and IR at the same time. "auto" goes parallel only when
        # the two sources sit on separate hardware functions, which they do
        # here (UVC interfaces 0 and 2), so it cuts latency; a camera whose
        # sensors share one function stays serial. If a parallel attempt
        # loses a stream, gazed retries it one camera at a time and keeps
        # this pair serial until it restarts (journal: "retrying with one
        # camera at a time"); if that shows up on every attempt, set "never".
        # Upstream's default was "never" until 0.6.1 and is "auto" since;
        # set explicitly so a default flip can't change it unnoticed.
        #
        # auth.prewarm_ir_on_resume (start the IR camera on resume while a
        # session is locked) stays at its default, off: on in 0.6.1, opt-in
        # since 0.6.2 (GunduLabs/gaze#1161).
        parallel_capture = "auto";
      };

      # security.level stays at its default, "medium": SCRFD-500M +
      # MobileFaceNet, threshold 0.40, hybrid_policy "fallback_on_dark", i.e.
      # RGB and IR must both match unless the RGB frame is too dark, when IR
      # alone suffices. "high" (ResNet50 + SCRFD-10G, 0.50) is the next step
      # up and the quad-core i7-8550U should carry it; "maximum" demands both
      # spectra always.

      # The anti-spoof model for the RGB path. 0.8 is upstream's default;
      # raise it toward 0.95 to trade convenience for strictness.
      liveness = {
        enabled = true;
        threshold = 0.8;
      };

      auth = {
        # Never try to authenticate a face for an SSH session, and never while
        # the lid is shut — both would just burn the retry budget.
        abort_if_ssh = true;
        abort_if_lid_closed = true;
      };

      # Templates are AES-256-GCM encrypted under a key sealed to the TPM
      # (/dev/tpmrm0, discrete Infineon), in /var/lib/gaze/tpm/dek.blob.
      # The seal has no PCR policy, so BIOS, kernel and Secure Boot updates
      # don't lock face auth out (unlike the LUKS PIN). It binds the
      # templates to this machine's TPM; LUKS covers the at-rest case.
      #
      # Gaze 0.3.10 made this the default when the setting is omitted. That
      # took gazed down on 2026-10-17: it fails closed on the plaintext
      # templates 0.3.9 had written, until a one-time
      #   sudo systemctl stop gazed
      #   sudo gazed --migrate-legacy-templates
      #   sudo systemctl start gazed
      # Set explicitly so an upstream default can't flip it again. Turning
      # it off later decrypts the store, which needs this same TPM.
      storage.encrypt_templates = true;
    };
  };

  # Restart gazed when its config changes.
  #
  # The upstream module sets no restartTriggers, so a rebuild rewrites
  # /etc/gaze/config.toml while the daemon keeps serving whatever it parsed at
  # startup. That bit hard on 2026-08-23: a camera pin landed in the file,
  # `gaze doctor` (a separate process, reading from disk) reported it
  # correctly, but the running daemon still held rgb = "primary" and kept
  # opening the wrong camera. The symptom points at the camera rather than at
  # staleness, so it is worth keeping this wired up.
  #
  # This reads environment.etc, which the upstream module only populates when
  # mutableConfig = false (set above). Revisit if that is ever flipped back:
  # under mutableConfig = true the file is seeded via tmpfiles instead and this
  # reference would not resolve.
  systemd.services.gazed.restartTriggers = [
    config.environment.etc."gaze/config.toml".source
  ];

  # The login screen and the lock screen use these PAM services, none in
  # upstream's defaults:
  #
  #   - "greetd": the login screen. The greeter (noctalia-greeter since
  #     2026-11-03, cosmic-greeter before) is only a greetd client; greetd
  #     itself runs the PAM conversation, and its stack is just `substack
  #     login`. noctalia-greeter needs allow_empty_password for Enter on an
  #     empty field to start PAM (desktop/noctalia-greeter.nix). Until
  #     2026-10-14 this file assumed cosmic-greeter's own service covered
  #     login, so login never had face auth.
  #   - "login": Noctalia's lock screen (Umbriel sessions), hardcoded in
  #     noctalia's lock_screen.cpp. Also console logins.
  #
  # So gaze goes into "login" and not into "greetd": greetd reaches it
  # through the substack, so the greeter tries the face once. With it in
  # both, a miss cost two timeouts (~5 s each) before the password prompt.
  # Until 2026-10-17 it was in greetd only, so Noctalia's lock screen never
  # asked Gaze.
  #
  # Noctalia only starts PAM once Enter is pressed, and ignores an empty
  # field unless lockscreen.allow_empty_password is set, so that is on in
  # assets/rik/noctalia.toml: Enter on an empty field, then look. An empty
  # password can't unlock by itself, because rik has a password; a face
  # miss just fails. A typed password goes through gaze first too, so
  # unlocking away from the camera waits for gaze to give up.
  #
  # Console logins (tty) get face auth as a side effect. SSH is excluded:
  # sshd has its own stack, and abort_if_ssh is set above anyway.
  #
  # Whenever this is on, the password stays a fallback: the module inserts
  # face auth as `sufficient` ahead of pam_unix, so a miss falls through to
  # the password prompt.
  #
  # Keyring: a face login gives pam_gnome_keyring no password, so the
  # "login" keyring (Maestral's Dropbox token is in it) can't be unlocked by
  # PAM. It has a blank password instead, set by hand in Seahorse on
  # 2026-10-14, so it opens without one; LUKS and file permissions protect it
  # at rest. If it ever gets a password again, face logins leave it locked and
  # Maestral stalls or prompts.
  security.pam.services.login.gaze.enable = activeInAuthStack;
}
