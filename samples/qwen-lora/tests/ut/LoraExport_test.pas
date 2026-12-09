{ UT program for src/LoraExport.pas: the rows UT-LoraExport-NNN of
  tests/ut/cases/LoraExport.cases.md. Runs on the CPU (.sdlc/ut-coverage.sh
  hides the GPUs) on the tiny model of tests/ut/QwenBlocksFixture.pas.
  Invoked with `--all --format=plain` (see .sdlc/ut-coverage.sh). }
program LoraExport_test;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, Math, BaseUnix, Tch, GgufFile, Lora, Checkpoint, GgufMerge,
  LoraExport, QwenBlocksFixture, fpcunit, testregistry, consoletestrunner;

type
  TLoraExportTest = class(TTestCase)
  published
    procedure TestUT_LoraExport_001;
    procedure TestUT_LoraExport_002;
    procedure TestUT_LoraExport_003;
    procedure TestUT_LoraExport_004;
    procedure TestUT_LoraExport_005;
    procedure TestUT_LoraExport_006;
    procedure TestUT_LoraExport_007;
    procedure TestUT_LoraExport_008;
    procedure TestUT_LoraExport_009;
    procedure TestUT_LoraExport_010;
    procedure TestUT_LoraExport_011;
    procedure TestUT_LoraExport_012;
    procedure TestUT_LoraExport_013;
    procedure TestUT_LoraExport_014;
    procedure TestUT_LoraExport_101;
    procedure TestUT_LoraExport_102;
    procedure TestUT_LoraExport_103;
    procedure TestUT_LoraExport_104;
    procedure TestUT_LoraExport_105;
    procedure TestUT_LoraExport_106;
    procedure TestUT_LoraExport_107;
  end;

{ ---- helpers (harness owner's; nobody changes them) ---- }

var
  TinyPath, NextNPath, TmpDir: string;
  Fresh: Integer = 0;

{ A fresh directory under TmpDir (created), ending in the delimiter. }
function NewDir: string;
begin
  Inc(Fresh);
  Result := TmpDir + 'd' + IntToStr(Fresh) + PathDelim;
  ForceDirectories(Result);
end;

function FileBytes(const APath: string): TBytes;
var
  F: TFileStream;
begin
  Result := nil;
  F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if F.Size > 0 then
      F.ReadBuffer(Result[0], F.Size);
  finally
    F.Free;
  end;
end;

procedure SaveBytes(const APath: string; const B: TBytes);
var
  F: TFileStream;
begin
  F := TFileStream.Create(APath, fmCreate);
  try
    if Length(B) > 0 then
      F.WriteBuffer(B[0], Length(B));
  finally
    F.Free;
  end;
end;

function SameBytes(const A, B: TBytes): Boolean;
begin
  Result := (Length(A) = Length(B)) and
    ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A)));
end;

{ A copy of ASrc at ADst with every occurrence of AOld[i] replaced by
  ANew[i] (same lengths), in the order given. }
procedure PatchedCopy(const ASrc, ADst: string; const AOld, ANew: array of RawByteString);
var
  B: TBytes;
  I, J, K: Integer;
  Hit: Boolean;
begin
  B := FileBytes(ASrc);
  for K := 0 to High(AOld) do
    for I := 0 to Length(B) - Length(AOld[K]) do
    begin
      Hit := True;
      for J := 1 to Length(AOld[K]) do
        if B[I + J - 1] <> Ord(AOld[K][J]) then
        begin
          Hit := False;
          Break;
        end;
      if Hit then
        for J := 1 to Length(ANew[K]) do
          B[I + J - 1] := Ord(ANew[K][J]);
    end;
  SaveBytes(ADst, B);
end;

{ A set of rank 4, scale 2 on the CPU with one pair per target (A
  initialised after ManualSeed(3)); every B := 0.1 N(0, 1) after
  ManualSeed(ASeed); ASeed < 0: B stays zero. }
function NewSet(const T: TMergeTargets; ASeed: Integer): TLoraSet;
var
  NG: IInterface;
  I: Integer;
