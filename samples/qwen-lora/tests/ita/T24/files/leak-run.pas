program LeakRun;
{$mode objfpc}{$H+}
{ T24 ITa: leaks and ends with exit code 3: run-error comes first }
uses Classes;
var L: TStringList;
begin
  L := TStringList.Create;
  WriteLn('stop');
  Halt(3);
end.
