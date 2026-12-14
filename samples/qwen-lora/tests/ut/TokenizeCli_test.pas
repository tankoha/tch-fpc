{ UT program of T05: the rows UT-TokenizeCli-001.. (stage 3, T05b3: RunTokenizeCLI) of
  tests/ut/cases/TokenizeCli.cases.md.
  Expected values are those of tasks/T05-facts.md; the vocabulary and the
  small GGUF come from tests/ut/TokenizerFixture.pas (harness owner's
  fixture, no model file needed). Every test that writes files uses Dir
  (fresh per test, removed by TearDown).
  Invoked with `--all --format=plain` (see .sdlc/ut-coverage.sh).

  Skeleton by the harness owner; the test methods are written in T05b. }
program TokenizeCli_test;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, QwenTokenizer, TokenizeCli, TokenizerFixture,
  fpcunit, testregistry, consoletestrunner;

type
  TTokenizeCliTest = class(TTestCase)
  private
    FDir: string;
    FO, FE: TStringList;
  protected
    function Go(const AArgs: array of string): Integer;
    procedure Files(const ARef, AData: RawByteString);
    procedure Usage(const AArgs: array of string);
    function Sum(AN, AF, AM, AX, AY: Integer): string;
    function Dp: string;
    procedure Bad(const ARef, AData, AMsg: string; AOutLines: Integer = 0);
    procedure SetUp; override;
    procedure TearDown; override;
  public
    property Dir: string read FDir;
  published
    { T05b adds the methods TestUT_..._NNN here, one per row. }
    procedure TestUT_TokenizeCli_001;
    procedure TestUT_TokenizeCli_002;
    procedure TestUT_TokenizeCli_003;
    procedure TestUT_TokenizeCli_004;
    procedure TestUT_TokenizeCli_005;
    procedure TestUT_TokenizeCli_006;
    procedure TestUT_TokenizeCli_007;
    procedure TestUT_TokenizeCli_008;
    procedure TestUT_TokenizeCli_009;
    procedure TestUT_TokenizeCli_010;
    procedure TestUT_TokenizeCli_011;
    procedure TestUT_TokenizeCli_012;
    procedure TestUT_TokenizeCli_013;
    procedure TestUT_TokenizeCli_014;
    procedure TestUT_TokenizeCli_015;
    procedure TestUT_TokenizeCli_016;
    procedure TestUT_TokenizeCli_017;
    procedure TestUT_TokenizeCli_018;
    procedure TestUT_TokenizeCli_019;
    procedure TestUT_TokenizeCli_020;
    procedure TestUT_TokenizeCli_021;
    procedure TestUT_TokenizeCli_022;
    procedure TestUT_TokenizeCli_023;
    procedure TestUT_TokenizeCli_024;
    procedure TestUT_TokenizeCli_025;
    procedure TestUT_TokenizeCli_026;
    procedure TestUT_TokenizeCli_027;
    procedure TestUT_TokenizeCli_028;
    procedure TestUT_TokenizeCli_029;
    procedure TestUT_TokenizeCli_030;
    procedure TestUT_TokenizeCli_031;
    procedure TestUT_TokenizeCli_032;
    procedure TestUT_TokenizeCli_033;
    procedure TestUT_TokenizeCli_034;
    procedure TestUT_TokenizeCli_035;
    procedure TestUT_TokenizeCli_036;
    procedure TestUT_TokenizeCli_037;
    procedure TestUT_TokenizeCli_038;
    procedure TestUT_TokenizeCli_039;
    procedure TestUT_TokenizeCli_040;
    procedure TestUT_TokenizeCli_041;
    procedure TestUT_TokenizeCli_042;
    procedure TestUT_TokenizeCli_043;
    procedure TestUT_TokenizeCli_044;
    procedure TestUT_TokenizeCli_045;
    procedure TestUT_TokenizeCli_046;
    procedure TestUT_TokenizeCli_047;
    procedure TestUT_TokenizeCli_048;
    procedure TestUT_TokenizeCli_049;
    procedure TestUT_TokenizeCli_050;
    procedure TestUT_TokenizeCli_051;
    procedure TestUT_TokenizeCli_052;
    procedure TestUT_TokenizeCli_053;
    procedure TestUT_TokenizeCli_054;
    procedure TestUT_TokenizeCli_055;
    procedure TestUT_TokenizeCli_056;
    procedure TestUT_TokenizeCli_057;
    procedure TestUT_TokenizeCli_058;
    procedure TestUT_TokenizeCli_059;
    procedure TestUT_TokenizeCli_060;
    procedure TestUT_TokenizeCli_061;
    procedure TestUT_TokenizeCli_062;
    procedure TestUT_TokenizeCli_063;
    procedure TestUT_TokenizeCli_064;
    procedure TestUT_TokenizeCli_065;
    procedure TestUT_TokenizeCli_066;
    procedure TestUT_TokenizeCli_067;
    procedure TestUT_TokenizeCli_068;
    procedure TestUT_TokenizeCli_069;
  end;