begin
  ManualSeed(3);
  Result := TLoraSet.Create(4, 2.0);
  for I := 0 to High(T) do
    Result.Add(T[I].Name, T[I].InDim, T[I].OutDim, TDevice.Cpu);
  if ASeed >= 0 then
  begin
    NG := NoGradGuard;
    ManualSeed(ASeed);
    for I := 0 to Result.Count - 1 do
      Result.Pair(I).B.CopyFrom(TTensor.randn([Result.Pair(I).OutDim, Result.Pair(I).Rank]) * 0.1);
  end;
end;

{ ADir/lora.ot from S and ADir/state.json: update 8, rank and scale of S,
  BaseSha256 ASha, the rest NewRunState. }
procedure SaveCkpt(const ADir: string; S: TLoraSet; const ASha: string);
var
  St: TRunState;
  L: TStringList;
begin
  ForceDirectories(ADir);
  S.Save(IncludeTrailingPathDelimiter(ADir) + 'lora.ot');
  St := NewRunState;
  St.Update := 8;
  St.Rank := S.Rank;
  St.Scale := S.Scale;
  St.BaseSha256 := ASha;
  L := TStringList.Create;
  try
    L.Text := RunStateToJson(St);
    L.SaveToFile(IncludeTrailingPathDelimiter(ADir) + 'state.json');
  finally
    L.Free;
  end;
end;

