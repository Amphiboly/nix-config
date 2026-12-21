# home/modules/unix-tools/git.nix
_: {
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "Rik Kabel";
        email = "amphiboly@gmail.com";
      };
      init.defaultBranch = "main";
      pull.rebase = false;
      push.autoSetupRemote = true;
      alias = {
        st = "status";
        co = "checkout";
        br = "branch";
        lg = "log --oneline --graph --decorate";
      };
    };
  };
}
