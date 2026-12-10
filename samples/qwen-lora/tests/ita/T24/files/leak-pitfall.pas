program LeakPitfall;
{$mode objfpc}{$H+}
{ T24 ITa: a pitfall sample (expect-error) is never run: unchanged }
{ expect-error: Identifier not found "Undeclared" }
begin
  Undeclared := 1;
end.