{ RunCli: RunExportCLI; AOut / AErr get the lines joined by #10; the exit code. }
function RunCli(const AArgs: array of string; out AOut, AErr: string): Integer;
var
  O, E: TStringList;
begin
  O := TStringList.Create;
  E := TStringList.Create;
  try
    Result := RunExportCLI(AArgs, O, E);
    AOut := string.Join(#10, O.ToStringArray);
    AErr := string.Join(#10, E.ToStringArray);
  finally
    O.Free;
    E.Free;
  end;
end;

{ The bits of a float32 value. }
function BitsOf(V: Single): Cardinal;
begin
  Result := PCardinal(@V)^;
end;

{ The index of key AKey of AG, which must be of type AT and in position APos. }
procedure CheckKey(AG: TGgufFile; APos: Integer; const AKey: RawByteString; AT: TGgufValueType);
begin
  TAssert.AssertEquals(AKey, AG.KV[APos].Key);
  TAssert.AssertTrue(AKey, AG.KV[APos].VType = AT);
end;

procedure CheckKeys(AG: TGgufFile; const ASha, ACkpt: RawByteString; AAlphaBits: Cardinal);
begin
  TAssert.AssertEquals(6, AG.KVCount);
  CheckKey(AG, 0, 'general.architecture', gvString);
  TAssert.AssertEquals('qwen35', AG.KV[0].StrVal);
  CheckKey(AG, 1, 'general.type', gvString);
  TAssert.AssertEquals('adapter', AG.KV[1].StrVal);
  CheckKey(AG, 2, 'adapter.type', gvString);
  TAssert.AssertEquals('lora', AG.KV[2].StrVal);
  CheckKey(AG, 3, 'adapter.lora.alpha', gvFloat32);
  TAssert.AssertEquals(AAlphaBits, BitsOf(Single(AG.KV[3].FloatVal)));
  CheckKey(AG, 4, 'qlora.base_sha256', gvString);
  TAssert.AssertEquals(ASha, AG.KV[4].StrVal);
  CheckKey(AG, 5, 'qlora.checkpoint', gvString);
  TAssert.AssertEquals(ACkpt, AG.KV[5].StrVal);
end;

{ A file of the bytes of AA's tensors: the raw floats of a pair's A / B. }
function FloatBytes(const A: TSingleArray): TBytes;
begin
  Result := nil;
  SetLength(Result, Length(A) * 4);
  if Length(A) > 0 then
    Move(A[0], Result[0], Length(Result));
end;

function TensorBytes(AGguf: TGgufFile; const AName: RawByteString): TBytes;
begin
  AGguf.ReadTensorBytes(AGguf.FindTensor(AName), Result);
end;

{ The adapter file of the tiny model with S, in D + AName. }
function Export7(const AName, ASha, ACkpt: string; out ASize: Int64): TLoraSet;
var
  G: TGgufFile;
  T: TMergeTargets;
begin
  G := TGgufFile.Open(TinyPath);
  try
    T := MergeTargets(G);
    Result := NewSet(T, 6);
    ASize := WriteAdapterGguf(G, T, Result, ASha, ACkpt, AName);
  finally
    G.Free;
  end;
end;

{ UT-LoraExport-001 — header and the six keys. }
procedure TLoraExportTest.TestUT_LoraExport_001;
var
  D: string;
  S: TLoraSet;
  N: Int64;
  H: TGgufFile;
begin
  D := NewDir;
  S := Export7(D + 'a.gguf', '', 'ckpt-00000008', N);
  try
    AssertFalse(FileExists(D + 'a.gguf.part'));
    H := TGgufFile.Open(D + 'a.gguf');
    try
      AssertEquals(3, H.Version);
      AssertEquals(32, H.Alignment);
      AssertEquals(14, H.TensorCount);
      CheckKeys(H, '', 'ckpt-00000008', $41000000);
      AssertEquals(-1, H.FindKey('general.alignment'));
    finally
      H.Free;
    end;
  finally
    S.Free;
  end;
end;

{ UT-LoraExport-002 — sha and checkpoint name recorded. }
procedure TLoraExportTest.TestUT_LoraExport_002;
var
  D: string;
  S: TLoraSet;
  N: Int64;
  H: TGgufFile;
begin
  D := NewDir;
  S := Export7(D + 'a.gguf', StringOfChar('a', 64), 'ckpt-00002396', N);
  try
    H := TGgufFile.Open(D + 'a.gguf');
    try
      CheckKeys(H, StringOfChar('a', 64), 'ckpt-00002396', $41000000);
    finally
      H.Free;
    end;
  finally
    S.Free;
  end;
end;

{ UT-LoraExport-003 — tensor directory. }
procedure TLoraExportTest.TestUT_LoraExport_003;
var
  D: string;
  S: TLoraSet;
  N: Int64;
  H, G: TGgufFile;
  T: TMergeTargets;
  K, J: Integer;
  Off: QWord;
begin
  D := NewDir;
  S := Export7(D + 'a.gguf', '', 'c', N);
  G := TGgufFile.Open(TinyPath);
  try
    T := MergeTargets(G);
    H := TGgufFile.Open(D + 'a.gguf');
    try
      Off := 0;
      for K := 0 to High(T) do
        for J := 0 to 1 do
        begin
          if J = 0 then
            AssertEquals(T[K].Name + '.weight.lora_a', H.Tensor[2 * K].Name)
          else
            AssertEquals(T[K].Name + '.weight.lora_b', H.Tensor[2 * K + 1].Name);
          with H.Tensor[2 * K + J] do
          begin
            AssertEquals(0, TType);
            AssertEquals(2, NDims);
            if J = 0 then
            begin
              AssertEquals(Int64(T[K].InDim), Int64(Dims[0]));
              AssertEquals(4, Dims[1]);
            end
            else
            begin
              AssertEquals(4, Dims[0]);
              AssertEquals(Int64(T[K].OutDim), Int64(Dims[1]));
            end;
            AssertEquals(0, Offset mod 32);
            AssertEquals(Off, Offset);
            Inc(Off, (Dims[0] * Dims[1] * 4 + 31) div 32 * 32);
          end;
        end;
    finally
      H.Free;
    end;
  finally
    G.Free;
    S.Free;
  end;
end;

{ UT-LoraExport-004 — file size. }
procedure TLoraExportTest.TestUT_LoraExport_004;
var
  D: string;
  S: TLoraSet;
  N: Int64;
  H: TGgufFile;
  K: Integer;
  Sum: QWord;
begin
  D := NewDir;
  S := Export7(D + 'a.gguf', '', 'c', N);
  try
    H := TGgufFile.Open(D + 'a.gguf');
    try
      Sum := H.DataOffset;
      AssertEquals(0, H.DataOffset mod 32);
      for K := 0 to H.TensorCount - 1 do
        Inc(Sum, (H.Tensor[K].NBytes + 31) div 32 * 32);
      AssertEquals(Sum, H.FileSize);
      AssertEquals(Int64(H.FileSize), N);
    finally
      H.Free;
    end;
  finally
    S.Free;
  end;
end;

{ UT-LoraExport-005 — tensor data = A and B as stored. }
procedure TLoraExportTest.TestUT_LoraExport_005;
var
  D: string;
  S: TLoraSet;
  N: Int64;
  H: TGgufFile;
  K: Integer;
begin
  D := NewDir;
  S := Export7(D + 'a.gguf', '', 'c', N);
  try
    H := TGgufFile.Open(D + 'a.gguf');
    try
      AssertEquals(14, H.TensorCount);
      for K := 0 to S.Count - 1 do
      begin
        AssertTrue(SameBytes(TensorBytes(H, S.Pair(K).Name + '.weight.lora_a'),
          FloatBytes(S.Pair(K).A.ToSingleArray)));
        AssertTrue(SameBytes(TensorBytes(H, S.Pair(K).Name + '.weight.lora_b'),
          FloatBytes(S.Pair(K).B.ToSingleArray)));
      end;
    finally
      H.Free;
    end;
  finally
    S.Free;
  end;
end;

{ UT-LoraExport-006 — orientation: the file's A and B give TLoraPair.Delta. }
procedure TLoraExportTest.TestUT_LoraExport_006;
var
  D: string;
  S: TLoraSet;
  N: Int64;
  H: TGgufFile;
  P: TLoraPair;
  FA, FB, X, Ref: TSingleArray;
  Bt: TBytes;
  I, O, R: Integer;
  Hid: array of Double;
  Acc, M: Double;
  NG: IInterface;
begin
  D := NewDir;
  S := Export7(D + 'a.gguf', '', 'c', N);
  try
    NG := NoGradGuard;
    H := TGgufFile.Open(D + 'a.gguf');
    try
      P := S.Find('blk.1.attn_q');
      Bt := TensorBytes(H, 'blk.1.attn_q.weight.lora_a');
      SetLength(FA, Length(Bt) div 4);
      Move(Bt[0], FA[0], Length(Bt));
      Bt := TensorBytes(H, 'blk.1.attn_q.weight.lora_b');
      SetLength(FB, Length(Bt) div 4);
      Move(Bt[0], FB[0], Length(Bt));
      AssertEquals(4 * 64, Length(FA));
      AssertEquals(256 * 4, Length(FB));
      X := nil;
      SetLength(X, 64);
      for I := 0 to 63 do
        X[I] := ((I mod 7) - 3) / 4;
      Ref := P.Delta(TTensor.FromSingleArray(X).reshape([1, 64])).ToSingleArray;
      AssertEquals(256, Length(Ref));
      Hid := nil;
      SetLength(Hid, 4);
      for R := 0 to 3 do
      begin
        Acc := 0;
        for I := 0 to 63 do
          Acc := Acc + Double(FA[R * 64 + I]) * X[I];
        Hid[R] := Acc;
      end;
      M := 0;
      for O := 0 to 255 do
      begin
        Acc := 0;
        for R := 0 to 3 do
          Acc := Acc + Double(FB[O * 4 + R]) * Hid[R];
        M := Max(M, Abs(P.Scale * Acc - Ref[O]));
      end;
      AssertTrue('max diff ' + FloatToStr(M), M <= 1e-5);
    finally
      H.Free;
    end;
  finally
    S.Free;
  end;
end;

{ UT-LoraExport-007 — padding of odd sizes. }
procedure TLoraExportTest.TestUT_LoraExport_007;
var
  D: string;
  G, H: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
  NG: IInterface;
  N: Int64;
  Raw: TBytes;
  I: Integer;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := nil;
  SetLength(T, 1);
  T[0].Name := 'x';
  T[0].Tensor := 0;
  T[0].InDim := 5;
  T[0].OutDim := 3;
  ManualSeed(3);
  S := TLoraSet.Create(3, 2.0);
  try
    S.Add('x', 5, 3, TDevice.Cpu);
    NG := NoGradGuard;
    ManualSeed(9);
    S.Pair(0).B.CopyFrom(TTensor.randn([3, 3]) * 0.1);
    N := WriteAdapterGguf(G, T, S, '', 'c', D + 'p.gguf');
    H := TGgufFile.Open(D + 'p.gguf');
    try
      AssertEquals(2, H.TensorCount);
      AssertEquals('x.weight.lora_a', H.Tensor[0].Name);
      AssertEquals(5, H.Tensor[0].Dims[0]);
      AssertEquals(3, H.Tensor[0].Dims[1]);
      AssertEquals(0, H.Tensor[0].Offset);
      AssertEquals('x.weight.lora_b', H.Tensor[1].Name);
      AssertEquals(3, H.Tensor[1].Dims[0]);
      AssertEquals(3, H.Tensor[1].Dims[1]);
      AssertEquals(64, H.Tensor[1].Offset);
      AssertEquals(H.DataOffset + 128, H.FileSize);
      AssertEquals(Int64(H.FileSize), N);
      AssertEquals($40C00000, BitsOf(Single(H.KV[3].FloatVal)));
      Raw := FileBytes(D + 'p.gguf');
      for I := 60 to 63 do
        AssertEquals(0, Raw[H.DataOffset + I]);
      for I := 64 + 36 to 127 do
        AssertEquals(0, Raw[H.DataOffset + I]);
    finally
      H.Free;
    end;
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-008 — no architecture. }
procedure TLoraExportTest.TestUT_LoraExport_008;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
begin
  D := NewDir;
  PatchedCopy(TinyPath, D + 'na.gguf', ['general.architecture'], ['general.architectXre']);
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  G.Free;
  G := TGgufFile.Open(D + 'na.gguf');
  try
    try
      WriteAdapterGguf(G, T, S, '', 'c', D + 'a.gguf');
      Fail('no ELoraExport');
    except
      on E: ELoraExport do
        AssertEquals('the base has no general.architecture', E.Message);
    end;
    AssertFalse(FileExists(D + 'a.gguf'));
    AssertFalse(FileExists(D + 'a.gguf.part'));
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-009 — set without blk.0.attn_gate. }
procedure TLoraExportTest.TestUT_LoraExport_009;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  P: TLoraSet;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  P := TLoraSet.Create(4, 2.0);
  try
    P.Add('blk.0.attn_qkv', 64, 128, TDevice.Cpu);
    try
      WriteAdapterGguf(G, T, P, '', 'c', D + 'a.gguf');
      Fail('no ELoraExport');
    except
      on E: ELoraExport do
        AssertEquals('no adapter blk.0.attn_gate', E.Message);
    end;
    AssertFalse(FileExists(D + 'a.gguf'));
    AssertFalse(FileExists(D + 'a.gguf.part'));
  finally
    P.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-010 — adapter dimensions differ. }
procedure TLoraExportTest.TestUT_LoraExport_010;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    T[0].OutDim := 64;
    try
      WriteAdapterGguf(G, T, S, '', 'c', D + 'a.gguf');
      Fail('no ELoraExport');
    except
      on E: ELoraExport do
        AssertEquals('blk.0.attn_qkv: adapter 64 -> 128, tensor 64 -> 64', E.Message);
    end;
    AssertFalse(FileExists(D + 'a.gguf'));
    AssertFalse(FileExists(D + 'a.gguf.part'));
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-011 — cannot create the part file. }
procedure TLoraExportTest.TestUT_LoraExport_011;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    try
      WriteAdapterGguf(G, T, S, '', 'c', D + 'none/a.gguf');
      Fail('no ELoraExport');
    except
      on E: ELoraExport do
        AssertEquals('cannot create file ' + D + 'none/a.gguf.part', E.Message);
    end;
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-012 — a write error removes the part file. }
procedure TLoraExportTest.TestUT_LoraExport_012;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
  Failed: Boolean;
