program LeakUnleashed;
{$mode unleashed}
{ T24 ITa: Unleashed, an object never freed }
type
  TBox = class
    Value: Integer;
  end;
var B: TBox;
begin
  B := TBox.Create;
  B.Value := 8;
  WriteLn(B.Value);
end.