var
  DirSeq: Integer = 0;

procedure TTokenizeCliTest.SetUp;
begin
  Inc(DirSeq);
  FO := TStringList.Create;
  FE := TStringList.Create;
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('t05-ut-%d-%d', [GetProcessID, DirSeq]);
  ForceDirectories(FDir);
end;

procedure TTokenizeCliTest.TearDown;
var
  SR: TSearchRec;
begin
  FO.Free;
  FE.Free;
  if FindFirst(IncludeTrailingPathDelimiter(FDir) + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
        DeleteFile(IncludeTrailingPathDelimiter(FDir) + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(FDir);
end;

{ --------- test implementations --------- }
procedure TTokenizeCliTest.TestUT_TokenizeCli_001;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', 'hello world<|im_end|>');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 0, RunTokenizeCLI([Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out lines', 1, O.Count);
    AssertEquals('out', '259 264 267', O[0]);
    AssertEquals('err', 0, E.Count);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_002;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', '');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 0, RunTokenizeCLI([Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out lines', 1, O.Count);
    AssertEquals('out', '', O[0]);
    AssertEquals('err', 0, E.Count);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_003;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', '{"id":"a","text":"hello"}' + #10 + '{"text":"aaa"}' + #10 + #10 + '{"id":"c","text":"<' + 'think>x"}' + #13);
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 0, RunTokenizeCLI(['--jsonl', Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out lines', 3, O.Count);
    AssertEquals('out1', 'a' + #9 + '259', O[0]);
    AssertEquals('out2', '2' + #9 + '265 97', O[1]);
    AssertEquals('out3', 'c' + #9 + '268 120', O[2]);
    AssertEquals('err', 0, E.Count);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_004;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', '{"text":"é あ"}');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 0, RunTokenizeCLI(['--jsonl', Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out lines', 1, O.Count);
    AssertEquals('out', '1' + #9 + '195 169 32 227 129 130', O[0]);
    AssertEquals('err', 0, E.Count);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_005;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', '{"text":"' + #$C3#$A9 + ' ' + #$E3#$81#$82 + '"}');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 0, RunTokenizeCLI(['--jsonl', Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out lines', 1, O.Count);
    AssertEquals('out', '1' + #9 + '195 169 32 227 129 130', O[0]);
    AssertEquals('err', 0, E.Count);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_006;
var
  O, E: TStringList;
begin
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 2, RunTokenizeCLI([], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 2, E.Count);
    AssertEquals('err', 'Usage: qlora_tokenize [--jsonl] MODEL FILE', E[0]);
    AssertEquals('err2', '       qlora_tokenize --check REF MODEL DATA...', E[1]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_007;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 2, RunTokenizeCLI([Dir + '/tiny.gguf'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 2, E.Count);
    AssertEquals('err', 'Usage: qlora_tokenize [--jsonl] MODEL FILE', E[0]);
    AssertEquals('err2', '       qlora_tokenize --check REF MODEL DATA...', E[1]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_008;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', 'hello');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 2, RunTokenizeCLI([Dir + '/tiny.gguf', Dir + '/a.txt', 'x'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 2, E.Count);
    AssertEquals('err', 'Usage: qlora_tokenize [--jsonl] MODEL FILE', E[0]);
    AssertEquals('err2', '       qlora_tokenize --check REF MODEL DATA...', E[1]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_009;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', 'hello');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 2, RunTokenizeCLI(['--x', Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 2, E.Count);
    AssertEquals('err', 'Usage: qlora_tokenize [--jsonl] MODEL FILE', E[0]);
    AssertEquals('err2', '       qlora_tokenize --check REF MODEL DATA...', E[1]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_010;
var
  O, E: TStringList;
begin
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI([Dir + '/missing.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertTrue('err prefix', Pos('qlora_tokenize: ', E[0]) = 1);
    AssertTrue('err path', Pos(Dir + '/missing.gguf', E[0]) > 0);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_011;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI([Dir + '/tiny.gguf', Dir + '/missing.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertTrue('err path', Pos(Dir + '/missing.txt', E[0]) > 0);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_012;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/m.gguf', 'llama');
  WriteBytes(Dir + '/a.txt', 'hello');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI([Dir + '/m.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertEquals('err', 'qlora_tokenize: tokenizer: model llama, expected gpt2', E[0]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_013;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/m.gguf', 'gpt2', 'llama3');
  WriteBytes(Dir + '/a.txt', 'hello');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI([Dir + '/m.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertEquals('err', 'qlora_tokenize: tokenizer: pre llama3, expected qwen35', E[0]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_014;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/m.gguf', 'gpt2', 'qwen35', 'tokenizer.ggml.merges');
  WriteBytes(Dir + '/a.txt', 'hello');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI([Dir + '/m.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertEquals('err', 'qlora_tokenize: tokenizer: key tokenizer.ggml.merges missing', E[0]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_015;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', '{"text":"x"}' + #10 + 'not json');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI(['--jsonl', Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out lines', 1, O.Count);
    AssertEquals('out', '1' + #9 + '120', O[0]);
    AssertEquals('err lines', 1, E.Count);
    AssertTrue('err prefix', Pos('qlora_tokenize: line 2: not JSON (', E[0]) = 1);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_016;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', '{"text": 5}');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI(['--jsonl', Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertEquals('err', 'qlora_tokenize: line 1: no string "text"', E[0]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_017;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', '["text"]');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI(['--jsonl', Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertEquals('err', 'qlora_tokenize: line 1: no string "text"', E[0]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_018;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', 'ok' + #$FF);
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 1, RunTokenizeCLI([Dir + '/tiny.gguf', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 1, E.Count);
    AssertEquals('err', 'qlora_tokenize: invalid UTF-8 at byte 3', E[0]);
  finally
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_019;
var
  O, E: TStringList;
  OldDir: string;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', 'hello world<|im_end|>');
  O := TStringList.Create;
  E := TStringList.Create;
  OldDir := GetCurrentDir;
  try
    SetCurrentDir(Dir);
    AssertEquals('exit', 0, RunTokenizeCLI(['tiny.gguf', 'a.txt'], O, E));
    AssertEquals('out lines', 1, O.Count);
    AssertEquals('out', '259 264 267', O[0]);
    AssertEquals('err', 0, E.Count);
  finally
    SetCurrentDir(OldDir);
    O.Free;
    E.Free;
  end;
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_020;
var
  O, E: TStringList;
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/a.txt', 'hello');
  O := TStringList.Create;
  E := TStringList.Create;
  try
    AssertEquals('exit', 2, RunTokenizeCLI(['-x', Dir + '/a.txt'], O, E));
    AssertEquals('out', 0, O.Count);
    AssertEquals('err lines', 2, E.Count);
    AssertEquals('err', 'Usage: qlora_tokenize [--jsonl] MODEL FILE', E[0]);
    AssertEquals('err2', '       qlora_tokenize --check REF MODEL DATA...', E[1]);
  finally
    O.Free;
    E.Free;
  end;
end;

{ --------- T28: --check --------- }
const
  LF = #10;
  U1 = 'Usage: qlora_tokenize [--jsonl] MODEL FILE';
  U2 = '       qlora_tokenize --check REF MODEL DATA...';

{ A REF line and a DATA line; P and A of RL are token id lists. }
function RL(const AId, AP, AA: string): string;
begin
  Result := '{"id":"' + AId + '","prompt":[' + AP + '],"answer":[' + AA + ']}';
end;

function DL(const AId, AP, AA: string): string;
begin
  Result := '{"id":"' + AId + '","prompt":"' + AP + '","answer":"' + AA + '"}';
end;

function TTokenizeCliTest.Go(const AArgs: array of string): Integer;
begin
  FO.Clear;
  FE.Clear;
  Result := RunTokenizeCLI(AArgs, FO, FE);
end;

{ tiny.gguf, ref.jsonl and d.jsonl in Dir. }
procedure TTokenizeCliTest.Files(const ARef, AData: RawByteString);
begin
  WriteTinyGguf(Dir + '/tiny.gguf');
  WriteBytes(Dir + '/ref.jsonl', ARef);
  WriteBytes(Dir + '/d.jsonl', AData);
end;

function TTokenizeCliTest.Dp: string;
begin
  Result := Dir + '/d.jsonl';
end;

function TTokenizeCliTest.Sum(AN, AF, AM, AX, AY: Integer): string;
begin
  Result := Format('checked %d records in %d files: %d match, %d mismatch, %d no reference',
    [AN, AF, AM, AX, AY]);
end;

procedure TTokenizeCliTest.Usage(const AArgs: array of string);
begin
  AssertEquals('exit', 2, Go(AArgs));
  AssertEquals('out', 0, FO.Count);
  AssertEquals('err lines', 2, FE.Count);
  AssertEquals('err1', U1, FE[0]);
  AssertEquals('err2', U2, FE[1]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_021;
begin
  Files(RL('a', '259', '120'), '{"id":"a","prompt":"hello","answer":"x","dialect":"k"}');
  AssertEquals('exit', 0, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('summary', Sum(1, 1, 1, 0, 0), FO[0]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_022;
begin
  Files(RL('a', '260', '120'), DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'prompt', FO[0]);
  AssertEquals('summary', Sum(1, 1, 0, 1, 0), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_023;
begin
  Files(RL('a', '259', '121'), DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'answer', FO[0]);
  AssertEquals('summary', Sum(1, 1, 0, 1, 0), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_024;
begin
  Files(RL('a', '260', '121') + LF + RL('b', '259,1', '120') + LF + RL('c', '259', ''),
    DL('a', 'hello', 'x') + LF + DL('b', 'hello', 'x') + LF + DL('c', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 4, FO.Count);
  AssertEquals('a', Dp + #9 + 'a' + #9 + 'prompt+answer', FO[0]);
  AssertEquals('b', Dp + #9 + 'b' + #9 + 'prompt', FO[1]);
  AssertEquals('c', Dp + #9 + 'c' + #9 + 'answer', FO[2]);
  AssertEquals('summary', Sum(3, 1, 0, 3, 0), FO[3]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_025;
begin
  Files(RL('a', '259', '120'), DL('b', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'b' + #9 + 'no reference', FO[0]);
  AssertEquals('summary', Sum(1, 1, 0, 0, 1), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_026;
begin
  Files(RL('a', '259', '120') + LF + RL('a', '260', '121'), DL('a', 'hello', 'x'));
  AssertEquals('exit', 0, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('summary', Sum(1, 1, 1, 0, 0), FO[0]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_027;
begin
  Files(RL('a', '260', '120') + LF + RL('a', '259', '120'), DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'prompt', FO[0]);
  AssertEquals('summary', Sum(1, 1, 0, 1, 0), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_028;
begin
  Files(RL('a', '259', '120') + LF + RL('b', '259', '120'), DL('a', 'hello', 'x'));
  WriteBytes(Dir + '/d2.jsonl', DL('b', 'hello', 'xx') + LF + DL('c', 'hello', 'x') + LF);
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp, Dir + '/d2.jsonl']));
  AssertEquals('out lines', 3, FO.Count);
  AssertEquals('b', Dir + '/d2.jsonl' + #9 + 'b' + #9 + 'answer', FO[0]);
  AssertEquals('c', Dir + '/d2.jsonl' + #9 + 'c' + #9 + 'no reference', FO[1]);
  AssertEquals('summary', Sum(3, 2, 1, 1, 1), FO[2]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_029;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x') + LF + DL('a', 'x', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'prompt', FO[0]);
  AssertEquals('summary', Sum(2, 1, 1, 1, 0), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_030;
begin
  Files(LF + RL('a', '259', '120') + LF + LF + RL('b', '259', '120') + LF + LF,
    LF + DL('a', 'hello', 'x') + LF + LF + DL('b', 'hello', 'x') + LF + LF);
  AssertEquals('exit', 0, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('summary', Sum(2, 1, 2, 0, 0), FO[0]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_031;
begin
  Files(RL('a', '259', '120') + #13#10 + RL('b', '259', '120') + #13#10,
    DL('a', 'hello', 'x') + #13#10 + DL('b', 'hello', 'xx') + #13#10);
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'b' + #9 + 'answer', FO[0]);
  AssertEquals('summary', Sum(2, 1, 1, 1, 0), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_032;
begin
  Files(RL('a', '259', '120'), '');
  AssertEquals('exit', 0, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('summary', Sum(0, 1, 0, 0, 0), FO[0]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_033;
begin
  Files('', DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'no reference', FO[0]);
  AssertEquals('summary', Sum(1, 1, 0, 0, 1), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_034;
begin
  Files(RL('a', '259', '120') + LF + RL('b', '259', '120') + LF + RL('d', '259', '120') + LF + RL('e', '120', '120'),
    DL('a', 'hello', 'x') + LF + DL('b', 'hello', 'xx') + LF + DL('c', 'hello', 'x') + LF +
    DL('d', 'hello', 'x') + LF + DL('e', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 4, FO.Count);
  AssertEquals('b', Dp + #9 + 'b' + #9 + 'answer', FO[0]);
  AssertEquals('c', Dp + #9 + 'c' + #9 + 'no reference', FO[1]);
  AssertEquals('e', Dp + #9 + 'e' + #9 + 'prompt', FO[2]);
  AssertEquals('summary', Sum(5, 1, 2, 2, 1), FO[3]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_035;
begin
  Files(RL('A', '259', '120'), DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'no reference', FO[0]);
  AssertEquals('summary', Sum(1, 1, 0, 0, 1), FO[1]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_036;
begin
  Usage(['--check']);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_037;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  Usage(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf']);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_038;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  Usage(['--jsonl', '--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_039;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  Usage(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp, '-x']);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_040;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  Usage(['--check', '-x', Dir + '/tiny.gguf', Dp]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_041;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  Usage(['--check', Dir + '/ref.jsonl', '-x', Dp]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_042;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  Usage([Dir + '/tiny.gguf', '--check', Dir + '/ref.jsonl', Dp]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_043;
begin
  Files('', DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/missing.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out', 0, FO.Count);
  AssertEquals('err lines', 1, FE.Count);
  AssertTrue('err prefix', Pos('qlora_tokenize: ', FE[0]) = 1);
  AssertTrue('err path', Pos(Dir + '/missing.jsonl', FE[0]) > 0);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_044;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/missing.gguf', Dp]));
  AssertEquals('out', 0, FO.Count);
  AssertEquals('err lines', 1, FE.Count);
  AssertTrue('err prefix', Pos('qlora_tokenize: ', FE[0]) = 1);
  AssertTrue('err path', Pos(Dir + '/missing.gguf', FE[0]) > 0);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_045;
begin
  Files(RL('a', '260', '120'), DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp, Dir + '/d2.jsonl']));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'prompt', FO[0]);
  AssertEquals('err lines', 1, FE.Count);
  AssertTrue('err prefix', Pos('qlora_tokenize: ', FE[0]) = 1);
  AssertTrue('err path', Pos(Dir + '/d2.jsonl', FE[0]) > 0);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_046;
begin
  Files(LF + 'not json', DL('a', 'hello', 'x'));
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out', 0, FO.Count);
  AssertEquals('err lines', 1, FE.Count);
  AssertTrue('err', Pos('qlora_tokenize: REF line 2: not JSON (', FE[0]) = 1);
end;

{ Files, then --check with exit 1, AOutLines lines on stdout (no summary) and
  the one error line `qlora_tokenize: ` + AMsg. }
procedure TTokenizeCliTest.Bad(const ARef, AData, AMsg: string; AOutLines: Integer);
begin
  Files(ARef, AData);
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', AOutLines, FO.Count);
  AssertEquals('err lines', 1, FE.Count);
  AssertEquals('err', 'qlora_tokenize: ' + AMsg, FE[0]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_047;
begin
  Bad('[1]', DL('a', 'hello', 'x'), 'REF line 1: not an object');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_048;
begin
  Bad('{"prompt":[1],"answer":[2]}', DL('a', 'hello', 'x'), 'REF line 1: no string "id"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_049;
begin
  Bad('{"id":5,"prompt":[1],"answer":[2]}', DL('a', 'hello', 'x'), 'REF line 1: no string "id"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_050;
begin
  Bad(RL('a', '259', '120') + LF + '{"id":"b","answer":[2]}', DL('a', 'hello', 'x'),
    'REF line 2: no integer array "prompt"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_051;
begin
  Bad('{"id":"a","prompt":[1,"x"],"answer":[2]}', DL('a', 'hello', 'x'),
    'REF line 1: no integer array "prompt"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_052;
begin
  Bad('{"id":"a","prompt":[1.5],"answer":[2]}', DL('a', 'hello', 'x'),
    'REF line 1: no integer array "prompt"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_053;
begin
  Bad('{"id":"a","prompt":[1]}', DL('a', 'hello', 'x'), 'REF line 1: no integer array "answer"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_054;
begin
  Bad('{"id":"a","prompt":[1],"answer":"x"}', DL('a', 'hello', 'x'),
    'REF line 1: no integer array "answer"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_055;
begin
  Files(RL('a', '260', '120'), DL('a', 'hello', 'x') + LF + 'not json');
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'prompt', FO[0]);
  AssertEquals('err lines', 1, FE.Count);
  AssertTrue('err', Pos('qlora_tokenize: ' + Dp + ' line 2: not JSON (', FE[0]) = 1);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_056;
begin
  Bad(RL('a', '259', '120'), '"a"', Dp + ' line 1: not an object');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_057;
begin
  Bad(RL('a', '259', '120'), '{"prompt":"hello","answer":"x"}', Dp + ' line 1: no string "id"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_058;
begin
  Bad(RL('a', '259', '120'), '{"id":7,"prompt":"hello","answer":"x"}', Dp + ' line 1: no string "id"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_059;
begin
  Bad(RL('a', '259', '120'), '{"id":"a","answer":"x"}', Dp + ' line 1: no string "prompt"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_060;
begin
  Bad(RL('a', '259', '120'), '{"id":"a","prompt":5,"answer":"x"}', Dp + ' line 1: no string "prompt"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_061;
begin
  Bad(RL('a', '259', '120'), '{"id":"a","prompt":"hello"}', Dp + ' line 1: no string "answer"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_062;
begin
  Bad(RL('a', '259', '120'), '{"id":"a","prompt":"hello","answer":[1]}', Dp + ' line 1: no string "answer"');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_063;
begin
  Bad(RL('a', '260', '120') + LF + RL('b', '259', '120'),
    DL('a', 'hello', 'x') + LF + DL('b', 'ok' + #$FF, 'x'), 'invalid UTF-8 at byte 3', 1);
  AssertEquals('line', Dp + #9 + 'a' + #9 + 'prompt', FO[0]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_064;
begin
  Bad(RL('a', '259', '120'), DL('a', 'hello', 'ok' + #$FF), 'invalid UTF-8 at byte 3');
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_065;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'x'));
  WriteTinyGguf(Dir + '/tiny.gguf', 'llama');
  AssertEquals('exit', 1, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out', 0, FO.Count);
  AssertEquals('err lines', 1, FE.Count);
  AssertEquals('err', 'qlora_tokenize: tokenizer: model llama, expected gpt2', FE[0]);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_066;
var
  OldDir: string;
begin
  Files(RL('a', '259', '120'), DL('a', 'hello', 'xx'));
  OldDir := GetCurrentDir;
  try
    SetCurrentDir(Dir);
    AssertEquals('exit', 1, Go(['--check', 'ref.jsonl', 'tiny.gguf', 'd.jsonl']));
  finally
    SetCurrentDir(OldDir);
  end;
  AssertEquals('out lines', 2, FO.Count);
  AssertEquals('line', 'd.jsonl' + #9 + 'a' + #9 + 'answer', FO[0]);
  AssertEquals('summary', Sum(1, 1, 0, 1, 0), FO[1]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_067;
var
  OldDir: string;
begin
  Files(RL('a', '259', '120'), '');
  ForceDirectories(Dir + '/sub');
  WriteBytes(Dir + '/sub/d.jsonl', DL('a', 'hello', 'x'));
  OldDir := GetCurrentDir;
  try
    SetCurrentDir(Dir);
    AssertEquals('exit', 0, Go(['--check', './ref.jsonl', './tiny.gguf', 'sub/d.jsonl']));
  finally
    SetCurrentDir(OldDir);
    DeleteFile(Dir + '/sub/d.jsonl');
    RemoveDir(Dir + '/sub');
  end;
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('summary', Sum(1, 1, 1, 0, 0), FO[0]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_068;
begin
  Files(RL('a', '259,264,267', '195,169,32,227,129,130') + LF + RL('b', '268,120', '195,169,32,227,129,130'),
    DL('a', 'hello world<|im_end|>', #$C3#$A9 + ' ' + #$E3#$81#$82) + LF +
    DL('b', '<' + 'think>x', 'é あ'));
  AssertEquals('exit', 0, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('summary', Sum(2, 1, 2, 0, 0), FO[0]);
  AssertEquals('err', 0, FE.Count);
end;

procedure TTokenizeCliTest.TestUT_TokenizeCli_069;
begin
  Files(RL('a', '97,10,98', '195,169,32,227,129,130'),
    '{"id":"a","prompt":"a\nb","answer":"é あ"}');
  AssertEquals('exit', 0, Go(['--check', Dir + '/ref.jsonl', Dir + '/tiny.gguf', Dp]));
  AssertEquals('out lines', 1, FO.Count);
  AssertEquals('summary', Sum(1, 1, 1, 0, 0), FO[0]);
  AssertEquals('err', 0, FE.Count);
end;

var
  App: TTestRunner;
begin
  RegisterTest(TTokenizeCliTest);
  App := TTestRunner.Create(nil);
  App.Initialize;
  App.Title := 'TokenizeCli UT';
  App.Run;
  App.Free;
end.