begin
  D := NewDir;
  AssertEquals(0, fpSymlink('/dev/full', PChar(D + 'w.gguf.part')));
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    Failed := False;
    try
      WriteAdapterGguf(G, T, S, '', 'c', D + 'w.gguf');
    except
      on E: Exception do
        Failed := True;
    end;
    AssertTrue(Failed);
    AssertFalse(FileExists(D + 'w.gguf'));
    AssertEquals(-1, FileGetAttr(D + 'w.gguf.part'));
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-013 — rename fails. }
procedure TLoraExportTest.TestUT_LoraExport_013;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    ForceDirectories(D + 'dir');
    try
      WriteAdapterGguf(G, T, S, '', 'c', D + 'dir');
      Fail('no ELoraExport');
    except
      on E: ELoraExport do
      begin
        AssertEquals('cannot rename ' + D + 'dir.part to ' + D + 'dir', E.Message);
        AssertFalse(FileExists(D + 'dir.part'));
      end;
    end;
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-014 — an existing OUT is replaced. }
procedure TLoraExportTest.TestUT_LoraExport_014;
const
  MB: array[0..2] of Byte = (1, 2, 3);
  NB: array[0..2] of Byte = (4, 5, 6);
var
  D: string;
  G, H: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
  N1, N2: Int64;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    SaveBytes(D + 'm.gguf', MB);
    N1 := WriteAdapterGguf(G, T, S, '', 'c', D + 'm.gguf');
    SaveBytes(D + 'n.gguf', NB);
    N2 := WriteAdapterGguf(G, T, S, '', 'c', D + 'n.gguf');
    AssertEquals(N1, N2);
    AssertTrue(SameBytes(FileBytes(D + 'm.gguf'), FileBytes(D + 'n.gguf')));
    H := TGgufFile.Open(D + 'm.gguf');
    H.Free;
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-101 — success: BASE CKPT OUT. }
procedure TLoraExportTest.TestUT_LoraExport_101;
var
  D: string;
  G, H: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
  N: Int64;
  O, E: string;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    N := WriteAdapterGguf(G, T, S, '', 'c', D + 'ref.gguf');
    SaveCkpt(D + 'c', S, '');
    AssertEquals(0, RunCli([TinyPath, D + 'c', D + 'm.gguf'], O, E));
    AssertEquals(Format('exported 7 adapters (14 tensors, %d bytes) to %s', [N, D + 'm.gguf']), O);
    AssertEquals('', E);
    AssertTrue(SameBytes(FileBytes(D + 'm.gguf'), FileBytes(D + 'ref.gguf')));
    H := TGgufFile.Open(D + 'm.gguf');
    try
      CheckKeys(H, '', 'c', $41000000);
    finally
      H.Free;
    end;
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-102 — usage errors, exit 2. }
procedure TLoraExportTest.TestUT_LoraExport_102;
var
  A: array of string;
  O, E: string;
