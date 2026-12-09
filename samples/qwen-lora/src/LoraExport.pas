{ LoraExport — the adapter writer (T23), per docs/external-design/
  T23-external.md and docs/detailed-design/T23-detailed.md: a checkpoint's
  LoRA pairs become a llama.cpp LoRA adapter GGUF (F32 A and B as stored,
  alpha = scale × rank). The base is read only for its general.architecture
  and its tensor directory (the targets); no base tensor data is read. }
unit LoraExport;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Tch, GgufFile, Lora, Checkpoint, GgufMerge;

type
  ELoraExport = class(Exception);

{ Writes the adapter file of ASet's pairs for ATargets (in the targets'
  order, two F32 tensors per target) to AOutPath. The architecture is
  AGguf's general.architecture; ASha is the base sha256 recorded as
  qlora.base_sha256 ('' when unknown); ACkptName is recorded as
  qlora.checkpoint. Written to AOutPath + '.part' and renamed; the part
  file is removed on failure. Returns the size of the file in bytes.
  Raises ELoraExport (no architecture, missing adapter, dimension
  mismatch, cannot create, cannot rename). }
function WriteAdapterGguf(AGguf: TGgufFile; const ATargets: TMergeTargets;
  ASet: TLoraSet; const ASha, ACkptName, AOutPath: string): Int64;

{ qlora_export [--base-sha256 H] BASE CKPT OUT; AOut / AErr caller-owned;
  the result is the exit code (0 done, 1 error, 2 usage). }
function RunExportCLI(const AArgs: array of string; AOut, AErr: TStrings): Integer;

implementation

uses
  TrainCli;   { ShaFromName }

const
  GgufMagic = $46554747;   { 'GGUF' little endian }
  TypeFloat32 = 6;
  TypeString = 8;
  TensorF32 = 0;
  Align = 32;

procedure PutU32(S: TStream; V: Cardinal);
begin
  S.WriteBuffer(V, 4);
end;

procedure PutU64(S: TStream; V: QWord);
begin
  S.WriteBuffer(V, 8);
end;

procedure PutStr(S: TStream; const V: RawByteString);
begin
  PutU64(S, Length(V));
  if Length(V) > 0 then
    S.WriteBuffer(V[1], Length(V));
end;

procedure PutKeyStr(S: TStream; const AKey, AValue: RawByteString);
begin
  PutStr(S, AKey);
  PutU32(S, TypeString);
  PutStr(S, AValue);
end;

