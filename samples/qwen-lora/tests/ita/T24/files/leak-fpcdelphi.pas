program LeakFpcDelphi;
{$mode delphi}
{ T24 ITa: fpc-delphi, an object never freed }
type
  TBox = class
    Value: Integer;
  end;
var B: TBox;
begin
  B := TBox.Create;
  B.Value := 7;
  WriteLn(B.Value);
end.