begin
  A := nil;
  AssertEquals(2, RunCli(A, O, E));
  AssertEquals('expected BASE CKPT OUT, got 0 arguments', E);
  AssertEquals('', O);
  AssertEquals(2, RunCli(['a', 'b'], O, E));
  AssertEquals('expected BASE CKPT OUT, got 2 arguments', E);
  AssertEquals('', O);
  AssertEquals(2, RunCli(['a', 'b', 'c', 'd'], O, E));
  AssertEquals('expected BASE CKPT OUT, got 4 arguments', E);
  AssertEquals('', O);
  AssertEquals(2, RunCli(['--frob', 'a', 'b', 'c'], O, E));
  AssertEquals('unknown option --frob', E);
  AssertEquals('', O);
  AssertEquals(2, RunCli(['a', 'b', 'c', '--base-sha256'], O, E));
  AssertEquals('--base-sha256: value missing', E);
  AssertEquals('', O);
  AssertEquals(2, RunCli(['--BASE-SHA256', 'x', 'a', 'b', 'c'], O, E));
  AssertEquals('unknown option --BASE-SHA256', E);
  AssertEquals('', O);
end;

{ UT-LoraExport-103 — no base; output is the base. }
procedure TLoraExportTest.TestUT_LoraExport_103;
var
  D: string;
  O, E: string;
  Cwd: string;
