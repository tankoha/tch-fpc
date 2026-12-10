namespace OxyOk;

{ T24 ITa: Oxygene is not checked for leaks (.NET): unchanged }

type
  Program = class
  public
    class method Main(args: array of String): Int32;
    begin
      var l := new System.Collections.Generic.List<Integer>;
      l.Add(5);
      writeLn(l.Count);
      exit 0;
    end;
  end;

end.
