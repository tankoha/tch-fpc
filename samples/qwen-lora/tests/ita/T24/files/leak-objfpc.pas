program LeakObjfpc;
{$mode objfpc}{$H+}
{ T24 ITa: the list is never freed: leak with --leak-check }
uses Classes;
var L: TStringList;
begin
  L := TStringList.Create;
  L.Add('alpha');
  WriteLn(L.Count);
end.