begin
  D := NewDir;
  AssertEquals(1, RunCli([TmpDir + 'none.gguf', D + 'c', D + 'm.gguf'], O, E));
  AssertEquals('no model file ' + TmpDir + 'none.gguf', E);
  AssertEquals('', O);
  AssertFalse(FileExists(D + 'm.gguf'));
  AssertEquals(1, RunCli([TinyPath, D + 'c', TinyPath], O, E));
  AssertEquals('the output must not be the base model', E);
  AssertEquals(1, RunCli([TinyPath, D + 'c', D + '../tiny.gguf'], O, E));
  AssertEquals('the output must not be the base model', E);
  Cwd := GetCurrentDir;
  SetCurrentDir(TmpDir);
  try
    AssertEquals(1, RunCli([TinyPath, D + 'c', 'tiny.gguf'], O, E));
    AssertEquals('the output must not be the base model', E);
    AssertEquals('', O);
  finally
    SetCurrentDir(Cwd);
  end;
  AssertFalse(FileExists(D + 'm.gguf'));
end;

{ UT-LoraExport-104 — an empty directory as the checkpoint. }
procedure TLoraExportTest.TestUT_LoraExport_104;
var
  D: string;
  O, E: string;
begin
  D := NewDir;
  AssertEquals(1, RunCli([TinyPath, D, D + 'm.gguf'], O, E));
  AssertEquals('not a checkpoint: ' + D, E);
  AssertEquals('', O);
  AssertFalse(FileExists(D + 'm.gguf'));
