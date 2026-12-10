program LeakWrong;
{$mode objfpc}{$H+}
{ T24 ITa: leaks and prints the wrong text: wrong-output comes first }
uses Classes;
var L: TStringList;
begin
  L := TStringList.Create;
  WriteLn('two');
end.
