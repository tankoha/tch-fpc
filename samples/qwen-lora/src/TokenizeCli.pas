{ TokenizeCli — the logic of qlora_tokenize (T05), per tasks/T05-facts.md
  (authoritative): parses the arguments, loads the tokenizer from the GGUF,
  reads FILE as bytes and writes token ids. Every behaviour line lives
  here, measured in process by tests/ut/TokenizeCli_test.pas; the program
  src/qlora_tokenize.pas only forwards.
  Skeleton by the harness owner; stage 3 (T05b3) writes RunTokenizeCLI. }
unit TokenizeCli;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

{ AArgs: [--jsonl] MODEL FILE, or --check REF MODEL DATA... (T28, the
  tokenizer check of the training side). AOut / AErr are filled (caller-created,
  caller-owned); the result is the exit code (0 done, 1 error, 2 usage). }
function RunTokenizeCLI(const AArgs: array of string; AOut, AErr: TStrings): Integer;

implementation

uses
  fpjson, jsonparser, GgufFile, QwenTokenizer;

const
  K_USAGE = 'Usage: qlora_tokenize [--jsonl] MODEL FILE';
  K_USAGE2 = '       qlora_tokenize --check REF MODEL DATA...';

function ReadBytes(const APath: string): RawByteString;
var
  S: TFileStream;
begin
  S := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, S.Size);
    if S.Size > 0 then S.ReadBuffer(Result[1], S.Size);
  finally
    S.Free;
  end;
  SetCodePage(Result, CP_UTF8, False);
end;