end;

{ UT-LoraExport-105 — the base's sha256 against the checkpoint's. }
procedure TLoraExportTest.TestUT_LoraExport_105;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
  O, E: string;
  Ha, Hb, Hu: string;
begin
  D := NewDir;
  Ha := StringOfChar('a', 64);
  Hb := StringOfChar('b', 64);
  Hu := StringOfChar('A', 64);
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    SaveCkpt(D + 'c', S, Ha);
    SaveCkpt(D + 'e', S, '');
    SaveBytes(D + 'sha256-' + Ha, FileBytes(TinyPath));
    SaveBytes(D + 'sha256-' + Hb, FileBytes(TinyPath));
    AssertEquals(1, RunCli(['--base-sha256', Hb, D + 'sha256-' + Ha, D + 'c', D + 'o1.gguf'], O, E));
    AssertEquals('the base model differs from the checkpoint''s: ' + D + 'c', E);
    AssertFalse(FileExists(D + 'o1.gguf'));
    AssertEquals(1, RunCli(['--base-sha256', Hu, D + 'sha256-' + Ha, D + 'c', D + 'o2.gguf'], O, E));
    AssertEquals('the base model differs from the checkpoint''s: ' + D + 'c', E);
    AssertFalse(FileExists(D + 'o2.gguf'));
    AssertEquals(1, RunCli([D + 'sha256-' + Hb, D + 'c', D + 'o3.gguf'], O, E));
    AssertEquals('the base model differs from the checkpoint''s: ' + D + 'c', E);
    AssertFalse(FileExists(D + 'o3.gguf'));
    AssertEquals(0, RunCli(['--base-sha256', Ha, D + 'sha256-' + Ha, D + 'c', D + 'o4.gguf'], O, E));
    AssertEquals('', E);
    AssertEquals(0, RunCli([D + 'sha256-' + Ha, D + 'c', D + 'o5.gguf'], O, E));
    AssertEquals('', E);
    AssertEquals(0, RunCli([TinyPath, D + 'c', D + 'o6.gguf'], O, E));
    AssertEquals('', E);
    AssertEquals(0, RunCli(['--base-sha256', Hb, TinyPath, D + 'e', D + 'o7.gguf'], O, E));
    AssertEquals('', E);
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-106 — qlora.base_sha256 of the CLI's check. }
procedure TLoraExportTest.TestUT_LoraExport_106;
var
  D: string;
  G: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
  O, E: string;
  Ha, Hb: string;

  procedure CheckSha(const AFile, AExpected: string);
  var
    H: TGgufFile;
  begin
    H := TGgufFile.Open(D + AFile);
    try
      AssertEquals(AExpected, H.KV[4].StrVal);
    finally
      H.Free;
    end;
  end;

