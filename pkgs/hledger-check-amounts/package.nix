{
  lib,
  writeShellApplication,
}:

writeShellApplication {
  name = "hledger-check-amounts";
  text = builtins.readFile ./hledger-check-amounts.sh;
  meta = {
    description = "Check that hledger postings write amounts like ZAR 1 234.56 or \"STX40\" 1 234.5678";
    platforms = lib.platforms.unix;
  };
}
