program OkObjfpc;
{$mode objfpc}{$H+}
{ T24 ITa: every object freed: accepted with and without --leak-check }
uses Classes;
var L: TStringList;
begin
  L := TStringList.Create;
  try
    L.Add('alpha');
    L.Add('beta');
    WriteLn(L.Count, ' ', L[1]);
  finally
    L.Free;
  end;
end.