begin
  D := NewDir;
  Ha := StringOfChar('a', 64);
  Hb := StringOfChar('b', 64);
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    SaveCkpt(D + 'c', S, Ha);
    SaveCkpt(D + 'e', S, '');
    SaveBytes(D + 'sha256-' + Ha, FileBytes(TinyPath));
    AssertEquals(0, RunCli(['--base-sha256', Ha, TinyPath, D + 'c', D + 'o4.gguf'], O, E));
    AssertEquals(0, RunCli([D + 'sha256-' + Ha, D + 'c', D + 'o5.gguf'], O, E));
    AssertEquals(0, RunCli([TinyPath, D + 'c', D + 'o6.gguf'], O, E));
    AssertEquals(0, RunCli(['--base-sha256', Hb, TinyPath, D + 'e', D + 'o7.gguf'], O, E));
    CheckSha('o4.gguf', Ha);
    CheckSha('o5.gguf', Ha);
    CheckSha('o6.gguf', '');
    CheckSha('o7.gguf', Hb);
  finally
    S.Free;
    G.Free;
  end;
end;

{ UT-LoraExport-107 — lora.ot missing at run time; trailing delimiter. }
procedure TLoraExportTest.TestUT_LoraExport_107;
var
  D: string;
  G, H: TGgufFile;
  T: TMergeTargets;
  S: TLoraSet;
  O, E: string;
begin
  D := NewDir;
  G := TGgufFile.Open(TinyPath);
  T := MergeTargets(G);
  S := NewSet(T, 6);
  try
    SaveCkpt(D + 'c', S, '');
    SaveBytes(D + 'keep.ot', [1]);
    RenameFile(D + 'c/lora.ot', D + 'keep.ot');
    AssertEquals(1, RunCli([TinyPath, D + 'c', D + 'm.gguf'], O, E));
    AssertEquals('open file failed because of errno 2 on fopen: No such file or directory, file path: ' + D + 'c/lora.ot', E);
    AssertEquals('', O);
    AssertFalse(FileExists(D + 'm.gguf'));
    RenameFile(D + 'keep.ot', D + 'c/lora.ot');
    AssertEquals(0, RunCli([TinyPath, D + 'c/', D + 'm.gguf'], O, E));
    H := TGgufFile.Open(D + 'm.gguf');
    try
      AssertEquals('c', H.KV[5].StrVal);
    finally
      H.Free;
    end;
  finally
    S.Free;
    G.Free;
  end;
end;

var
  App: TTestRunner;
begin
  TmpDir := GetTempDir + 'loraexport-ut-' + IntToStr(GetProcessID) + PathDelim;
  ForceDirectories(TmpDir);
  TinyPath := TmpDir + 'tiny.gguf';
  NextNPath := TmpDir + 'nextn.gguf';
  WriteTinyQwenModel(TinyPath, 5, thTied, False);
  RegisterTest(TLoraExportTest);
  App := TTestRunner.Create(nil);
  App.Initialize;
  App.Title := 'LoraExport UT';
  App.Run;
  App.Free;
end.
