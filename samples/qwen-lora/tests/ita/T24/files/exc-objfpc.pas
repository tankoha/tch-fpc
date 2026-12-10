program ExcObjfpc;
{$mode objfpc}{$H+}
{ T24 ITa: an exception raised and handled is freed by the RTL: no leak }
uses SysUtils;
begin
  try
    raise Exception.Create('bad value');
  except
    on E: Exception do
      WriteLn('caught: ', E.Message);
  end;
end.
