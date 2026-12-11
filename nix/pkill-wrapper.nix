{ pkgs }:
# pkill that ignores its own ancestors (-A), so `pkill -f <pattern>` cannot kill the shell that runs it.
(pkgs.writeScriptBin "pkill" ''
  #!${pkgs.runtimeShell}
  exec ${pkgs.procps}/bin/pkill -A "$@"
'').overrideAttrs (old: {
  meta = (old.meta or { }) // {
    priority = 1;
  };
})