{ Zero bytes up to the next multiple of Align of S's position. }
procedure PadTo(S: TStream);
var
  Z: array[0..Align - 1] of Byte;
  N: Int64;
begin
  FillChar(Z, SizeOf(Z), 0);
  N := (Align - S.Position mod Align) mod Align;
  if N > 0 then
    S.WriteBuffer(Z, N);
end;

procedure PutTensorInfo(S: TStream; const AName: RawByteString; ADim0, ADim1: Int64;
  AOffset: QWord);
begin
  PutStr(S, AName);
  PutU32(S, 2);
  PutU64(S, ADim0);
  PutU64(S, ADim1);
  PutU32(S, TensorF32);
  PutU64(S, AOffset);
end;

procedure PutFloats(S: TStream; const AData: TSingleArray);
begin
  S.WriteBuffer(AData[0], Length(AData) * 4);
end;

function PaddedBytes(AElems: Int64): Int64;
begin
  Result := (AElems * 4 + Align - 1) div Align * Align;
end;

procedure WriteBody(AGguf: TGgufFile; const ATargets: TMergeTargets; ASet: TLoraSet;
  const ASha, ACkptName: string; S: TStream);
var
  I, K: Integer;
  P: TLoraPair;
  Off: QWord;
  Arch: RawByteString;
  Alpha: Single;
begin
  K := AGguf.FindKey('general.architecture');
  Arch := AGguf.KV[K].StrVal;
  Alpha := ASet.Scale * ASet.Rank;
  PutU32(S, GgufMagic);
  PutU32(S, 3);
  PutU64(S, 2 * Length(ATargets));
  PutU64(S, 6);
  PutKeyStr(S, 'general.architecture', Arch);
  PutKeyStr(S, 'general.type', 'adapter');
  PutKeyStr(S, 'adapter.type', 'lora');
  PutStr(S, 'adapter.lora.alpha');
  PutU32(S, TypeFloat32);
  S.WriteBuffer(Alpha, 4);
  PutKeyStr(S, 'qlora.base_sha256', ASha);
  PutKeyStr(S, 'qlora.checkpoint', ACkptName);
  Off := 0;
  for I := 0 to High(ATargets) do
  begin
    P := ASet.Find(ATargets[I].Name);
    PutTensorInfo(S, ATargets[I].Name + '.weight.lora_a', P.InDim, P.Rank, Off);
    Inc(Off, PaddedBytes(P.Rank * P.InDim));
    PutTensorInfo(S, ATargets[I].Name + '.weight.lora_b', P.Rank, P.OutDim, Off);
    Inc(Off, PaddedBytes(P.Rank * P.OutDim));
  end;
  PadTo(S);
  for I := 0 to High(ATargets) do
  begin
    P := ASet.Find(ATargets[I].Name);
    PutFloats(S, P.A.ToSingleArray);
    PadTo(S);
    PutFloats(S, P.B.ToSingleArray);
    PadTo(S);
  end;
end;

function WriteAdapterGguf(AGguf: TGgufFile; const ATargets: TMergeTargets;
  ASet: TLoraSet; const ASha, ACkptName, AOutPath: string): Int64;
var
  I: Integer;
  P: TLoraPair;
  Part: string;
  F: TFileStream;
  Done: Boolean;
begin
  if AGguf.FindKey('general.architecture') < 0 then
    raise ELoraExport.Create('the base has no general.architecture');
  for I := 0 to High(ATargets) do
  begin
    P := ASet.Find(ATargets[I].Name);
    if P = nil then
      raise ELoraExport.CreateFmt('no adapter %s', [ATargets[I].Name]);
    if (P.InDim <> ATargets[I].InDim) or (P.OutDim <> ATargets[I].OutDim) then
      raise ELoraExport.CreateFmt('%s: adapter %d -> %d, tensor %d -> %d',
        [P.Name, P.InDim, P.OutDim, ATargets[I].InDim, ATargets[I].OutDim]);
  end;
  Part := AOutPath + '.part';
  try
    F := TFileStream.Create(Part, fmCreate);
  except
    raise ELoraExport.CreateFmt('cannot create file %s', [Part]);
  end;
  Done := False;
  try
    WriteBody(AGguf, ATargets, ASet, ASha, ACkptName, F);
    Result := F.Size;
    Done := True;
  finally
    F.Free;
    if not Done then
      DeleteFile(Part);
  end;
  if not RenameFile(Part, AOutPath) then
  begin
    DeleteFile(Part);
    raise ELoraExport.CreateFmt('cannot rename %s to %s', [Part, AOutPath]);
  end;
end;

function RunExportCLI(const AArgs: array of string; AOut, AErr: TStrings): Integer;
var
  Args: array of string;
  Sha, A: string;
  I: Integer;
  Bytes: Int64;
  G: TGgufFile;
  St: TRunState;
  T: TMergeTargets;
  S: TLoraSet;
begin
  Args := nil;
  Sha := '';
  I := 0;
  while I <= High(AArgs) do
  begin
    A := AArgs[I];
    if A = '--base-sha256' then
    begin
      if I = High(AArgs) then
      begin
        AErr.Add('--base-sha256: value missing');
        Exit(2);
      end;
      Sha := AArgs[I + 1];
      Inc(I, 2);
      Continue;
    end;
    if (Length(A) > 1) and (A[1] = '-') then
    begin
      AErr.Add('unknown option ' + A);
      Exit(2);
    end;
    SetLength(Args, Length(Args) + 1);
    Args[High(Args)] := A;
    Inc(I);
  end;
  if Length(Args) <> 3 then
  begin
    AErr.Add(Format('expected BASE CKPT OUT, got %d arguments', [Length(Args)]));
    Exit(2);
  end;
  Result := 1;
  if not FileExists(Args[0]) then
  begin
    AErr.Add('no model file ' + Args[0]);
    Exit;
  end;
  if ExpandFileName(Args[2]) = ExpandFileName(Args[0]) then
  begin
    AErr.Add('the output must not be the base model');
    Exit;
  end;
  if Sha = '' then
    Sha := ShaFromName(Args[0]);
  G := nil;
  S := nil;
  try
    try
      St := ReadRunState(Args[1]);
      if (St.BaseSha256 <> '') and (Sha <> '') and (St.BaseSha256 <> Sha) then
      begin
        AErr.Add('the base model differs from the checkpoint''s: ' + Args[1]);
        Exit;
      end;
      G := TGgufFile.Open(Args[0]);
      T := MergeTargets(G);
      S := LoadAdapters(T, Args[1], St);
      Bytes := WriteAdapterGguf(G, T, S, Sha,
        ExtractFileName(ExcludeTrailingPathDelimiter(Args[1])), Args[2]);
      AOut.Add(Format('exported %d adapters (%d tensors, %d bytes) to %s',
        [Length(T), 2 * Length(T), Bytes, Args[2]]));
      Result := 0;
    except
      on E: Exception do
        AErr.Add(E.Message);
    end;
  finally
    S.Free;
    G.Free;
  end;
end;

end.
