(* qlora_export (T23) — thin wrapper around LoraExport. Command line
  (docs/external-design/T23-external.md):
    qlora_export [--base-sha256 H] BASE CKPT OUT
  Exit codes: 0 done, 1 error (message on stderr), 2 usage. *)
program qlora_export;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, LoraExport;

var
  Args: array of string;
  O, E: TStringList;
  I, Code: Integer;
begin
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  O := TStringList.Create;
  E := TStringList.Create;
  try
    Code := RunExportCLI(Args, O, E);
    for I := 0 to O.Count - 1 do
      WriteLn(O[I]);
    for I := 0 to E.Count - 1 do
      WriteLn(StdErr, E[I]);
  finally
    O.Free;
    E.Free;
  end;
  Halt(Code);
end.