function IdsText(const A: TTokenArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then Result := Result + ' ';
    Result := Result + IntToStr(A[I]);
  end;
end;

type
  TInt64Array = array of Int64;
  TInt64Matrix = array of TInt64Array;

{ The next line of AData (without LF and a trailing CR) as UTF-8 text; False
  when no data is left. ALineNo counts from 1, blank lines included. }
function NextLine(var AData: RawByteString; var ALineNo: Integer; out ALine: RawByteString): Boolean;
var
  P: Integer;
begin
  Result := AData <> '';
  if not Result then Exit;
  P := Pos(#10, AData);
  if P = 0 then P := Length(AData) + 1;
  ALine := Copy(AData, 1, P - 1);
  Delete(AData, 1, P);
  Inc(ALineNo);
  if (ALine <> '') and (ALine[Length(ALine)] = #13) then SetLength(ALine, Length(ALine) - 1);
  SetCodePage(ALine, CP_UTF8, False);
end;

{ Parses ALine as a JSON object (AObj, caller frees). The result is '' or why not. }
function ParseObject(const ALine: RawByteString; out AObj: TJSONObject): string;
var
  J: TJSONData;
begin
  AObj := nil;
  Result := '';
  try
    J := GetJSON(ALine, False);
  except
    on E: Exception do
      Exit('not JSON (' + E.Message + ')');
  end;
  if J is TJSONObject then
    AObj := TJSONObject(J)
  else
  begin
    J.Free;
    Result := 'not an object';
  end;
end;

function StringOf(AObj: TJSONObject; const AKey: string; out AValue: UTF8String): Boolean;
var
  D: TJSONData;
begin
  D := AObj.Find(AKey);
  Result := D is TJSONString;
  if Result then AValue := D.AsString;
end;

function IntsOf(AObj: TJSONObject; const AKey: string; out AValue: TInt64Array): Boolean;
var
  D: TJSONData;
  I: Integer;
begin
  Result := False;
  D := AObj.Find(AKey);
  if not (D is TJSONArray) then Exit;
  SetLength(AValue, TJSONArray(D).Count);
  for I := 0 to High(AValue) do
  begin
    if not (TJSONArray(D).Items[I] is TJSONNumber) then Exit;
    if not (TJSONNumber(TJSONArray(D).Items[I]).NumberType in [ntInteger, ntInt64]) then Exit;
    AValue[I] := TJSONArray(D).Items[I].AsInt64;
  end;
  Result := True;
end;

function SameIds(const A: TTokenArray; const B: TInt64Array): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if not Result then Exit;
  for I := 0 to High(A) do
    if A[I] <> B[I] then Exit(False);
end;

{ Reads the reference: ARefs holds the ids (sorted, case-sensitive), the
  Objects the index into AP / AA; the first line of an id counts. }
procedure LoadRef(const APath: string; ARefs: TStringList; var AP, AA: TInt64Matrix);
var
  Data, Line: RawByteString;
  Obj: TJSONObject;
  Why: string;
  Id: UTF8String;
  P, A: TInt64Array;
  LineNo, K: Integer;
begin
  Data := ReadBytes(APath);
  LineNo := 0;
  while NextLine(Data, LineNo, Line) do
  begin
    if Line = '' then Continue;
    Why := ParseObject(Line, Obj);
    if Why = '' then
    try
      if not StringOf(Obj, 'id', Id) then Why := 'no string "id"'
      else if not IntsOf(Obj, 'prompt', P) then Why := 'no integer array "prompt"'
      else if not IntsOf(Obj, 'answer', A) then Why := 'no integer array "answer"';
    finally
      Obj.Free;
    end;
    if Why <> '' then
      raise ETokenizerError.CreateFmt('REF line %d: %s', [LineNo, Why]);
    if ARefs.Find(Id, K) then Continue;
    SetLength(AP, Length(AP) + 1);
    SetLength(AA, Length(AA) + 1);
    AP[High(AP)] := P;
    AA[High(AA)] := A;
    ARefs.AddObject(Id, TObject(PtrInt(High(AP))));
  end;
end;

{ --check REF MODEL DATA... (T28). Lines for the records that do not match,
  then the summary; exit 0 when all match. }
function RunCheck(const AArgs: array of string; AOut, AErr: TStrings): Integer;
var
  G: TGgufFile;
  T: TQwenTokenizer;
  Refs: TStringList;
  RefP, RefA: TInt64Matrix;
  Data, Line: RawByteString;
  Obj: TJSONObject;
  Why, Reason: string;
  Id, Prompt, Answer: UTF8String;
  I, LineNo, K, N, X, Y: Integer;
begin
  G := nil; T := nil;
  Refs := TStringList.Create;
  Refs.Sorted := True;
  Refs.CaseSensitive := True;
  N := 0; X := 0; Y := 0;
  try
    try
      LoadRef(AArgs[1], Refs, RefP, RefA);
      G := TGgufFile.Open(AArgs[2]);
      T := TQwenTokenizer.Create(G);
      for I := 3 to High(AArgs) do
      begin
        Data := ReadBytes(AArgs[I]);
        LineNo := 0;
        while NextLine(Data, LineNo, Line) do
        begin
          if Line = '' then Continue;
          Why := ParseObject(Line, Obj);
          if Why = '' then
          try
            if not StringOf(Obj, 'id', Id) then Why := 'no string "id"'
            else if not StringOf(Obj, 'prompt', Prompt) then Why := 'no string "prompt"'
            else if not StringOf(Obj, 'answer', Answer) then Why := 'no string "answer"';
          finally
            Obj.Free;
          end;
          if Why <> '' then
            raise ETokenizerError.CreateFmt('%s line %d: %s', [AArgs[I], LineNo, Why]);
          Inc(N);
          if not Refs.Find(Id, K) then
            Reason := 'no reference'
          else
          begin
            K := PtrInt(Refs.Objects[K]);
            Reason := '';
            if not SameIds(T.Encode(RawByteString(Prompt)), RefP[K]) then Reason := 'prompt';
            if not SameIds(T.Encode(RawByteString(Answer)), RefA[K]) then
              if Reason = '' then Reason := 'answer' else Reason := 'prompt+answer';
          end;
          if Reason = '' then Continue;
          if Reason = 'no reference' then Inc(Y) else Inc(X);
          AOut.Add(AArgs[I] + #9 + Id + #9 + Reason);
        end;
      end;
      AOut.Add(Format('checked %d records in %d files: %d match, %d mismatch, %d no reference',
        [N, Length(AArgs) - 3, N - X - Y, X, Y]));
      if X + Y = 0 then Result := 0 else Result := 1;
    except
      on E: Exception do
      begin
        AErr.Add('qlora_tokenize: ' + E.Message);
        Result := 1;
      end;
    end;
  finally
    T.Free;
    G.Free;
    Refs.Free;
  end;
end;

function RunTokenizeCLI(const AArgs: array of string; AOut, AErr: TStrings): Integer;
var
  Jsonl: Boolean;
  First, I, LineNo, P: Integer;
  G: TGgufFile;
  T: TQwenTokenizer;
  Data, Line: RawByteString;
  J: TJSONData;
  Id: string;
  Txt: UTF8String;
begin
  if (Length(AArgs) > 0) and (AArgs[0] = '--check') then
  begin
    if Length(AArgs) < 4 then
    begin
      AErr.Add(K_USAGE);
      AErr.Add(K_USAGE2);
      Exit(2);
    end;
    for I := 1 to High(AArgs) do
      if (AArgs[I] <> '') and (AArgs[I][1] = '-') then
      begin
        AErr.Add(K_USAGE);
        AErr.Add(K_USAGE2);
        Exit(2);
      end;
    Exit(RunCheck(AArgs, AOut, AErr));
  end;
  Jsonl := (Length(AArgs) > 0) and (AArgs[0] = '--jsonl');
  if Jsonl then First := 1 else First := 0;
  if Length(AArgs) - First <> 2 then
  begin
    AErr.Add(K_USAGE);
    AErr.Add(K_USAGE2);
    Exit(2);
  end;
  for I := First to High(AArgs) do
    if (AArgs[I] <> '') and (AArgs[I][1] = '-') then
    begin
      AErr.Add(K_USAGE);
      AErr.Add(K_USAGE2);
      Exit(2);
    end;
  G := nil; T := nil;
  try
    try
      G := TGgufFile.Open(AArgs[First]);
      T := TQwenTokenizer.Create(G);
      Data := ReadBytes(AArgs[First + 1]);
      if not Jsonl then
        AOut.Add(IdsText(T.Encode(Data)))
      else
      begin
        LineNo := 0;
        while Data <> '' do
        begin
          P := Pos(#10, Data);
          if P = 0 then P := Length(Data) + 1;
          Line := Copy(Data, 1, P - 1);
          Delete(Data, 1, P);
          Inc(LineNo);
          if (Line <> '') and (Line[Length(Line)] = #13) then SetLength(Line, Length(Line) - 1);
          if Line = '' then Continue;
          SetCodePage(Line, CP_UTF8, False);
          try
            J := GetJSON(Line, False);
          except
            on E: Exception do
              raise ETokenizerError.CreateFmt('line %d: not JSON (%s)', [LineNo, E.Message]);
          end;
          try
            if not (J is TJSONObject) or (TJSONObject(J).IndexOfName('text') < 0) or
               not (TJSONObject(J).Elements['text'] is TJSONString) then
              raise ETokenizerError.CreateFmt('line %d: no string "text"', [LineNo]);
            Txt := TJSONObject(J).Strings['text'];
            Id := TJSONObject(J).Get('id', IntToStr(LineNo));
            AOut.Add(Id + #9 + IdsText(T.Encode(RawByteString(Txt))));
          finally
            J.Free;
          end;
        end;
      end;
      Result := 0;
    except
      on E: Exception do
      begin
        AErr.Add('qlora_tokenize: ' + E.Message);
        Result := 1;
      end;
    end;
  finally
    T.Free;
    G.Free;
  end;
end;

end.
