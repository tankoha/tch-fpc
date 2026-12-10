program LeakDelphi;
{$APPTYPE CONSOLE}
{ T24 ITa: delphi (fpc-approx), a list never freed }
uses System.Classes;
var L: TStringList;
begin
  L := TStringList.Create;
  L.Add('x');
  Writeln(L.Count);
end.
