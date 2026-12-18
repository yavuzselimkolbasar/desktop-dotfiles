# VODKA sandbox network (pasta copy)
{ pkgs }:

pkgs.runCommand "vodka-net" { } ''
  mkdir -p $out/bin
  cp ${pkgs.passt}/bin/pasta ${pkgs.passt}/bin/pasta.avx2 $out/bin/
''
