(* ITa driver of T23: run through tests/ita/T23-run.sh.
  Usage: export_check MODEL ADAPTER CKPT PROMPTS.jsonl LORA.jsonl BASE.jsonl
  ADAPTER: qlora_export MODEL CKPT ADAPTER; PROMPTS: the prompts of
  work/oracle/T11; LORA.jsonl / BASE.jsonl: the top 20 of the bundled
  llama-server on the all-F32 copy of MODEL with and without --lora ADAPTER
  (work/oracle/T18/make-oracle.bb). Prints one line per case:
  case<TAB>value<TAB>limit<TAB>note; OK is decided by the runner (value <=
  limit). Cases 001 (exit code) and 003 (the server's log line) are the
  runner's. *)
program export_check;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, Math, fpjson, jsonparser, Tch, GgufFile, QwenTokenizer, QwenModel, Lora,
  Checkpoint, GgufMerge;

type
  TPrompt = record
    Id: string;
    Tokens: TTokenArray;
  end;
  TTop = record
    Id: string;
    TopIds: array of Int64;
    TopLp: array of Double;
  end;
  TTops = array of TTop;

var
  Prompts: array of TPrompt;
  Tok: TQwenTokenizer;

procedure Emit(const ACase: string; AValue, ALimit: Double; const ANote: string);
begin
  WriteLn(ACase, #9, Format('%.3E', [AValue]), #9, Format('%.3E', [ALimit]), #9, ANote);
end;

procedure LoadPrompts(const APath: string);
var
  L: TStringList;
  I, J: Integer;
  O: TJSONObject;
  A: TJSONArray;
begin
  L := TStringList.Create;
  try
    L.LoadFromFile(APath);
    for I := 0 to L.Count - 1 do
    begin
      if Trim(L[I]) = '' then
        Continue;
      O := GetJSON(L[I], False) as TJSONObject;
      try
        SetLength(Prompts, Length(Prompts) + 1);
        with Prompts[High(Prompts)] do
        begin
          Id := O.Strings['id'];
          if O.Find('tokens') <> nil then
          begin
            A := O.Arrays['tokens'];
            SetLength(Tokens, A.Count);
            for J := 0 to A.Count - 1 do
              Tokens[J] := A.Integers[J];
          end
          else
            Tokens := Tok.Encode(O.Strings['text']);
        end;
      finally
        O.Free;
      end;
    end;
  finally
    L.Free;
  end;
end;

function LoadTops(const APath: string): TTops;
var
  L: TStringList;
  I, J: Integer;
  O: TJSONObject;
  A: TJSONArray;
begin
  Result := nil;
  L := TStringList.Create;
  try
    L.LoadFromFile(APath);
    for I := 0 to L.Count - 1 do
    begin
      if Trim(L[I]) = '' then
        Continue;
      O := GetJSON(L[I], False) as TJSONObject;
      try
        SetLength(Result, Length(Result) + 1);
        with Result[High(Result)] do
        begin
          Id := O.Strings['id'];
          A := O.Arrays['top'];
          SetLength(TopIds, A.Count);
          SetLength(TopLp, A.Count);
          for J := 0 to A.Count - 1 do
          begin
            TopIds[J] := A.Objects[J].Int64s['id'];
            TopLp[J] := A.Objects[J].Floats['logprob'];
          end;
        end;
      finally
        O.Free;
      end;
    end;
  finally
    L.Free;
  end;
end;

function LastLogProbs(M: TQwenModel; const T: TTokenArray): TTensor;
var
  NG: IInterface;
begin
  NG := NoGradGuard;
  Result := M.Logits(M.Trunk(M.Embed(T))).select(0, Length(T) - 1).log_softmax(-1);
end;

{ The worst (over the prompts) mean |Δ logprob| over the 10 best tokens of
  the server's list, Pascal's M against ATops; a prompt without a server
  line counts 99. }
function WorstMean(M: TQwenModel; const ATops: TTops): Double;
var
  I, J, K: Integer;
  L: TTensor;
  Sum: Double;
begin
  Result := 0;
  for I := 0 to High(Prompts) do
  begin
    K := -1;
    for J := 0 to High(ATops) do
      if ATops[J].Id = Prompts[I].Id then
        K := J;
    if K < 0 then
    begin
      Result := Max(Result, 99);
      Continue;
    end;
    L := LastLogProbs(M, Prompts[I].Tokens);
    Sum := 0;
    for J := 0 to 9 do
      Sum := Sum + Abs(L.select(0, ATops[K].TopIds[J]).DoubleValue([]) - ATops[K].TopLp[J]);
    Result := Max(Result, Sum / 10);
  end;
end;

{ The prompts whose server top-1 differs from Pascal's although Pascal's
  margin between its best two tokens exceeds 0.5. }
function Top1Misses(M: TQwenModel; const ATops: TTops): Integer;
var
  I, J, K: Integer;
  L, V: TTensor;
  Idx: TInt64Array;
  Margin: Double;
begin
  Result := 0;
  for I := 0 to High(Prompts) do
  begin
    K := -1;
    for J := 0 to High(ATops) do
      if ATops[J].Id = Prompts[I].Id then
        K := J;
    if K < 0 then
    begin
      Inc(Result);
      Continue;
    end;
    L := LastLogProbs(M, Prompts[I].Tokens);
    Idx := L.argsort(0, True).narrow(0, 0, 2).ToInt64Array;
    V := L;
    Margin := V.select(0, Idx[0]).DoubleValue([]) - V.select(0, Idx[1]).DoubleValue([]);
    if (Idx[0] <> ATops[K].TopIds[0]) and (Margin > 0.5) then
      Inc(Result);
  end;
end;

function FloatBytes(const A: TSingleArray): TBytes;
begin
  Result := nil;
  SetLength(Result, Length(A) * 4);
  if Length(A) > 0 then
    Move(A[0], Result[0], Length(Result));
end;

{ The largest |difference| between the adapter file's tensors and the
  checkpoint's pairs (A and B as floats); 99 per tensor missing, of another
  type or another size. }
procedure CaseTensors(const AAdapter, ACkpt: string; AGgufBase: TGgufFile);
var
  T: TMergeTargets;
  S: TLoraSet;
  St: TRunState;
  H: TGgufFile;
  I, J, K, Ti: Integer;
  Bytes: TBytes;
  Want: TSingleArray;
  Got: Single;
  Worst: Double;
  Bad: Integer;
  Which: array[0..1] of string;
begin
  St := ReadRunState(ACkpt);
  T := MergeTargets(AGgufBase);
  S := LoadAdapters(T, ACkpt, St);
  H := TGgufFile.Open(AAdapter);
  Worst := 0;
  Bad := 0;
  Which[0] := '.weight.lora_a';
  Which[1] := '.weight.lora_b';
  try
    if H.TensorCount <> 2 * Length(T) then
      Inc(Bad);
    for I := 0 to High(T) do
      for J := 0 to 1 do
      begin
        Ti := H.FindTensor(T[I].Name + Which[J]);
        if J = 0 then
          Want := S.Find(T[I].Name).A.ToSingleArray
        else
          Want := S.Find(T[I].Name).B.ToSingleArray;
        if (Ti < 0) or (H.Tensor[Ti].TType <> 0) or (H.Tensor[Ti].NBytes <> QWord(Length(Want)) * 4) then
        begin
          Inc(Bad);
          Continue;
        end;
        H.ReadTensorBytes(Ti, Bytes);
        for K := 0 to High(Want) do
        begin
          Move(Bytes[K * 4], Got, 4);
          Worst := Max(Worst, Abs(Double(Got) - Want[K]));
        end;
      end;
  finally
    H.Free;
    S.Free;
  end;
  Emit('ITa-T23-002', Worst + Bad * 99, 0,
    Format('%d adapters: max |file tensor - lora.ot| over A and B (+ 99 per tensor missing, not F32 or of another size)', [Length(T)]));
end;

var
  GB: TGgufFile;
  M0, MA: TQwenModel;
  SA: TLoraSet;
  St: TRunState;
  LoraTops, BaseTops: TTops;
  CkptDir: string;
  W: Double;
  N: Integer;
begin
  if ParamCount <> 6 then
  begin
    WriteLn(StdErr, 'usage: export_check MODEL ADAPTER CKPT PROMPTS.jsonl LORA.jsonl BASE.jsonl');
    Halt(2);
  end;
  CkptDir := IncludeTrailingPathDelimiter(ParamStr(3));
  GB := TGgufFile.Open(ParamStr(1));
  Tok := TQwenTokenizer.Create(GB);
  LoadPrompts(ParamStr(4));
  LoraTops := LoadTops(ParamStr(5));
  BaseTops := LoadTops(ParamStr(6));
  CaseTensors(ParamStr(2), CkptDir, GB);
  St := ReadRunState(CkptDir);
  M0 := TQwenModel.Load(GB, TDevice.Cpu, TDevice.Cpu, 0);
  MA := TQwenModel.Load(GB, TDevice.Cpu, TDevice.Cpu, 0);
  SA := TLoraSet.Create(St.Rank, St.Scale);
  MA.AttachLora(SA);
  SA.Load(CkptDir + 'lora.ot');
  W := WorstMean(MA, LoraTops);
  Emit('ITa-T23-004', W, 0.02,
    Format('%d prompts: max over prompts of the mean |Δ logprob| over the server''s top 10, llama-server with --lora against Pascal with the adapter', [Length(Prompts)]));
  W := WorstMean(M0, BaseTops);
  Emit('ITa-T23-005', W, 0.02,
    Format('%d prompts: the same without --lora against Pascal without the adapter', [Length(Prompts)]));
  N := Top1Misses(MA, LoraTops);
  Emit('ITa-T23-006', N, 0,
    'prompts whose top-1 differs between llama-server with --lora and Pascal with the adapter although Pascal''s margin exceeds 0.5 (count)');
end.
