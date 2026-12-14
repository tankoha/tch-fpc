# tch-fpc 設計

（[DESIGN.md](DESIGN.md) の日本語訳です。内容が食い違う場合は英語版が正です。）

決定事項とその理由をまとめます。未解決の論点と次の作業は
[HANDOFF_jp.md](HANDOFF_jp.md) にあります。FPC 3.2.2 の挙動のうち、まだビルドして
確かめていないものには **(H*n*)** を付け、HANDOFF の検証手順に載せています。
確認が済むまでは仮説として扱ってください。

以下はすべて tch-rs のコミット
`4227b89b72059b0651ff83a38637693574e0a2d6`（2026-08-23、crate 0.26.0）を基準にしています。
このコミットは **libtorch 2.13.0** 向けで、
`third_party/pytorch/Declarations-v2.13.0.yaml` からコードを生成しています。

## 0. 全体像

```
 ユーザーコード (Pascal)
      |
 [L3] Tch           TTensor（管理型 record）, TDevice, TKind, TScalar,
      |             ETorchError, 生成された op メソッド, 勾配モードの補助
      |  TchNN      TVarStore / TVarPath / TInit, TModule と各レイヤー,
      |             TSequential, TOptimizer
      |  TchJit     TJitModule, TIValue
 [L2] TchSys        生の `external` 宣言。C ABI と 1対1
      |             （手書きの TchSys + 生成の TchSysGenerated）
 ---- C ABI ---------------------------------------------------------------
 [L1] libtch.so     tch-rs の torch-sys/libtch をフォークした C ラッパー。
      |             libtorch に対して g++ でコンパイル
 [L0] libtorch      libtorch_cpu.so / libtorch_cuda.so / libc10.so
```

FPC から C++ は一切見えません。Pascal と C++ の間の約束は、`libtch` が公開する
素の C ABI だけです。

## 1. C ラッパー：tch-rs の libtch をフォークする（決定）

検討した選択肢：

| 選択肢 | 判定 |
|---|---|
| tch-rs の `torch-sys/libtch` をそのまま使う（git submodule など） | 不採用 |
| **このリポジトリにフォークし、ABI と関数名は維持する** | **採用** |
| C ラッパーを自作する | 不採用 |

そのまま使わない理由：
- `torch_api.cpp` が `tch_write_stream_*` / `tch_read_stream_*` を呼んでいますが、
  これらは *Rust 側で実装* されています（`torch-sys/src/lib.rs`）。Rust なしで
  libtch をリンクすると未解決シンボルが残ります。Pascal 側から同じ名前を
  エクスポートすることはできますが、ビルドが tch-rs の内部実装に縛られます。
- `torch_python.*`（pybind）や stb の画像ヘッダーも付いてきますが、当面どちらも不要です。

自作しない理由：
- 価値があるのは生成部分です。`torch_api_generated.{h,cpp}` は約 1.9 万行で、
  2,657 個の op をカバーしています。PyTorch の `Declarations.yaml` から
  `gen/gen.ml` が生成しており、何年分もの特例処理（除外関数、
  `no_tensor_options`、省略可能なスカラーの扱いなど）が入っています。
  作り直しても得るものがありません。
- ABI はすでに言語に依存しない形です。不透明ポインタ、`int64_t`、`double`、
  `int`、ポインタと長さの組、スレッドローカルな文字列によるエラー通知だけで
  できています。

フォークのルール：
- `csrc/libtch/` に `torch_api.h`、`torch_api.cpp`、`torch_api_generated.h`、
  `torch_api_generated.cpp` を、`gen/` に `gen/gen.ml` を取り込みます。
  tch-rs の `LICENSE-MIT` と `LICENSE-APACHE` も横に置きます。
  コミットメッセージには取り込み元のファイル名を書きます（CLAUDE.md 参照）。
  `third_party/pytorch/Declarations-v2.13.0.yaml`（再生成のときだけ必要）は
  同じコミットの tch-rs リポジトリにあります。大きいので取り込みません。
- **tch-rs の C の関数名と呼び出しの形は変えません**（`at_*`、`atg_*`、`ats_*`、
  `ato_*`、`atm_*`、`ati_*`）。上流との差分を小さく保てるので、libtorch の
  バージョンを上げる作業は「tch-rs から取り込み直し、こちらのパッチを当て直す」で
  済みます。
- フォークから削除するもの：ストリーム関数（`*_to_stream`、`*_from_stream*`、
  `tch_*_stream_*`）、`torch_python.*`、画像関数（`at_load_image*`、
  `at_save_image`、`at_resize_image`）と stb ヘッダー。必要になれば Pascal で
  扱いやすい形で戻せます（HANDOFF 参照）。
- `PROTECT` を強化する：上流は `const std::exception&` しか捕まえません。
  固定メッセージを入れる `catch (...)` 節を追加し、C++ のどんな throw も
  Pascal のフレームまで巻き戻らないようにします（巻き戻るとプロセスが異常終了します）。
- `torch_api_generated.h` は無条件に `extern "C" {` を開いています（tch-rs では
  C++ としてしかコンパイルされないため）。HANDOFF の C での動作確認でこのヘッダーを
  include できるよう、`#ifdef __cplusplus` で囲みます。どちらのパッチも数行で、
  当て直すのは簡単です。
- 独自に追加する関数には別の接頭辞 `tchf_`（tch-fpc）を付け、こちらで足したものだと
  一目で分かるようにします。最初の1つは `void tchf_free(void *)` です。libtch が
  `strdup`/`malloc` で確保した文字列や配列を解放します。これで Pascal 側が
  どの C ランタイムの `free` を使うべきかを気にせずに済みます（Windows で効きます）。
- libtch は **共有ライブラリ**（`libtch.so` / `tch.dll`）としてビルドします。
  C++ を FPC のプログラムに静的リンクすると、libstdc++ や libtorch の静的初期化まで
  FPC のリンカー呼び出しに持ち込むことになり、割に合いません。

## 2. Pascal 側が前提にする C ABI の事実

tch-rs を読んで得た内容です（CLAUDE.md に従い、**ビルドして確認すること**）。

- ハンドル：`tensor`、`scalar`、`optimizer`、`module`、`ivalue` は、ヒープに確保した
  C++ オブジェクト（`new torch::Tensor(...)`）への不透明ポインタです。どれも
  `at_free` / `ats_free` / `ato_free` / `atm_free` / `ati_free` でちょうど1回
  解放する必要があります。`at_free` はただの `delete` で、失敗せず、
  エラーの格納場所にも触れません。
- エラー：すべての入口は本体を `PROTECT(...)` で包んでいます。これは
  `std::exception`（`c10::Error` を含む）を捕まえ、`strdup(e.what())` を
  `thread_local char *torch_last_err` に入れます。
  `get_and_reset_last_err()` はそれを返してクリアし、文字列の所有権は呼び出し側に移ります。
  ハンドルを返す手書きの関数はエラー時に `nullptr` を、`int` のフラグを返す関数は
  `-1` を返します。
- **省略不可の `tensor` 引数は null チェックなしで参照外しされます**
  （生成された呼び出しの `*self`）。`TensorOption` ではなく `Tensor` が要る場所に
  `nullptr` を渡すと、捕まえられるエラーではなくセグメンテーション違反になります。
  L3 は呼び出し前に検証する必要があります（4.2）。
- 生成された op（`atg_*`、全 2,657 個）の形：
  - 結果のテンソル数が固定：`void atg_X(tensor *out__, ...)`。呼び出し側が
    N 個分の配列を渡し、C 側は op が成功した *あとで* `out__[0..N-1]` を埋めます。
    2個以上（最大7個）のテンソルを返す op は 246 個です。
  - 結果の数が可変（`split` など）：`tensor *atg_X(...)` が `malloc` で確保した
    `nullptr` 終端の配列を返します。呼び出し側は各要素の所有権を受け取ったあと、
    配列だけを解放します（テンソルは解放しない）。該当する op は 33 個です。
  - スカラーの結果：`bool`（`int` として）/ `int64_t` / `double` を直接返します。
    44 個。何も返さない op が 21 個あります。
- データのメモリ所有権：
  - `at_tensor_of_data` は **コピーします**（`torch::zeros` + `memcpy`）。
    呼び出しから戻った時点で Pascal 側のバッファを解放して構いません。
  - `at_tensor_of_blob` は **コピーしません**。バッファはテンソルとその全ビューより
    長く生きている必要があります。最初のマイルストーンでは公開しません。
  - `at_copy_data` はデータを外へコピーします。必要なら CPU への移動と
    `contiguous()` を経由します。
  - `at_to_string`、`ats_to_string`、`ati_to_string` の文字列とエラー文字列は
    `strdup` されたもの、可変個の結果配列は `malloc` されたものです。
    すべて `tchf_free` で解放します。
- コールバック式のローダー（`at_load_callback*`、`at_loadz_callback*`、
  `atm_named_parameters`）は、呼び出したスレッド上で `PROTECT` の内側から
  `f(data, name, new torch::Tensor(...))` を呼びます。受け取ったテンソルは
  **呼ばれた側が所有** します。名前は借り物で、呼び出しの間だけ有効です。
- 引数のエンコード：

  | gen.ml の型 | C の引数 | 意味 |
  |---|---|---|
  | Tensor | `tensor x` | 非 null |
  | TensorOption | `tensor x` | `nullptr` = なし |
  | Scalar | `scalar x` | `ats_int` / `ats_float` で作る |
  | Bool | `int x` | 0/1 |
  | Int64 / Double | `int64_t` / `double` | |
  | Int64Option / DoubleOption | `T x_v, uint8_t x_null` | `x_null<>0` = なし |
  | IntList | `int64_t *x_data, int x_len` | |
  | IntListOption | 同上 | `x_data == nullptr` = なし |
  | DoubleList | `double *x_data, int x_len` | |
  | TensorList / TensorOptList | `tensor *x_data, int x_len` | opt の方は null 要素 = なし |
  | String | `char *x_ptr, int x_len` | NUL 終端ではない |
  | TensorOptions | `int x_kind, int x_device` | dtype + device |
  | ScalarType | `int` | `c10::ScalarType` の値 |
  | ScalarTypeOption | `int` | `<0` = なし |
  | Device | `int` | `-1` CPU、`-2` MPS、`-3` Vulkan、`>=0` CUDA の番号 |
  | Layout / LayoutOption | `int8_t` | `-1` = なし（2.13 では 7 op：`to_sparse`、`_to_sparse`、`_spdiags` など） |

- 手書きの `torch_api.h` では、フラグに `int` と C++ の `bool` が混在しています
  （例：`at_autocast_is_enabled` は `bool` を返す）。Pascal 側は1つずつ正確に
  宣言する必要があります。`bool` には `Boolean`（1バイト。`LongBool` は不可）、
  `int` には `cint`、`uint8_t` には `Byte`、`int8_t` には `ShortInt`、
  `size_t` には `csize_t`。

重要な帰結：**C ヘッダーだけでは良い Pascal API は生成できません。**
`Tensor` と `TensorOption`、`Bool`・`Int`・`ScalarType`・`Device` は、どれも
同じ C の型に潰れてしまいます。Pascal の生成器には gen.ml が持っている
より詳しい型情報が必要です（5 章）。

## 3. Pascal の L2 層：TchSys（生の宣言）

- ユニット `TchSys`（`torch_api.h` の手書き部分）と `TchSysGenerated`
  （すべての `atg_*`）。中身は `external` 宣言だけで、ロジックは持ちません。
- 型：ハンドルはそれぞれ専用の空レコードへのポインタ
  （`TTorchTensorOpaque = record end;` に対して `PTorchTensor =
  ^TTorchTensorOpaque;`。`PTorchScalar`、`PTorchOptimizer`、`PTorchModule`、
  `PTorchIValue` も同様）にして、テンソルのハンドルが要る場所にスカラーの
  ハンドルを渡すとコンパイルエラーになるようにする。`nil`、型なしの
  `Pointer`、明示的なキャストは従来どおり変換できます。
  *（全体レビューの後に変更、2026-10-13。）* 最初の案は
  `type PTorchTensor = type Pointer;` でした。FPC 3.2.2 での*実測*：`type
  Pointer` の別名は区別されず（`PIValue` を `PTensor` が要る場所に渡しても、
  値引数・`var` 引数・代入のいずれでも通る）、この形は何も守りません。別々の
  空レコードへのポインタなら、3つとも "Incompatible type" になります。
  `TchSysGenerated`（`PTorchTensor` の使用が約 4,700 か所）を含むコード全体を
  再コンパイルしてエラーはなく、隠れた取り違えはありませんでした。C 側と ABI は
  変わりません（`torch_api.h` ではハンドルはすべて `void*`）。
- 規約：すべての宣言に `cdecl`（x86-64 の Linux/Windows では意味を持たず、
  i386 で正しくなる）、`cint` などは `ctypes` から。`{$packrecords c}` は
  付けません。`torch_api.h` には struct がなく、レコードが C の境界を越える
  ことがない（越えるのはポインタ、整数、double、配列だけ）ので不要だからです。
  レコードを渡す関数を宣言するときに足します。
- ライブラリ名は定数1つにまとめます：`const LibTch = 'tch';` と
  `external LibTch name 'atg_add'`。リンク時の静的な `external` 束縛にし、
  `LoadLibrary` で 2,657 個の関数ポインタを取る方式は使いません。
- 名前は C と完全に同じにします（`atg_add`、`at_free`）。引数名もそのままで、
  予約語（`out`、`end`、`to`）は `&` でエスケープし（`&out`）、`result` だけは
  `result_` にします（4.4 と同じルール）。引数名は ABI に影響しません。

スケッチ：

```pascal
unit TchSys;
{$mode objfpc}{$H+}
interface
uses ctypes;
const
  LibTch = 'tch';
type
  TTorchTensorOpaque = record end;
  PTorchTensor = ^TTorchTensorOpaque;  PPTorchTensor = ^PTorchTensor;
  TTorchScalarOpaque = record end;
  PTorchScalar = ^TTorchScalarOpaque;
  TTorchLoadCallback = procedure(data: Pointer; name: PChar; t: PTorchTensor); cdecl;

function  get_and_reset_last_err: PChar; cdecl; external LibTch;
procedure tchf_free(p: Pointer); cdecl; external LibTch;

function  at_new_tensor: PTorchTensor; cdecl; external LibTch;
function  at_tensor_of_data(vs: Pointer; dims: PInt64; ndims: csize_t;
            element_size_in_bytes: csize_t; type_: cint): PTorchTensor;
            cdecl; external LibTch;
procedure at_copy_data(t: PTorchTensor; vs: Pointer; numel: csize_t;
            element_size_in_bytes: csize_t); cdecl; external LibTch;
function  at_shallow_clone(t: PTorchTensor): PTorchTensor; cdecl; external LibTch;
function  at_defined(t: PTorchTensor): cint; cdecl; external LibTch;
function  at_dim(t: PTorchTensor): csize_t; cdecl; external LibTch;
procedure at_shape(t: PTorchTensor; dims: PInt64); cdecl; external LibTch;
function  at_scalar_type(t: PTorchTensor): cint; cdecl; external LibTch;
function  at_device(t: PTorchTensor): cint; cdecl; external LibTch;
function  at_to_string(t: PTorchTensor; line_size: cint): PChar; cdecl; external LibTch;
function  at_autocast_is_enabled: Boolean; cdecl; external LibTch;  // C++ の bool
procedure at_load_callback(filename: PChar; data: Pointer;
            f: TTorchLoadCallback); cdecl; external LibTch;
procedure at_free(t: PTorchTensor); cdecl; external LibTch;

function  ats_int(v: Int64): PTorchScalar; cdecl; external LibTch;
function  ats_float(v: Double): PTorchScalar; cdecl; external LibTch;
procedure ats_free(s: PTorchScalar); cdecl; external LibTch;
```

```pascal
unit TchSysGenerated;  // GENERATED, DO NOT EDIT
...
procedure atg_add(out__: PPTorchTensor; self, other: PTorchTensor); cdecl; external LibTch;
procedure atg_max_dim(out__: PPTorchTensor; self: PTorchTensor; dim: Int64;
            keepdim: cint); cdecl; external LibTch;
function  atg_split(self: PTorchTensor; split_size, dim: Int64): PPTorchTensor;
            cdecl; external LibTch;
procedure atg_zeros(out__: PPTorchTensor; size_data: PInt64; size_len: cint;
            options_kind, options_device: cint); cdecl; external LibTch;
procedure atg_narrow(out__: PPTorchTensor; self: PTorchTensor; dim, start,
            length: Int64); cdecl; external LibTch;
procedure atg_add_out(out__: PPTorchTensor; &out, self, other: PTorchTensor);
            cdecl; external LibTch;
```

## 4. Pascal の L3 層：Tch（オブジェクト指向）

### 4.1 テンソルの所有権：インターフェースを包む管理型 record（決定）

検討した選択肢：

| 選択肢 | 判定 |
|---|---|
| 素の `class` で明示的に `Free` | 不採用：一時値のたびに `try..finally` が必要で、`(a + b) * c` では途中の値がリークする。 |
| COM 風の `ITensor` インターフェースを公開型にする | 不採用：FPC の演算子オーバーロードは record を中心に作られており、インターフェース型に二項演算子が書けるかどうかも不明。1つのインターフェースに 2,657 個の仮想メソッドを持たせるのは record の静的メソッドより重い。公開インターフェースは実装オブジェクトをクラス参照で持たせる誘惑を生み、参照カウントの典型的な落とし穴になる。 |
| 生ポインタを持つ record + 管理演算子（`Initialize/Finalize/Copy`） | 当面は不採用：3.2.0 以降でしか使えず、3.2.x では一時値や関数の戻り値まわりのバグ報告がある。テンソル1つにつきヒープ確保が1回減る。その確保が問題だと計測で分かったときだけ再検討する。 |
| 生成 op は record helper、中核は record | 不採用（4.5 参照）。 |
| **参照カウント付きの `ITensorHandle` を包む record** | **採用** |

```pascal
unit Tch;
{$mode objfpc}{$H+}{$modeswitch advancedrecords}
type
  ITensorHandle = interface
    function Raw: PTorchTensor;
  end;

  TTensorHandle = class(TInterfacedObject, ITensorHandle)
  private
    FRaw: PTorchTensor;
  public
    constructor Create(ARaw: PTorchTensor);  // 所有権を受け取る
    destructor Destroy; override;            // at_free(FRaw)。例外は投げない
    function Raw: PTorchTensor;
  end;

  TTensor = record
  private
    FHandle: ITensorHandle;   // nil = テンソルが何もない
  public
    // --- 手書きの API（Pascal 流の名前） ---
    class function FromRaw(ARaw: PTorchTensor): TTensor; static; // 所有権を受け取る
    function Raw: PTorchTensor; inline;      // 借り物。IsNil なら nil
    function IsNil: Boolean; inline;         // FHandle = nil
    function Defined: Boolean;               // IsNil でなく、かつ at_defined <> 0
    function Dim: Integer;
    function Shape: TInt64Array;
    function Numel: Int64;
    function Kind: TKind;
    function Device: TDevice;
    function ToString(LineWidth: Integer = 80): AnsiString;
    function ShallowClone: TTensor;          // 新しいハンドル、同じストレージ
    function Copy: TTensor;                  // 新しいストレージ（zeros_like + copy_）
    // データの出し入れ (H2)
    class function FromArray(const A: array of Single): TTensor; overload; static;
    class function FromArray(const A: array of Double): TTensor; overload; static;
    class function FromArray(const A: array of Int64): TTensor; overload; static;
    class function FromInt32Array(const A: array of Int32): TTensor; static;  // no Int32 overload (H2)
    class function FromArray(const A: array of Byte): TTensor; overload; static;
    class function FromArray(const A: array of Boolean): TTensor; overload; static;
    class function FromBytes(const Data; const Shape: array of Int64; AKind: TKind): TTensor; static;
    function ToSingleArray: TSingleArray;    // 外へコピー。型も変換する
    function ToDoubleArray: TDoubleArray;
    function ToInt64Array: TInt64Array;
    procedure CopyData(var Dest; ACount: Int64);  // own kind, no conversion
    function DoubleValue(const Index: array of Int64): Double;
    function Int64Value(const Index: array of Int64): Int64;
    // 自動微分
    procedure Backward(KeepGraph: Boolean = False; CreateGraph: Boolean = False);
    function RequiresGrad: Boolean;
    procedure ZeroGrad;                      // grad (generated) .detach_.zero_ if defined
    // 演算子（4.1「演算子」）
    class operator +(const A, B: TTensor): TTensor;
    class operator -(const A, B: TTensor): TTensor;
    class operator *(const A, B: TTensor): TTensor;    // 要素ごと (mul)
    class operator /(const A, B: TTensor): TTensor;
    class operator -(const A: TTensor): TTensor;       // neg
    class operator **(const A: TTensor; B: Double): TTensor;
    class operator +(const A: TTensor; B: Double): TTensor;  // Int64 版と左右逆の版も
    ...
    // --- 生成された op メソッド（4.4） ---
    {$I TchTensorGenerated_intf.inc}
  end;
```

この形にした理由：
- **解放のタイミングが決まる。** インターフェースの参照カウントにより、Pascal 側の
  最後の参照が消えた時点で C++ のテンソル（と GPU メモリ）が解放されます。
  tch-rs の `Drop` と同じです。
- **式が書ける。** `{$mode objfpc}{$modeswitch advancedrecords}` の record は
  `class operator` による演算子オーバーロードに対応しています。`(a + b) * c` の
  途中結果はコンパイラが管理する一時値になります。**(H1) 解決**（手順6、FPC 3.2.2）：
  一時値は文の終わりでは解放 *されません*。ルーチンの中の式の場所ごとに一時値の
  枠があり、枠が再利用される（次に評価される。たとえばループの次の周）か、
  ルーチンを抜けるまで最後の値を持ち続けます。したがってループで溜まることは
  ありません（10^6 回で、ハンドル数も RSS も一定）が、大きな途中結果はルーチンが
  戻るまで生き残ります。大きなテンソルでの対策：式を小さな関数に入れる、または
  名前付きの変数に分けて `X := Default(TTensor)` で解放する。
- **FPC 3.2.2 で堅牢。** インターフェースのフィールドを持つ record は、昔からある
  インターフェースの参照カウント機構でコンパイラが管理します。あらゆる Lazarus
  アプリケーションで使われている仕組みです。管理演算子は使いません（上の表）。
- **参照カウントがスレッドセーフ。** `TInterfacedObject` はアトミックな
  増減（interlocked increment/decrement）を使います。
- **「なし」が自然に表せる。** `Default(TTensor)`（ハンドルが nil）が、そのまま
  `TensorOption = nullptr` に対応します。また `TTensor` はポインタ1個分の
  大きさなので、受け渡しのコストはほぼありません。

意味論：
- `B := A` は同じ C++ の `torch::Tensor` オブジェクトを共有します。libtorch の
  テンソル自体が共有ストレージへの参照カウント付きハンドルなので、C++ や Python の
  ユーザーが期待するエイリアシングと同じです。`ShallowClone`（`at_shallow_clone`）は
  同じストレージへの独立したハンドルを返します。`Copy` はデータをコピーします。
- 「何もない」には2段階あります。`IsNil`（ハンドルがない。`Default(TTensor)`。
  生成器が `TensorOption` に `nullptr` として渡すもの）と、`Defined`（libtorch 自身の
  概念。`at_new_tensor` は未定義テンソルへの nil でないハンドルを返し、勾配がないときの
  `grad` はこれを返す）です。省略不可の `Tensor` 引数に nil のハンドルを渡すと、
  C 側が参照外しする前（2 章）に `ETorchError` を投げます。
- `Raw` は借り物のポインタです。どこかの `TTensor` がハンドルを持っている間だけ
  有効なので、保存しないこと。
- `TTensorHandle.Destroy` は `at_free` を呼ぶだけです。例外は投げず、エラーの
  格納場所も読みません（例外の巻き戻し中に走るデストラクタが2つ目の例外を
  投げてはいけないため）。
- インプレース op は PyTorch と同じく末尾にアンダースコアを付け（`add_`）、
  tch-rs と同様にチェーンできるよう同じテンソルを返します。戻り値を無視しても
  構いません（`{$X+}` が既定）。
- 早めに解放したいとき：`A := Default(TTensor);`。
- **`=` / `<>` はオーバーロードしない。** テンソルの等価性は曖昧です（ハンドルが
  同じか、要素ごとか、`allclose` か）。明示的に書かせる（`SameHandle`、生成された
  `equal`、`allclose`）ことで、気づかない驚きを避けます。結果として、FGL のコンテナ
  （`TFPGList<TTensor>`）は `=` を要求するためコンパイルできません。
  `TTensorArray`（動的配列）か、バイト単位で比較する
  `Generics.Collections.TList<TTensor>` を使います。HANDOFF の未解決の論点に記載。
- データの入力：`FromArray` は要素型でオーバーロードしてあるので、
  `TTensor.FromArray([1.0, 2.0])` と自然に書けます。**(H2)** 実数定数のオープン配列
  リテラルが `array of Single` と `array of Double` のどちらかに曖昧さなく決まるか
  （整数リテラルの `Int32` と `Int64` も同様）はテストが必要です。だめなら名前を
  分けます（`FromSingles`、`FromDoubles` など）。Pascal は戻り値の型で
  オーバーロードできないので、データの出力は型名付きにします（`ToDoubleArray`）。
  **(H2) 解決**（手順7）：実数リテラルは曖昧になりません。`Single` と `Double` の両方の
  オーバーロードがあると、`[1.0, 2.0]` は **`Single`** を選びます（Double 型の変数なら
  `Double`）。これは PyTorch の既定の float32 と一致します。整数リテラル（`[1, 2]`）は
  **`Int32` と `Int64` の両方のオーバーロードがあると曖昧になります**。`Int32` がなければ
  `Int64`（PyTorch の既定の int64）を選び、`Single, Double, Int64, Byte, Boolean` の組では
  試したすべてのリテラルが解決しました。したがって `FromArray` に `array of Int32` の
  オーバーロードは置きません。int32 のデータは名前付きの関数（例：`FromInt32Array`）か
  `FromBytes` を使います。
  **(H2) 追記**（ローカルセッション3、3.2.2 で計測）：オープン配列コンストラクタの要素型は
  **先頭**の要素で決まります。先頭が `Single` で正確に表せる値（`1.0`、`0.5`、整数）なら
  全体が `Single` になるので、`[1.0, 0.1]` は `Single` を選び `0.1` を黙って丸めます。
  先頭がそうでない値（`0.9`、`3.14`、`1e-3`）だと呼び出しが**曖昧**になります
  （`[0.9, 1.0]`、`[3.14]` はコンパイルできない）。回避策は先頭の要素に型を付けること
  （`[Double(0.9), -1.9]` は `Double`、`[Single(0.9)]` は `Single`）。HANDOFF の
  未解決の論点に記載。

演算子（手書き。生成された op に対応付ける）：

| Pascal | op | 備考 |
|---|---|---|
| `A + B`, `A - B`, `A * B`, `A / B` | `add`, `sub`, `mul`, `div` | `*` は **要素ごと**。行列積は `A.matmul(B)` |
| `A + d`, `A - d`, `A * d`, `A / d` | `add_scalar` など | `d: Double` と `d: Int64` を明示的なオーバーロードとして用意する **(H3)**。`TScalar` の暗黙変換は通さず、`T + 1` と `T + 1.5` がどちらもユーザー定義の変換なしで解決されるようにする |
| `d + A`, `d - A`, `d * A`, `d / A` | 左右逆 | `d - A` = `A.rsub_scalar(d)`（op 1回）。`d / A` は以前の `A.pow(-1) * d` ではなく `A.reciprocal * d`。ローカルセッション2で実測：Int64 テンソルに整数の指数 `-1` で `pow` すると失敗する（"Integers to negative integer powers are not allowed."）。`-1.0` なら通る。`reciprocal` は真の除算と同じく float に昇格し、`4 / Int64 テンソル` は kFloat |
| `-A` | `neg` | |
| `A ** d` | `pow_tensor_scalar` | FPC は `**` のオーバーロードを許す |

**(H3) 解決**（手順7）：`Double` と `Int64` のオーバーロードを両方の順で用意すると、
`T + 1` と `2 * T` は `Int64`、`T + 1.5` と `2.5 * T` は `Double` を選びます。
`Integer`/`Byte` の変数は `Int64`、`Single` の変数は `Double` を選びます。単項の `-` と
`**`（record の演算子）も使えます。

オーバーロードしないもの：`=`、`<>`、`<`、`>`（PyTorch では比較の結果は
テンソルなので、Boolean を返すのは嘘になる）、`@`、`in`。

コスト：テンソル1つにつきヒープ確保が2回（C++ の `torch::Tensor` と Pascal の
`TTensorHandle`）。当面は許容し、最適化は計測してから行います（逃げ道は
管理演算子版）。

### 4.2 エラー処理（決定）

- API は1種類だけにします（tch-rs の `f_add`/`add` のような、失敗を返す版と
  返さない版は分けない）。Pascal には例外があるので、すべての op は失敗時に例外を投げます。
- クラス：`ETorchError = class(Exception)` が基底で、Pascal 側の検証（nil ハンドル、
  形状の補助関数、未知の型）が投げるのはこれです。
  `ETorchNativeError = class(ETorchError)` は libtorch のエラー格納場所から来た
  メッセージを持ちます。`ETorchError` を捕まえれば両方捕まえられます。
- L3 は libtch を呼ぶ **たびに** 次を呼びます。

  ```pascal
  procedure TchCheck; inline;
  var P: PChar;
  begin
    P := get_and_reset_last_err;
    if P <> nil then TchRaiseNative(P);  // メッセージをコピーし、tchf_free(P) してから raise
  end;
  ```

  `TchRaiseNative` はインライン化しない別手続きにして、通常の経路を小さく保ちます。
  エラーの格納場所は C 側でスレッドローカルで、同じスレッドの直後に読むので、
  スレッド同士が干渉しません。生成されたコードが使う補助関数には `Tch` を付け、
  op の引数名（`self`、`&out`、`data`、`index` など）に隠されないようにします。
- **ネイティブのメッセージの形（決定、クラウドセッション3）。** libtorch の
  `c10::Error::what()` は、メッセージ、文脈の行、そして
  `"\nException raised from <関数> at <ファイル>:<行> (most recent call
  first):\n<バックトレース>"` の順です（`c10/util/Exception.cpp` の
  `Error::compute_what`）。`ETorchNativeError.Create` は最初の
  `#10'Exception raised from '` で分割し、`Message` はその前の本文、`Detail`
  プロパティに全文を残します。C 側は変えません（`what_without_backtrace()` を
  使うには `c10::Error` を捕まえる節が要り、しかもバックトレースが完全に失われる）。
  `tests/mock` のモックで確認。実際の文面は手順3で見たとおり。
- **libtorch の警告（決定、クラウドセッション3）。** `TORCH_WARN` は c10 の既定の
  `WarningHandler` を通して stderr に出ます。`c10/util/Exception.cpp`（2.13）で
  分かったこと2点：ハンドラーは **スレッドローカル**
  （`ThreadWarningHandler::warning_handler_`）なので、Pascal から入れたハンドラーは
  入れたスレッドにしか効かず、libtorch のワーカースレッドやほかの `TThread` には
  効かない。手順4で見た非推奨の警告は `at::autocast::is_enabled()`/`set_enabled()`
  が出すもので、フォークの `torch_api.cpp` ではこれを
  `is_autocast_enabled(at::kCUDA)` / `set_autocast_enabled(at::kCUDA, b)` に
  置き換えた（意味は同じ、警告なし。当時は **まだコンパイルしていない**。クラウドには
  libtorch がない。ローカルセッション2でコンパイル・テスト済み）。決定：最初のマイルストーンではこのパッチだけ。libtorch 自身の
  警告は C++ と同じく stderr のまま。プログラムが警告を捕まえる必要が出たら、
  `Warning::msg()` と `source_location()` を Pascal に渡すスレッドごとの
  `tch_set_warning_handler(callback, data)` を libtch に足すのが次の手。
- 呼び出し前に、省略不可の `Tensor` 引数（レシーバーを含む）すべてについて
  `IsNil` を確認し、nil なら
  `ETorchError('undefined tensor passed as <param> to <op>')` を投げます。
  コストがかかるのはこのチェックだけで、これがセグメンテーション違反の代わりになります。
- 固定 N 個の出力：スロットは `nil` で初期化し、エラー時は nil でないスロットを
  解放してから例外を投げます（実際には C が埋めるのは成功後だけですが、
  `new torch::Tensor` が途中で `bad_alloc` を投げる可能性はあります）。
- **Pascal の例外を C++ のフレームをまたいで伝わらせない。** libtch に渡すコールバック
  （`at_load_callback`、`atm_named_parameters`）は `cdecl` の中継関数にし、本体を
  `try..except` で包みます。ハンドラーは例外オブジェクトを
  （`AcquireExceptionObject` で）コンテキスト用の record に保存して、普通に戻ります。
  C の呼び出しから戻ったあとで、L3 がそれを投げ直します。中継関数は、捨てる場合でも
  渡されたテンソルの所有権を受け取ります（2 章）。
- **FPU の例外マスク。** x86 の FPC プログラムは、x87 の制御ワードと MXCSR の両方で
  浮動小数点例外（不正演算、ゼロ除算、オーバーフロー）が *有効* なまま動くので、
  `0/0` は `EInvalidOp` を投げます。libtorch、MKL、oneDNN は C の既定（すべて
  マスク済み）を前提にしていて、NaN や Inf を正当に生成します。Pascal の既定のままだと、
  ゼロ除算する CPU カーネルで SIGFPE が起きます。測定結果（手順5、FPC の既定は
  MXCSR=$1900）：呼び出し元のスレッドでは、FPC が C++ のフレームの中から
  `EZeroDivide` を投げます。libtorch の OpenMP ワーカーでは未処理の例外になり、
  プロセスは並列区間で **固まります**。決定：ユニット `Tch` は
  `initialization` で、libtorch が呼ばれうるより前に
  `SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow,
  exUnderflow, exPrecision])` を呼び、スレッド用に
  `procedure TchMaskFpuExceptions;` を公開します。
  - libtorch 自身のワーカープールは最初の並列 op のときに遅延生成され、新しい
    pthread は生成元スレッドの浮動小数点制御状態を引き継ぎます。したがって、
    `Tch` が最初の呼び出しより前にマスクする *からこそ*、プールのスレッドも
    マスクされた状態になります。マスクを遅延ではなく `initialization` で設定しなければ
    ならないのはこのためです。手順5で確認済み：マスクせずにプールを作り、あとから
    マスクしても、次の並列の 1/0 で固まります。
  - Pascal から作ったスレッド（`TThread`、`BeginThread`）は RTL が初期化します。
    **(H4) 解決**（FPC 3.2.2、Linux x86_64）：`SetExceptionMask` のあとに起動した
    `TThread` は MXCSR=$1F80 / x87CW=$137F（すべてマスク）で始まり、その中での
    小さな op も並列の op も Inf を返します。`TchMaskFpuExceptions` は RTL の外で
    作られたスレッド（別の C ライブラリが作るものなど）のために公開したままにしますが、
    `TThread` では不要です。`BeginThread` は個別には測っていません。
  - **(H5) 解決**：整数の `EDivByZero`（RTL のハンドラーを通る本物の SIGFPE）を
    捕まえたあともマスクは $1F80 のままで、テンソルの 1/0 も Inf を返します。
    すべてマスクしている間は Pascal コードで浮動小数点の `EZeroDivide` は起きないので、
    かけ直しは不要です。
  - トレードオフをはっきり書いておくと：`Tch` を使うプログラムでは、普通の Pascal の
    `x / 0.0` も例外ではなく `Inf` になります。これは C/C++/Python と同じ挙動で、
    数値計算ライブラリとしては許容範囲です。隠さず README に書きます。

### 4.3 小さな値型

```pascal
type
  { libtorch 2.13 の c10::ScalarType 全部（torch/headeronly/core/ScalarType.h）。
    クラウドセッション3で決定：0〜26 は手順4で検証済み、27〜45 も存在し CPU で
    作れる。kNone = -1 は省略可能な dtype 引数のための「dtype なし」で、
    TTensor.Kind は 0..45 の外では ETorchError を投げる。 }
  TKind = (kNone = -1,
           kUInt8 = 0, kInt8 = 1, kInt16 = 2, kInt = 3, kInt64 = 4,
           kHalf = 5, kFloat = 6, kDouble = 7, kComplexHalf = 8,
           kComplexFloat = 9, kComplexDouble = 10, kBool = 11,
           kQInt8 = 12, kQUInt8 = 13, kQInt32 = 14, kBFloat16 = 15,
           kQUInt4x2 = 16, kQUInt2x4 = 17, kBits1x8 = 18, kBits2x4 = 19,
           kBits4x2 = 20, kBits8 = 21, kBits16 = 22,
           kFloat8e5m2 = 23, kFloat8e4m3fn = 24, kFloat8e5m2fnuz = 25,
           kFloat8e4m3fnuz = 26, kUInt16 = 27, kUInt32 = 28, kUInt64 = 29,
           kUInt1 = 30, ..., kUInt7 = 36, kInt1 = 37, ..., kInt7 = 43,
           kFloat8e8m0fnu = 44, kFloat4e2m1fnx2 = 45);

  { c10::Layout。ltNone = -1 は省略可能な layout 引数のためだけ }
  TLayout = (ltNone = -1, ltStrided = 0, ltSparse, ltSparseCsr, ltMkldnn,
             ltSparseCsc, ltSparseBsr, ltSparseBsc, ltJagged);

  TDeviceType = (dtCpu, dtCuda, dtMps, dtVulkan);
  TDevice = record
    DeviceType: TDeviceType;
    Index: Integer;               // CUDA のみ
    function ToC: cint;           // -1 / >=0 / -2 / -3
    class function FromC(V: cint): TDevice; static;
    class function Cpu: TDevice; static;
    class function Cuda(AIndex: Integer = 0): TDevice; static;
    class function CudaIfAvailable: TDevice; static;
    function IsCuda: Boolean;
  end;

  TInt64Array  = array of Int64;
  TDoubleArray = array of Double;
  TSingleArray = array of Single;
  TTensorPtrArray = array of PTorchTensor;   // 生成した本体用：テンソルのリスト引数

  TScalar = record                // 呼び出しごとに一時的な ats_* ハンドルに変換する
    IsFloat: Boolean;
    I: Int64; F: Double;
    class operator :=(V: Int64): TScalar;
    class operator :=(V: Double): TScalar;
  end;

  TOptInt64  = record HasValue: Boolean; Value: Int64;  class operator :=(V: Int64): TOptInt64;  end;
  TOptDouble = record HasValue: Boolean; Value: Double; class operator :=(V: Double): TOptDouble; end;
  TOptIntList = record HasValue: Boolean; Value: TInt64Array; end;

  TTensor = record
  public type
    TTensorArray = array of TTensor;   // 入れ子：TTensor より前には宣言できない
  ...
  end;
  TTensorArray = TTensor.TTensorArray; // 利用側向けの別名

const
  NoInt64:   TOptInt64   = (HasValue: False; Value: 0);
  NoDouble:  TOptDouble  = (HasValue: False; Value: 0);
  NoIntList: TOptIntList = (HasValue: False; Value: nil);

function IntList(const A: array of Int64): TOptIntList;  // 値あり（空でもよい）
```

- `Default(TOptXxx)` も「なし」です。`NoXxx` 定数は呼び出し箇所で読みやすいだけです
  （`t.sum_dim_intlist(IntList([0]))`）。
- ジェネリクス（`TOpt<T>`）にせず手書きにします。ジェネリックな record の中の
  暗黙変換演算子 `:=` は 3.2.x でバグ報告がある分野で、しかも必要なのは3つだけです。
  実測（クラウドセッション3）：`t.argmax(1)`、`t.clamp_min_(0.5)`、`t.add_scalar(1)` は
  リテラルも変数もキャストなしで `:=` 演算子を通ります。
- **`TOptKind` はなし（クラウドセッション3で改訂）。** record 型の引数には Pascal の
  デフォルト値を付けられず（実測：「It is not possible to define a default value
  for a parameter of type TOptInt64」）、`dtype: ScalarType? = None` は末尾の
  省略可能引数として最も多い（54 op：`sum`、`mean`、`cumsum`、`softmax` など）。
  そこで `ScalarTypeOption` は `TKind` にし、`kNone` を「なし」とします。C の
  エンコード（`-1`）そのままで、こうすると `= kNone` のデフォルトが付きます。
  `LayoutOption` も `ltNone` で同じ。`Int64Option`/`DoubleOption` は record の
  まま：`Int64`/`Double` には「なし」に使える余りの値がありません。
- **`FromArray` のオーバーロード（決定、H2 の続き。クラウドセッション5で改訂）。**
  最初の決定（クラウドセッション3、ローカルセッション2で実装）：`array of Single`、
  `array of Double`、`array of Int64`、`array of Byte`、`array of Boolean`。`Int32` は
  やめる（`Int64` と曖昧、H2）。`Int32` のデータは `FromInt32Array` で、`Int16`/`Int8` は
  `FromBytes` で。**H2 追記、実測**（ローカルセッション3、クラウドセッション5。FPC 3.2.2）：
  オープン配列コンストラクタの要素型は**先頭**の要素で決まり、実数リテラルの型が
  `Single` になるのは、その値が binary32 で正確に表せるときだけです。`Single` と `Double`
  の両方のオーバーロードがあると、`[1.0, 2.0]`、`[2.5]`、`[0.75]`、`[100.0]`、`[1.5e2]` は
  `Single` を選び、`[1.0, 0.1]` も同様です — `0.1` や `[1.5, D]` の `Double` 変数 `D` は
  黙って `Single` に丸められます。`[0.9, -1.9]`、`[3.14]`、`[0.1]`、`[1e-3]`、`[0.3]`、
  `[0.1, 1.0]` はコンパイルエラー（"Can't determine which overloaded function to
  call"）。つまりリテラルがコンパイルできるかどうかが先頭要素の二進展開に依存します。
  **改訂した決定：** `Single` のオーバーロードを外し、残る4つのオーバーロードの末尾に
  自然な既定値を持つ kind 引数を付けます：

  ```pascal
  class function FromArray(const A: array of Double;  AKind: TKind = kFloat): TTensor; overload; static;
  class function FromArray(const A: array of Int64;   AKind: TKind = kInt64): TTensor; overload; static;
  class function FromArray(const A: array of Byte;    AKind: TKind = kUInt8): TTensor; overload; static;
  class function FromArray(const A: array of Boolean; AKind: TKind = kBool):  TTensor; overload; static;
  class function FromSingleArray(const A: array of Single; AKind: TKind = kFloat): TTensor; static;
  ```

  ちょうどこの組で実測：`[1.0, 2.0]`、`[0.9, -1.9]`、`[1.0, 0.1]`、`[3.14]`、`[1.5, 2]`、
  `[D, 1.5]`、`[1.5, D]`、`[S]`（`Single` 変数）はすべて `Double` に解決。`[1, 2]`、
  `[1, 5000000000]`、`[N, 2]` は `Int64` のまま。`[Byte(200), 1]` は `Byte`、
  `[True, False]` は `Boolean`。`FromArray([0.9, -1.9], kDouble)` と
  `FromArray([1, 2], kFloat)` は kind をそのまま渡す。`array of Single` の*変数*はどの
  オーバーロードにも合わなくなるので `FromSingleArray` を置く（`Int32` と同じ扱い）。
  `[1, 2.5]` は引き続きエラー（`Int64` の配列になり、次に `Single`）：`[1.0, 2.5]` と
  書く。利用者向けに書く規則：リテラル配列の型は先頭要素で決まる。先頭が整数なら
  整数配列になる。
  - 既定の `kFloat` は PyTorch の `torch.tensor([1.0, 2.0])` の既定（float32）を保ち、
    Python と同じビット列になります（10進 → binary64 → binary32）。kind 引数は結果への
    `.to_dtype` の代わりです。
  - 実装：`Double` で `AKind = kFloat` のときは Pascal 側で `Single` のバッファに変換して
    `at_tensor_of_data` を1回呼ぶ（2つ目のテンソルは作らない）。それ以外の組み合わせは
    自然な kind で作り、違えば `totype(AKind)`。`FromSingleArray` は旧 `Single` 版の本体に
    kind を足したものです。
  - 既存の呼び出し側：`tests/api` は `TDoubleArray.Create(0.25, 0.5)` が `kDouble` になる
    ことを期待している（今後は `kDouble` を渡さなければ `kFloat`）、`tests/nn` は
    `[Double(0.9), -1.9]` とキャストしている（不要になる）、
    `tests/compiler/h2_fromarray.pas` は旧い組を記録している — すべてローカルセッション4で
    更新します（HANDOFF）。
  - **実施済み（ローカルセッション4）。** このとおり実装。`tests/compiler` に新しい
    `h2_fromarray.pas`（上の各行を再実測）と `xfail_h2_single.pas`（両方の
    オーバーロードがあると `[0.9, -1.9]` は曖昧）。`tests/api` は `[0.9, -1.9]` の
    float32 のビット、`kDouble`、`[1, 2], kFloat`、`FromSingleArray` を確認し、
    `tests/nn` は `array of Single` 変数に `FromSingleArray` を使う。テストで踏んだ罠で、
    利用者にも伝えるべきもの：x86-64 では比較式中の実数リテラルは `Extended` なので、
    binary64 で正確な `0.9` に対しても `T.DoubleValue([0]) = 0.9` は False。
    `Double(0.9)` と比較する（実測）。
- **要素サイズ（ローカルセッション2で実測）。** `KindElementSize(AKind)` は Pascal 側の
  表で、`tests/api` が 46 種すべてについて libtorch の `element_size()` と照合済み
  （libtch の `at_copy_data` はサイズが違うと拒否する）。1 バイト未満の型と
  Float8/Float4 はすべて 1 バイト、`kNone` は `ETorchError`。よって `FromBytes` と
  `CopyData` はどの型も受け付け、`To{Single,Double,Int64}Array` は先に `to_dtype` で変換する。
- `IntListOption`（103 箇所）は未解決の論点でした。オープン配列も動的配列も
  「なし」と「空」を区別できない（どちらも nil／長さ0）ので、`HasValue` を持つ
  record にし、`IntList([...])` で作ることにしました。
- `TensorOptList`（13 箇所）には追加の型は要りません。`array of TTensor` で、
  `IsNil` の要素が「なし」を意味します。

生成器が使う引数の対応：

| gen.ml の型 | Pascal の引数 |
|---|---|
| Tensor | `const X: TTensor`（nil ハンドルは呼び出し前に拒否） |
| TensorOption | `const X: TTensor`（nil ハンドル = なし） |
| Scalar | `const X: TScalar` |
| Bool | `X: Boolean` |
| Int64 / Double | `X: Int64` / `X: Double` |
| Int64Option / DoubleOption | `const X: TOptInt64` / `TOptDouble` |
| IntList | `const X: array of Int64`（`[2, 3]` と書ける） |
| IntListOption | `const X: TOptIntList`（`IntList([..])` / `NoIntList`） |
| DoubleList | `const X: array of Double` |
| TensorList / TensorOptList | `const X: array of TTensor` |
| String | `const X: AnsiString`（ポインタ＋長さで渡す。`None` は tch-rs と同じく空文字列として C に届く） |
| TensorOptions | `X_kind: TKind; const X_device: TDevice`（YAML の名前は 80 op すべて `options`） |
| ScalarType / ScalarTypeOption | `X: TKind`（option では `kNone` = なし） |
| Device | `const X: TDevice` |
| Layout / LayoutOption | `X: TLayout`（option では `ltNone` = なし） |

戻り値：テンソル1つ → `TTensor`、可変個 → `TTensorArray`、固定 N 個 →
`out` 引数、または結果が渡したテンソルそのものなら なし（4.4 参照）、
`bool`/`int64_t`/`double` → `Boolean`/`Int64`/`Double`。

**(H6) 解決**（手順6）：`TTensor.cat([A, B], 0)` と
`TTensor.cat([A + B, B, A * B], 1)` は正しい形の結果を返し、20万回呼んでも RSS は
一定で、ルーチンを抜けるとすべてのハンドルが解放されます（リークも二重解放もなし）。
オープン配列コンストラクタの要素も、ほかの一時値と同じように保持されます（H1）。

### 4.4 生成する op メソッドと命名（決定）

- レシーバーの規則は tch-rs と同じです。引数に `self` という名前の `Tensor` が
  あれば、それをレシーバーとする `TTensor` のメソッドにします。なければ `input`
  という名前のもの（152 個。`conv2d`、`batch_norm` など。`x.conv2d(w, ...)` と
  PyTorch のように読める）。それもなければ `TTensor` の
  `class function ... static` にします（563 個。例：
  `TTensor.zeros([2, 3], kFloat, TDevice.Cpu)`）。tch-rs の `Tensor::zeros` に
  合わせた形です。レシーバーは `const` です。インプレース op でも `const` のままです
  （record は変わらず、変わるのはその背後の C++ テンソル）。
- **op 名は tch-rs/PyTorch のスネークケースのまま使います**
  （`t.max_pool2d(...)`、`t.add_(u)`、`t.sum_dim_intlist(...)`）。
  手書きの API は Pascal 流のキャメルケースにします（`Shape`、`Kind`、`ToString`）。
  理由：スネークケースからキャメルケースへの変換は情報が落ちる（`_foo`/`foo`/`foo_` が
  衝突する）、元の名前のままなら PyTorch や tch-rs のドキュメントで検索できる、
  そして呼び出し箇所で「生成か手書きか」が見分けられる。先頭や二重の
  アンダースコア（`_cast_byte`、`__and__`、530 個）も FPC の識別子として正しいので
  そのまま残します。tch-rs の `internal_` への改名は不要です。
- tch-rs 4227b89 で確認済み：2,657 個の `atg_*` 名には大文字が含まれず、
  大文字小文字を無視しても重複がありません。また、1つの op の中で大文字小文字だけが
  違う引数もありません。それでも生成器は、生成する名前と手書きのメンバー名との衝突を
  大文字小文字を無視してチェックする必要があります。手書きの API が避けるべき既知の
  重複：`data`、`grad`、`detach`、`to_device`、`absolute`、`alias`、`index`、
  そして `clone`。`clone` は gen.ml が `clone` そのものを除外し、オーバーロードの
  重複除去で素の名前が一番短い生き残りに与えられるため、実体は `clone_out` です。
  だから手書きのデータコピーは `Clone` ではなく `Copy` にしています。
- 予約語。FPC の予約語と衝突する op 名：`div`、`repeat`、`set`、`to`、`var`。
  修飾子と衝突するもの：`absolute`、`alias`、`index`。メソッドは名前を保ったまま、
  宣言でも呼び出しでも FPC の `&` エスケープを使います（`t.&div(u)`、`t.&var(0)`）。
  op に `_` を付ける方法は使えません。末尾のアンダースコアはインプレースを
  意味するからです。修飾子もエスケープします。正しい識別子に `&` を付けても害はなく、
  FPC がどの修飾子をメソッド名として受け付けるかを推測せずに済みます **(H7、手順7で
  解決**：`&div`、`&var`、`&to`、`&set`、`&repeat`、`&absolute`、`&alias`、`&index` は
  コンパイルでき、`t.&div(u)` のように呼べる。`absolute`、`alias`、`index` は `&` なしでも
  コンパイルできる）。
  予約語と同じ引数名も同じ `&` エスケープにします：`out`（819 箇所）、`end`（31）、
  `to`（7）は `&out`、`&end`、`&to`。こうすると op 名も引数名も1つのエスケープ
  ルールで済みます（H12 で確認）。例外は `result`（3 op：`_linalg_det_result`、
  `_linalg_solve_ex_result`、`linalg_solve_ex_out`）。`&result` にしても識別子は
  `result` のままで、関数の戻り値のシンボルと衝突するので `result_` にします。
  必要な箇所には、手書きの分かりやすい別名（`DivBy`、`ToDevice`、`Variance`）を
  上に足せます。
- **引数名・out の結果名と `TTensor` のメンバー（決定。クラウドセッション3で改訂）。**
  素の `{$mode objfpc}` では、メソッドの引数に、それより前に宣言された record の
  メンバーと同じ名前（大文字小文字を無視）を使えません（`Dim` の横の `dim`、
  op `indices` の横の `indices`）。コンパイルが通るかは宣言の順番で変わります。
  最初の決定（ローカルセッション1）は `_` を足すルール（`dim_`、`indices_`、`pow__`）
  と `Dim` → `NumDims` の改名でした。これを **(H12、実測済み)** で置き換えます：
  `Tch.pas` に `{$modeswitch duplicatelocals}` を足す。これは Delphi モードのうち
  まさにこれを許す部分だけで、ほかは `objfpc` のままです。FPC 3.2.2 で実測
  （`tests/compiler/h12_*`、`xfail_h12_*`）：
  - 引数名や `out` の名前は、前後どちらに宣言されたメンバーとも同じにできる。
    op `indices` の横の `out indices` も、`pow`/`pow_` の横の引数 `pow` も通る。
    本体の中では裸の名前が引数、`Self.Dim` がメンバー。
  - スイッチが要るのはメソッドを宣言するユニット（`Tch.pas` とその `.inc`）だけ。
    利用側のユニットはどのモードでもよい。
  - *ローカル変数* がメンバーと同名になるのは `objfpc` では引き続きエラー
    （これを許すのは `{$mode delphi}` だけ）。手書きの本体がローカル変数で
    うっかりメンバーを隠すことはない。
  - *関数* の引数名 `result` は引き続き重複識別子（メンバーではなく戻り値の
    シンボル）。上の `result_` はそのため。
  - コンパイラのソースでこのスイッチ（`m_duplicate_names`）を見ているのは
    `symtable.pas` の3箇所だけ：引数とメンバーの重複チェックと、TP/Delphi の
    「関数と同名のローカル変数」の扱い。ほかには何も変わらない。
  結果：生成するシグネチャは PyTorch の引数名をそのまま保ち（`dim`、`indices`、
  `pow`）、生成器にメンバー向けの接尾辞ロジックはなく、手書きの API は `Dim` を
  使えます（`NumDims` から戻した）。`Tch.pas` の手書きコードでの注意：メンバーと
  同名の引数はその本体の中で黙ってメンバーを隠すので、`Self.Member` と書くか、
  手書きの引数にはメンバーと重ならない名前を付けます。
- 固定個数の複数テンソルを返す op（246 個、2〜7 個。例：`max_dim` → values、indices）は
  `procedure max_dim(dim: Int64; keepdim: Boolean; out values, indices: TTensor)`
  にします。出力の名前は、`Declarations.yaml` の `returns[].name` があればそれを使い、
  なければ `result0..N` にします。理由：Pascal には分割代入がなく、`out` が定石
  （`DecodeDate`、`DivMod`）で、op ごとに結果用の record を作ると 246 個の型が増えます。
  よく使う少数の op（`max_dim`、`sort`、`topk`、`lstm`）には、実際のコードで
  必要性が見えたら手書きの結果用 record を足せます。
  注意：FPC は `out` 引数を関数に入った時点で解放する **(H8、手順6で確認済み)** ので、
  レシーバーや入力を `out` 引数に渡す（`t.max_dim(1, False, t, i)`）と、本体が
  走る前にそれが解放されます。その場合は nil ハンドルのチェックにより、クラッシュではなく
  `ETorchError` になります。ドキュメントに書き、小細工はしません。
  あわせて確認済み：以前の値を持つ変数を `out` に渡すと、その値は解放されます
  （呼び出しの前後でハンドル数が変わらない）。
- **結果が渡したテンソルそのものである op（決定、クラウドセッション3）。**
  複数結果の 246 op のうち 97 は「out=」版（`max_dim_out`、`sort_values`、
  `topk_values`、`qr_q`、`linalg_solve_ex_out` など）で、結果名がすべて引数名でもあり、
  libtorch はまさにそのテンソルへのハンドルを返します。ops.tsv で実測：97 op すべてで
  *全部の* 結果が重なり、一部だけ重なる op はない。ルール：こういう op は
  **out 引数のない `procedure`** にする。生成した本体は呼び出し後に N 個の結果ハンドルを
  解放し（`TchFreeSlots`）、テンソルは呼び出し側がすでに持っている
  （`t.sort_values(V, I)` が `V` と `I` を埋める）。一部だけ重なる場合は生成器のエラー。
  結果1つの「out=」op（`add_out` など 800 以上）はこれまでどおり `TTensor` を返す
  （`out` への新しいハンドル。C++ の `Tensor&` と同じ）。
- デフォルト引数（クラウドセッション3で改訂）。gen.ml は各引数の `default` を正規化した
  文字列で ops.tsv に書き（5 章）、tchgen はデフォルト値を付けられる引数が *末尾に*
  連続する最大の範囲を Pascal のデフォルト引数にします。付けられる型：`Bool`、`Int64`、
  `Double`、`String`、`ScalarType`、`ScalarTypeOption`（`= kNone`）、`Layout`、
  `LayoutOption`（`= ltNone`）。付けられない型（そこで範囲が止まる）：record
  （`TOptInt64`、`TOptDouble`、`TOptIntList`、`TScalar`、`TDevice`）、オープン配列、
  `TTensor`（実測：FPC は record 引数のデフォルト値を拒否する）。Pascal の型で
  「なし」を表せない型の `::std::nullopt`（`bool?` 23 op、`str?` 50 op：C には
  ただの bool／空文字列が届く）には **デフォルトを付けない**。tch-rs と同じく
  呼び出し側が選ぶ。`at::Reduction::Mean` → `1`、`"constant"` → `'constant'`
  （C のエスケープを解く）。`out` 引数のある op にはデフォルトなし（デフォルトは
  最後の引数でなければならない）。渡したテンソルを埋める op には付く。2.13 での実測：
  479 op に1つ以上のデフォルトが付く。out 引数のある 149 op のうち 107 にはデフォルトが
  付いたはず（`topk`、`sort` など）で、手書きのラッパーで後から足せる。
- `TensorOptions` 引数は明示的なまま（`options_kind: TKind; const
  options_device: TDevice`。C の名前）にします。`kFloat`/CPU を既定にした手書きの
  `TTensor.zeros([2, 3])` オーバーロードは安く作れ、tch-rs の `FLOAT_CPU` に相当します。
  **生成された名前のオーバーロード（ローカルセッション2で実測）。** `objfpc` では
  record のメソッドのオーバーロードに `overload` 指令は要らない（宣言のどちらにも
  付けない／片方／両方、いずれでも `zeros([2, 3])` と `zeros([2, 3, 4], kFloat, Dev)`
  の解決は同じ）。それでも生成 op の手書きオーバーロードには、tchgen が読む目印として
  `overload;` を付ける：宣言に `overload;` がある手書きメンバーは意図したオーバーロード、
  それ以外で op と同名の手書きメンバーは衝突（エラー）。このため tchgen は複数行の
  宣言をまとめて読む（継続行をフィールドと誤認しなくなった）。マイルストーン1には
  CPU 上の `zeros`、`ones`、`empty`、`rand`、`randn` `(ASize; AKind = kFloat)` がある。
- **生成する本体（クラウドセッション3）。** ローカル変数はすべて `__` で終わる
  （`Outs__`、`P__`、`R__`、Scalar のハンドルとテンソルリストのポインタ配列は
  `<引数>__`）。YAML の引数名で `__` で終わるものはない（tchgen が確認）。
  レシーバーは常に `Self.Raw` と書き、組み込み関数は修飾する（`System.Ord`、
  `System.Length`、`System.PInt64`、`TchSys.PPTorchTensor`）。`ord` や `length` という
  引数があり、`duplicatelocals` の下では組み込み関数を隠してしまうため
  （`linalg_norm` がコンパイルできずに判明）。Scalar のハンドルは `try` の中で作り
  `finally` で解放する。テンソルのリストは nil チェックのあと `TTensorPtrArray` に
  写す（`TchTensorPtrs`、`TchTensorOptPtrs`）。「値あり・空」の `IntListOption` は
  nil でないポインタと長さ 0 で渡す（`TchOptIntListPtr`）。すべて `tests/mock` で
  動かしている。

### 4.5 ユニット構成

```
src/
  TchSys.pas                 L2 手書きの external 宣言
  TchSysGenerated.pas        L2 生成された external 宣言          （生成）
  Tch.pas                    L3 中核：TTensor, TDevice, TKind, TScalar,
                             ETorchError, 勾配モードの補助
  TchTensorGenerated_intf.inc  TTensor 内のメソッド宣言           （生成）
  TchTensorGenerated_impl.inc  メソッドの本体                     （生成）
  TchNN.pas                  TInit, TVarStore, TVarPath, TModule, 各レイヤー,
                             TSequential, TOptimizer（4.6）
  TchJit.pas                 TJitModule, TIValue, TTrainableJitModule（4.6）
gen/
  gen.ml, dune, dune-project  tch-rs の生成器のフォーク（+ ops.tsv 出力）
  ops.tsv                    tchgen が読む一覧                   （生成）
  tchgen.pas                 Pascal 生成器（5 章）
csrc/libtch/                 フォークした C ラッパー + CMakeLists.txt
tests/mock/                  モックの libtch + 生成層のテスト（libtorch 不要）
tests/jit/                   TchJit のテスト（本物の libtorch）。models/ = tch-rs の tests/foo*.pt
                             （tch-rs のライセンスファイルを隣に置く。4.6.8）
```

- 生成する record のメンバーは record の中で宣言しなければならないので、
  include ファイルを2つに分けています。生成した op を別ユニットの
  `record helper for TTensor` に置く案も検討しましたが、不採用です。FPC はある型に
  対して、スコープ内の *最後の* ヘルパーしか解決しないので、ユーザーが `TTensor` の
  ヘルパーを1つ定義しただけで 2,657 個の op がすべて黙って見えなくなります。
- オプティマイザは別の `TchOptim` ではなく `TchNN` に置きます。`TOptimizer` は
  var-store の学習対象変数の一覧とグループを必要とし（tch-rs と同じく、オプティマイザより
  後に作られた変数も遅延登録する）、それはユニットをまたいで公開しない方がよい
  内部状態だからです。tch-rs も同じ理由で `nn` に置いています。

### 4.6 nn、VarStore、オプティマイザ、JIT（決定）

tch-rs の形と、それに対応する Pascal：

| tch-rs | 役割 | Pascal | 理由 |
|---|---|---|---|
| `VarStore`（`Arc<Mutex<Variables>>`、device、kind） | 全パラメータを名前付きで所有 | `TVarStore = class` | 寿命が長く、明示的な寿命を持つ実体。モデルを使い終えたら `Free` する |
| `Path<'a>`（借用、`vec<String>` + group） | 名前空間。コピーが安い | `TVarPath = record`（所有しない `TVarStore` 参照 + ドット区切りのパス + group） | 値の意味論、所有権なし。`P.Sub('layer1')` / `P / 'layer1'` |
| `Entry::or_*` | 取得または作成 | `TVarPath.GetOrAdd(...)` | 別の型は不要 |
| ペイロード付きの `Init` enum | 初期化の方法 | `Kind` + フィールドと静的コンストラクタを持つ `TInit = record` | Pascal の列挙型はペイロードを持てない |
| `Module` / `ModuleT` トレイト | 順伝播 | `TModule = class abstract`。仮想メソッド `Forward(const X; Train: Boolean = False)` 1つ | Pascal にはブランケット実装がない。デフォルト引数で2つのトレイトをまとめる |
| `Linear`、`Conv2D`、`BatchNorm`、`LSTM`... の struct | `Tensor` フィールドを持つレイヤー | `TModule` を継承したクラス。パラメータは公開の `TTensor` フィールド（`Weight`、`Bias`） | 所有権の考え方は tch-rs と同じ：レイヤーと var-store がハンドルを共有する |
| `Sequential`（`Vec<Box<dyn Module>>`） | 合成 | `TSequential = class(TModule)`。子を所有する | 所有関係の木が明示的で、Pascal らしい |
| `Func`（クロージャのレイヤー） | その場限りのレイヤー | 普通の関数ポインタか `of object` メソッドを受け取る `TFuncModule` | FPC 3.2.2 には無名関数がない。`add_fn(|x| ...)` の代わりに名前付き関数か小さな `TModule` の派生クラスを使う |
| `Optimizer` + `OptimizerConfig` の struct | 学習 | `class function Adam(VS, LR; Beta1 = 0.9; ...)` というコンストラクタを持つ `TOptimizer = class` | Pascal のデフォルト引数がビルダーや設定用 struct の代わりになる |
| `no_grad(|| ...)`、`NoGradGuard` | 勾配モード | `SetGradEnabled(B): Boolean` + `NoGradGuard: IInterface` | 4.7 参照 |
| `CModule`、`TrainableCModule`、`IValue` | TorchScript | `TJitModule = class`、`TTrainableJitModule = class(TModule)`、タグ付き record の `TIValue` | 下記参照 |
| `Iter2` | ミニバッチ | `for .. in` 用に `GetEnumerator` を持つ `TBatchIter` | 後で |

上の形はクラウドセッション2で決めたものです。クラウドセッション4では、HANDOFF が
「まだ機械的には実装できない」としていた7点（初期化の式、ストアの内部、save/load、
オプティマイザ、レイヤー、sequential、ユニットとテスト）を、同じ tch-rs のコミットに
照らして決めました。以下のファイル名は tch-rs のものです。本物の libtorch がないと
確認できないことは **(H13)**〜**(H18)**、クラウドで FPC 3.2.2 上で計測したことは
*計測済み* と記します。すべて1つのユニット `TchNN` に置きます。

スケッチ（インターフェース。本体は 4.6.1〜4.6.7 に記述）：

```pascal
unit TchNN;
{$mode objfpc}{$H+}{$modeswitch advancedrecords}
uses SysUtils, Generics.Collections, TchSys, Tch;
type
  // --- 初期化（tch-rs nn/init.rs） ---
  TFanMode = (fmFanIn, fmFanOut);                              // FanInOut
  TInitDist = (idUniform, idNormal);                           // NormalOrUniform
  TNonLinearity = (nlReLU, nlLinear, nlSigmoid, nlTanh, nlSELU, nlExplicitGain);
  TInitKind = (ikConst, ikUniform, ikRandn, ikKaiming, ikOrthogonal);
  TInit = record
    Kind: TInitKind;
    A, B: Double;                 // Const: A; Uniform: lo, up; Randn: mean, std; Orthogonal: gain は A
    Dist: TInitDist;              // Kaiming のみ
    Fan: TFanMode;
    NonLin: TNonLinearity;
    Gain: Double;                 // nlExplicitGain 用
    class function Constant(V: Double): TInit; static;        // "Const" は予約語
    class function Uniform(Lo, Up: Double): TInit; static;
    class function Randn(Mean, Std: Double): TInit; static;
    class function Kaiming(ADist: TInitDist; AFan: TFanMode; ANonLin: TNonLinearity;
      AGain: Double = 0): TInit; static;
    class function KaimingUniform: TInit; static;   // Kaiming(idUniform, fmFanIn, nlReLU) = DEFAULT_KAIMING_UNIFORM
    class function KaimingNormal: TInit; static;    // Kaiming(idNormal, fmFanIn, nlReLU) = DEFAULT_KAIMING_NORMAL
    class function Orthogonal(AGain: Double = 1): TInit; static;
    function Make(const Dims: array of Int64; const ADevice: TDevice; AKind: TKind): TTensor;  // f_init
    procedure Apply(const T: TTensor);              // Init::set。その場で、NoGradGuard の下で
  end;
  function FanForDims(Fan: TFanMode; const Dims: array of Int64): Int64;   // FanInOut::for_weight_dims
  function NonLinearityGain(NL: TNonLinearity; ExplicitGain: Double = 0): Double;

  // --- var store（tch-rs nn/var_store.rs） ---
  TVarStore = class;

  TVarPath = record
  private
    FStore: TVarStore;            // 所有しない。パスより長く生きている必要がある
    FPath: String;                // 'encoder.layer1'（'' = ルート）
    FGroup: Integer;
  public
    function Sub(const Name: String): TVarPath;               // Name に '.' があれば例外
    class operator /(const P: TVarPath; const Name: String): TVarPath;
    function SetGroup(G: Integer): TVarPath;
    function Group: Integer; inline;                          // ローカルセッション3の追加、承認済み
    function Store: TVarStore; inline;
    function Device: TDevice;
    function Kind: TKind;
    function FullName(const Name: String): String;            // Path::path
    function Add(const Name: String; const T: TTensor; Trainable: Boolean): TTensor;
    function Variable(const Name: String; const Dims: array of Int64; const Init: TInit): TTensor; // var
    function Zeros(const Name: String; const Dims: array of Int64): TTensor;
    function Ones(const Name: String; const Dims: array of Int64): TTensor;
    function ZerosNoTrain(const Name: String; const Dims: array of Int64): TTensor;
    function OnesNoTrain(const Name: String; const Dims: array of Int64): TTensor;
    function RandnStandard(const Name: String; const Dims: array of Int64): TTensor;
    function Randn(const Name: String; const Dims: array of Int64; Mean, Std: Double): TTensor;
    function Uniform(const Name: String; const Dims: array of Int64; Lo, Up: Double): TTensor;
    function KaimingUniform(const Name: String; const Dims: array of Int64): TTensor;
    function KaimingNormal(const Name: String; const Dims: array of Int64): TTensor;
    function Orthogonal(const Name: String; const Dims: array of Int64; Gain: Double): TTensor;
    function VarCopy(const Name: String; const T: TTensor): TTensor;
    function TryGet(const Name: String; out T: TTensor): Boolean;   // Path::get
    function GetOrAdd(const Name: String; const Dims: array of Int64; const Init: TInit): TTensor; // entry().or_var
    procedure SetKind(AKind: TKind);        // この部分木の全変数
    procedure SetFloatKind(AKind: TKind);   // この部分木の浮動小数点の変数のみ
  end;

  TNamedTensor = record Name: String; Tensor: TTensor; end;
  TNamedTensorArray = array of TNamedTensor;

  TVarEntry = record
    Name: String;                 // ドット区切りの完全な名前
    Tensor: TTensor;
    Trainable: Boolean;
    Group: Integer;
  end;
  TVarEntryArray = array of TVarEntry;
  TNameIndex = specialize TDictionary<String, Integer>;

  TVarStore = class
  private
    FVars: TVarEntryArray;        // 登録順、追加のみ（named_variables + 順序）
    FTrainable: array of Integer; // FVars の添字、登録順（trainable_variables）
    FIndex: TNameIndex;           // 完全な名前 -> FVars の添字
    FDevice: TDevice;
    FKind: TKind;
    function AddEntry(const FullName: String; const T: TTensor; Trainable: Boolean;
      Group: Integer): TTensor;   // TVarPath.Add が使う
  public
    constructor Create(const ADevice: TDevice; AKind: TKind = kFloat);
    destructor Destroy; override;
    function Root: TVarPath;
    function Count: Integer;
    function TrainableVariables: TTensorArray;
    function Variables: TNamedTensorArray;                    // 登録順
    function TryGet(const FullName: String; out T: TTensor): Boolean;
    procedure RollbackTo(ACount: Integer);                    // 新しい Add を取り消す
    procedure Save(const FileName: String);
    procedure Load(const FileName: String);
    function LoadPartial(const FileName: String): TStringArray;   // 欠けていた名前
    procedure Freeze;
    procedure Unfreeze;
    procedure SetDevice(const ADevice: TDevice);
    procedure SetKind(AKind: TKind);                          // set_kind：全変数
    procedure SetFloatKind(AKind: TKind);                     // half/bfloat16/float/double
    procedure CopyFrom(Src: TVarStore);                       // VarStore::copy
    property Device: TDevice read FDevice;
    property Kind: TKind read FKind;
  end;

  // --- モジュールとレイヤー ---
  TModule = class abstract
  public
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; virtual; abstract;
  end;

  TLinearConfig = record WsInit, BsInit: TInit; HasBsInit: Boolean; Bias: Boolean; end;
  TPaddingMode = (pmZeros, pmReflect, pmReplicate, pmCircular);
  TConvConfig = record
    Stride, Padding, Dilation, Groups: Int64; Bias: Boolean;
    WsInit, BsInit: TInit; PaddingMode: TPaddingMode;
  end;
  TBatchNormConfig = record CudnnEnabled: Boolean; Eps, Momentum: Double; Affine: Boolean; WsInit, BsInit: TInit; end;
  TLayerNormConfig = record CudnnEnabled: Boolean; Eps: Double; ElementwiseAffine: Boolean; WsInit, BsInit: TInit; end;
  TEmbeddingConfig = record Sparse, ScaleGradByFreq: Boolean; WsInit: TInit; PaddingIdx: Int64; end;
  function DefaultLinearConfig: TLinearConfig;      // DefaultConvConfig、DefaultBatchNormConfig なども同様

  TLinear = class(TModule)
  public
    Weight, Bias: TTensor;        // バイアスがないレイヤーでは Bias.IsNil
    constructor Create(const P: TVarPath; InDim, OutDim: Int64); overload;
    constructor Create(const P: TVarPath; InDim, OutDim: Int64; const Cfg: TLinearConfig); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
  end;
  TConv2D = class(TModule)       // tch-rs のスカラー ConvConfig による Conv2D
  private
    FCfg: TConvConfig;
    FPadTwice: TInt64Array;       // reversed_padding_repeated_twice
  public
    Weight, Bias: TTensor;
    constructor Create(const P: TVarPath; InDim, OutDim, KSize: Int64); overload;
    constructor Create(const P: TVarPath; InDim, OutDim, KSize: Int64; const Cfg: TConvConfig); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
  end;
  TBatchNorm = class(TModule)    // Nd = 1, 2, 3 が batch_norm1d/2d/3d。それ以外の Nd は登録前に ETorchError
  public
    Weight, Bias, RunningMean, RunningVar: TTensor;
    constructor Create(const P: TVarPath; Nd: Integer; OutDim: Int64); overload;
    constructor Create(const P: TVarPath; Nd: Integer; OutDim: Int64; const Cfg: TBatchNormConfig); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
  end;
  TLayerNorm = class(TModule)
  public
    Weight, Bias: TTensor;
    constructor Create(const P: TVarPath; const NormalizedShape: array of Int64); overload;
    constructor Create(const P: TVarPath; const NormalizedShape: array of Int64; const Cfg: TLayerNormConfig); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
  end;
  TEmbedding = class(TModule)
  public
    Weight: TTensor;
    constructor Create(const P: TVarPath; NumEmbeddings, EmbeddingDim: Int64); overload;
    constructor Create(const P: TVarPath; NumEmbeddings, EmbeddingDim: Int64; const Cfg: TEmbeddingConfig); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
  end;

  TTensorFunc    = function(const X: TTensor): TTensor;
  TTensorFuncT   = function(const X: TTensor; Train: Boolean): TTensor;
  TTensorMethod  = function(const X: TTensor): TTensor of object;
  TTensorMethodT = function(const X: TTensor; Train: Boolean): TTensor of object;

  TFuncModule = class(TModule)   // Func / FuncT
  public
    constructor Create(F: TTensorFunc); overload;
    constructor Create(F: TTensorFuncT); overload;
    constructor Create(F: TTensorMethod); overload;
    constructor Create(F: TTensorMethodT); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
  end;

  TModuleList = specialize TObjectList<TModule>;

  TSequential = class(TModule)   // SequentialT：Train を全ての子に渡す
  private
    FLayers: TModuleList;         // OwnsObjects
  public
    constructor Create;
    destructor Destroy; override;
    function Add(M: TModule): TSequential;                    // 所有権を取る。Self を返す
    function AddFn(F: TTensorFunc): TSequential; overload;
    function AddFn(F: TTensorFuncT): TSequential; overload;
    function AddFn(F: TTensorMethod): TSequential; overload;
    function AddFn(F: TTensorMethodT): TSequential; overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
    function ForwardAll(const X: TTensor; Train: Boolean = False; N: Integer = -1): TTensorArray;
    function Count: Integer;
    property Items[I: Integer]: TModule read GetItem; default;
  end;

  // --- オプティマイザ（tch-rs nn/optimizer.rs、wrappers/optimizer.rs） ---
  TOptimizer = class
  private
    FOpt: PTorchOptimizer;
    FStore: TVarStore;            // 所有しない。オプティマイザをストアより先に解放する
    FVarsInOptimizer: Integer;    // variables_in_optimizer
    {$push}{$warn 3018 off}       // 「Constructor should be public」：API は下の class function（4.6.4）
    constructor CreateRaw(AOpt: PTorchOptimizer; VS: TVarStore);
    {$pop}
    procedure AddMissingVariables;
  public
    class function Sgd(VS: TVarStore; LR: Double; Momentum: Double = 0; Dampening: Double = 0;
      WeightDecay: Double = 0; Nesterov: Boolean = False): TOptimizer; static;
    class function Adam(VS: TVarStore; LR: Double; Beta1: Double = 0.9; Beta2: Double = 0.999;
      WeightDecay: Double = 0; Eps: Double = 1e-8; AmsGrad: Boolean = False): TOptimizer; static;
    class function AdamW(VS: TVarStore; LR: Double; Beta1: Double = 0.9; Beta2: Double = 0.999;
      WeightDecay: Double = 0.01; Eps: Double = 1e-8; AmsGrad: Boolean = False): TOptimizer; static;
    class function RmsProp(VS: TVarStore; LR: Double; Alpha: Double = 0.99; Eps: Double = 1e-8;
      WeightDecay: Double = 0; Momentum: Double = 0; Centered: Boolean = False): TOptimizer; static;
    destructor Destroy; override;                             // ato_free
    procedure ZeroGrad;
    procedure Step;
    procedure BackwardStep(const Loss: TTensor);
    procedure BackwardStepClip(const Loss: TTensor; MaxValue: Double);
    procedure BackwardStepClipNorm(const Loss: TTensor; MaxNorm: Double);
    procedure ClipGradValue(MaxValue: Double);
    procedure ClipGradNorm(MaxNorm: Double);
    procedure SetLearningRate(LR: Double);
    procedure SetLearningRateGroup(Group: Integer; LR: Double);
    procedure SetMomentum(M: Double);                         // Adam/AdamW では beta1
    procedure SetMomentumGroup(Group: Integer; M: Double);
    procedure SetWeightDecay(WD: Double);
    procedure SetWeightDecayGroup(Group: Integer; WD: Double);
    function TrainableVariables: TTensorArray;
  end;
```

決定事項と理由（全体の形）：
- **`TVarStore` はクラス、`TVarPath` は record。** ストアは同一性と可変の状態を持ち、
  所有者がはっきりしています。パスは接頭辞とグループを運ぶだけの使い捨ての値です。
  パスは素のクラス参照を持つので、「ストアはそのパス、レイヤー、オプティマイザより
  長く生きる」という規則は強制ではなくドキュメントで示します（tch-rs のライフタイム
  `'a` と同じで、コンパイラのチェックがないだけ）。
- **`Module` と `ModuleT` の代わりに、`Train: Boolean = False` 付きの `Forward` 1つ。**
  `Train` を使わないレイヤーは無視すればよいだけです。派生型経由の呼び出しで
  デフォルト値が効くよう、オーバーライドでもデフォルト値を繰り返す必要があります **(H9、
  手順7で解決**：デフォルト値を繰り返せば、基底型からも派生型からも `Forward(X)` と
  呼べる。繰り返さないオーバーライドは、基底型経由なら動くが、`Derived.Forward(X)` は
  コンパイルエラーになる）。
  PyTorch 風にモジュールに `Training` フラグを持たせる案も検討しましたが不採用です。
  フラグを伝播させるには子の登録の仕組み（Python では `__setattr__` の魔法）が必要で、
  Pascal ではそれを全部書き下すことになるからです。クラウドセッション4で決着：
  `TSequential` が `Train` を全ての子に渡し（4.6.6）、ユーザーの `TModule` は明示的に
  渡す。それ以上は不要です。
- **レイヤーはテンソル（参照カウント付き）以外何も所有しないクラス。** tch-rs と同じく
  `TVarPath` を受け取って作られ、自分のパラメータを登録します。`TSequential` は子を
  所有します。ユーザーのモデルは `TModule` の派生クラスで、コンストラクタで
  サブレイヤーを作り、デストラクタで解放します。Lazarus のコンポーネントと同じ型です。
- **設定** は `Default*` 関数を持つ record にします（Pascal の record はフィールドに
  デフォルト値を持てない）。よくある使い方には設定なしのオーバーロードを用意します。
  オプティマイザは選択肢が平坦なので、代わりにデフォルト引数を使います。
- **変数名** は区切りに `.` を使い、`.ot` ファイルには `|` で書きます。tch-rs と
  まったく同じなので、ファイルは tch-rs や `Tensor::save_multi` の読み手と互換です。
- **スレッドセーフ性：** tch-rs は Rust がこの問題を避けさせないので `Variables` を
  mutex で包んでいます。Pascal の最初の版では `TVarStore` をスレッドセーフでないと
  明記します。API を変えずに `TCriticalSection` を後から足せます。
- **JIT。** `TJitModule` はクラスです（インスタンスは少なく、ファイルのように
  明示的な寿命を持つ）。`TIValue` はタグ付き record（`Tag`、`Tensor`、`I`、`D`、`B`、
  `S`、`Items: array of TIValue`、`Tensors: TTensorArray` など）で、静的コンストラクタ
  （`TIValue.Tuple([...])`）、`TTensor`、`Int64`、`Double`、`Boolean`、`String` からの
  暗黙の `:=` 演算子、タグが合わなければ例外を投げる `As*` アクセサを持ちます。
  **(H10)** 自分自身の型の動的配列を含む record が 3.2.2 でコンパイルできる必要があります。
  だめなら fpjson 風のクラス階層にします。**(H10) 解決**（手順7）：コンパイルでき、
  入れ子（タプルのタプル）も作れる。ドキュメントに書くべき意味論：`W := V` は `Items` を
  共有する（動的配列は参照カウントで、コピーオンライトではない）ので、`W.Items[0]` に
  書くと `V` も変わる。`TIValue` は作ったあとは変更しないものとして扱う。`TTrainableJitModule` は `NamedParameters` を
  `TVarPath` に登録し、`TModule` を継承するので、スクリプト化したモデルも他のレイヤーと
  同じく `TOptimizer` で微調整できます。マイルストーン2の範囲外です。機械的な設計は
  4.6.8（クラウドセッション5）。

#### 4.6.1 初期化（`TInit`）、`src/nn/init.rs` より

- **Fan**（`FanInOut::for_weight_dims`）：`Receptive := Dims[2..] の積`
  （次元が3未満なら 1）。`fmFanIn` は `Length(Dims) < 2` なら 1、そうでなければ
  `Dims[1] * Receptive`。`fmFanOut` は `Length(Dims) = 0` なら 1、そうでなければ
  `Dims[0] * Receptive`。したがって線形層の重み `[Out, In]` の fan-in は `In`、
  畳み込みの重み `[Out, In div Groups, K, K]` の fan-in は `In div Groups * K * K`。
- **Gain**（`NonLinearity::gain`）：ReLU `sqrt(2)`、Tanh `5/3`、Linear と Sigmoid `1`、
  SELU `0.75`、ExplicitGain `g`。*実測*（全体レビュー）：FPC は `5.0 / 3.0` を Single で畳み込む
  （1.6666666269）ので、コードは `Double(5) / 3` と書く。`tests/nn` が全ゲインを 1e-12 で確認する。
- **`Make(Dims, Device, Kind)`** は tch-rs の `f_init` を op 単位でなぞります
  （生成 op の名前は `TchTensorGenerated_intf.inc` のとおり）：

  | `TInit` | テンソル |
  |---|---|
  | `Constant(0)` | `TTensor.zeros(Dims, Kind, Device)` |
  | `Constant(1)` | `TTensor.ones(Dims, Kind, Device)`（tch-rs は `abs(c - 1) <= f64::EPSILON` で判定。`A = 1.0` でも同じテンソルになる） |
  | `Constant(c)` | `TTensor.ones(...).mul_scalar(c)` |
  | `Uniform(Lo, Up)` | `TTensor.zeros(...).uniform_(Lo, Up)` |
  | `Randn(0, 1)` | `TTensor.randn(Dims, Kind, Device)` |
  | `Randn(M, S)` | `TTensor.randn(...).mul_scalar(S).add_scalar(M)` |
  | `Kaiming(idUniform, Fan, NL)` | `Std := Gain / sqrt(FanForDims(Fan, Dims))`、`Bound := sqrt(3) * Std`、`TTensor.zeros(...).uniform_(-Bound, Bound)` |
  | `Kaiming(idNormal, Fan, NL)` | `TTensor.randn(...).mul_scalar(Std)` |
  | `Orthogonal(G)` | 下記 |

  したがって線形層の重み `[Out, In]` への `KaimingUniform` は `±sqrt(6 / In)` の範囲から
  引きます（gain `sqrt(2)`、fan-in `In`）。テストで手計算できる範囲です。
- **Orthogonal**（`Init::Orthogonal`）：`Length(Dims) < 2` なら
  `ETorchError('Only tensors with 2 or more dimensions are supported')`。
  `Rows := Dims[0]`、`Cols := Dims[1..] の積`。
  `F := TTensor.empty([Rows, Cols], Kind, Device).normal_(0, 1)`。
  `Rows < Cols` なら `F := F.t_`。`TTensor.linalg_qr(F, 'reduced', Q, R)`
  （`out Q, R` を持つクラス手続き）。`Ph := R.diag(0).sign`。`Q.mul_(Ph)`
  （最後の次元でブロードキャスト。tch-rs の `q *= ph`）。`Rows < Cols` なら
  `Q := Q.t_`。`Q.mul_scalar_(G)`。`Result := Q.contiguous.view(Dims)`。
  **明示する差異：** tch-rs の `f_init` は `Dims` が3次元以上でも 2-D の `[Rows, Cols]`
  を返します（`Init::set` が `view_as` で形を直す）。PyTorch の `orthogonal_` は要求された
  形を保つので、`Make` は最後に `.view(Dims)` を付けます（2-D なら何もせず、両者は一致）。
  **(H14)**：本物の libtorch で `[3, 5]` なら `Q·Qᵀ = I`、`[5, 3]` なら `Qᵀ·Q = I`
  （`allclose(…, 1e-5)`）。
  **(H14) 解決**（ローカルセッション3）：どちらも 1e-5 以内（`eye` との差の最大絶対値）、
  形は `Dims` のまま。`[2, 3, 2]` で gain 2 なら形を保ち、各行のノルムは 2。
- **`Make` に `NoGradGuard` は不要：** 中で作るテンソルはすべて `requires_grad = False`
  なので履歴は記録されません（tch-rs の `f_init` にも `no_grad` はなく、gain の乗算を
  囲む冗長なものがあるだけ）。`requires_grad` はあとで `TVarPath.Add` が設定します。
- **`Apply(T)`** は tch-rs の `Init::set`（既存の変数をその場で初期化し直す：`fill_`、
  `uniform_`、`randn_like * std + mean` の `at_copy_`、Orthogonal は
  `Make(T.Shape, T.Device, T.Kind)` の `at_copy_`、Kaiming は fan を `T.Shape` から取る）。
  自前の `NoGradGuard` の下で実行します。対象は普通 requires_grad を持つ葉で、そのような
  葉へのその場演算は libtorch で例外になるからです。tch-rs は `no_grad` を呼び出し側に
  任せています（テストは `init` を `no_grad` で包む）が、Pascal 版は自分でやります。
  **(H17)**：ガードなしで失敗し、ありで成功することを確認。このために `at_copy_` を包む
  手書きの `TTensor.CopyFrom(const Src: TTensor)` を `Tch.pas` に足します（生成 op に
  `copy_` はなく、`_copy_from` は別の識別子なので tchgen の名前チェックは通る）。
  **(H17) 解決**（ローカルセッション3）：ガードなしで学習対象のリーフに `fill_` すると
  `ETorchNativeError`「a leaf Variable that requires grad is being used in an in-place
  operation.」。`Apply` はすべての `TInit` で成功し、その後も変数は勾配を要求する。
- **Kind。** `TVarPath.Variable` などはストアの `Kind` を渡します（tch-rs の `f_var` は
  `self.kind()`）。tch-rs は `zeros_no_train`、`ones_no_train`、`Entry::or_var` で
  `Kind::Float` を直書きしていますが、Pascal 版はどこでもストアの kind を使います
  （差異。デフォルトの `kFloat` では同じ）。tch-rs の `Entry::or_kaiming_uniform` は
  *normal* のデフォルトを使っています（上流の書き間違い）。`GetOrAdd` は明示的な `TInit`
  を取るので、この問題は生じません。

#### 4.6.2 `TVarStore` の内部、`src/nn/var_store.rs` より

- **tch-rs の状態：** `named_variables: HashMap<String, Tensor>`（順序なし）と、登録順の
  `trainable_variables: Vec<Var { tensor, group }>`。オプティマイザは遅延追加のために
  この順序と vector の長さに依存しています。
- **コンテナ（決定。クラウドセッション4の M2 で計測）：** 登録順で追加のみの
  `FVars: array of TVarEntry`（要素は削除しない）、学習対象の要素の添字を登録順に並べた
  `FTrainable: array of Integer`（= tch-rs の `trainable_variables`）、名前の検索用に
  `Generics.Collections` の `FIndex: specialize TDictionary<String, Integer>`。
  FPC 3.2.2 で計測：`TDictionary<String, Integer>` はコンパイルでき、キーは大文字小文字を
  区別し（`weight` と `Weight` は別のキー）、重複する `Add` は `EListError` を投げる。
  `TTensor` フィールドを持つ record の動的配列は `SetLength` で伸ばしてもすべての
  ハンドルを保持し、配列を空にするとすべて解放する。`TList<TTensor>` も動く
  （`IndexOf` は record のバイト列、つまりハンドルを比較するので同一性比較になる）が
  不要。これで「等価性とコンテナ」の論点は閉じました：`TTensor` に `=` は要りません。
  `Variables` と `TrainableVariables` は登録順で返します（tch-rs の `variables()` は
  HashMap なので、順序が決まるのは無害な改善）。
- **`Add(Name, T, Trainable)`**（`Path::add`）：完全な名前は `FPath + '.' + Name`
  （ルートでは `Name` のみ）。すでに存在すれば `<完全名>__<Count>` になります（tch-rs：
  `format!("{}__{}", path, named_variables.len())`）。tch-rs の `save_and_load_var_store`
  テストは `t123` を2回登録して4変数になることを期待しているので、tch-rs が書いた
  ファイルにはこの名前が含まれうるため、規則をそのまま保ちます。`<完全名>__<Count>` も
  既にあれば（例：`x`、`x__2`、もう一度 `x`）、次の空いている番号を使う。確認はすべて
  ストアを変える前に行う（全体レビューの後で追加。そこで辞書のエラーによりストアが
  半端な状態になることが見つかった）。`Trainable` なら
  `T.set_requires_grad(True)`（生成 op。その場で効き、返るハンドルは捨てる）を呼び、
  添字を `FTrainable` に追加します。関数は `T` 自身を返します：レイヤー、ストア、
  呼び出し側がハンドルを共有します（tch-rs の `shallow_clone` は Rust の所有権のためだけに
  あるもの）。
- **名前の検証：** `Sub` とすべての変数名は、文字列に `.` が含まれていれば `ETorchError`
  を投げます（tch-rs は panic："sub name cannot contain ."、"variable name cannot
  contain ."）。tch-rs より厳しい点（明示）：`|` も拒否し（save/load の往復で `.` に
  なってしまう）、空文字列も拒否します。検査は `TVarPath.FullName` にあり、パスの操作は
  すべてそこを通るので、`TVarPath.TryGet('a.b')` は False を返す代わりに例外を投げます
  （tch-rs の `Path::get` は文字列を連結するだけ。ドットを含む名前は追加され得ないので、
  例外にするのが一貫した選択）。ストア側の `TVarStore.TryGet(FullName)` はドット区切りの
  完全名を受け取り、検査しません。`AddEntry` はテンソルを `TchCheckArg` で検査します
  （4.2：さもなければ `set_requires_grad` が nil ハンドルへの最初の C 呼び出しになる）。
  `TVarPath.Group` は `Device`/`Kind` と並んでグループを返します。この3点はローカル
  セッション3の追加で、クラウドセッション5で承認しました。
- **`GetOrAdd(Name, Dims, Init)`**（`Entry::or_var`）：完全名で既存のテンソルがあれば、
  `Dims` と `Init` が何であれそれを返します（tch-rs のテスト `var_store_entry`：2回目の
  `or_zeros(&[1, 5, 9])` は `[3, 1, 4]` のテンソルを返す）。なければ学習対象の変数を
  追加します。
- **`RollbackTo(ACount)`**（tch-rs に対応物なし。全体レビューの後、2026-10-13 に追加）：
  ストアの変数が `ACount` 個だった時点より後に登録された変数を、新しいものから順に、
  エントリ、名前の索引、`FTrainable` から取り除きます。`ACount < 0` は 0 とみなし、
  `ACount >= Count` なら何もせず、例外は出しません。印より後に追加された変数だけが
  消えるので、それ以前からあった変数（例：`GetOrAdd` が返したもの）は残ります。
  レイヤーのコンストラクタは `Mark := Count` を記録し、失敗したときにこれを呼びます
  （4.6.5）。自作のモジュールも同じ型で使えます。
- **`Freeze` / `Unfreeze`：** `FTrainable` の全要素に `set_requires_grad(False / True)`。
  要素は学習対象のままで、オプティマイザにも残ります（libtorch のオプティマイザは `grad`
  が未定義のパラメータを飛ばす。**(H18)**：`Freeze; Step` は値を変えず、例外も出ない）。
  その場で行い、ハンドルは変わりません。**(H18) 解決**（ローカルセッション3）：
  `ZeroGrad; Freeze` のあと `A * E`（E は凍結していないテンソル）を逆伝播すると
  `A.grad` は未定義のまま。`Step` は `A` を変えず、例外も出ない。
- **`SetDevice(D)`**（`set_device`）：全要素に `T.set_data(T.&to(D))`（生成 op の
  `set_data` と `&to`）、その後 `FDevice := D`。`set_data` は *同じ* C++ テンソル
  オブジェクトの裏のストレージを差し替えるので、ハンドルを共有するすべての `TTensor`
  （レイヤー、オプティマイザのパラメータグループ）が移動後のデータを見ます。勾配ガードは
  不要です（`set_data` は autograd の op ではない）。tch-rs と同じ注意点：オプティマイザの
  状態バッファは移動しないので、オプティマイザは `SetDevice` のあとで作ること。
  **(H13)**：`SetDevice` のあとレイヤーの `Weight` とストアの要素が新しいデバイスを示し、
  `SetKind(kDouble)` より前に作ったオプティマイザがその変数をまだ更新できる。
  **(H13) 解決**（ローカルセッション3、CPU のみ）：`SetKind(kDouble)` のあと `TLinear`
  の `Weight`（同じハンドル）は `kDouble` になり、変換前に作った SGD がそれを手計算どおり
  `[0.9, 0.8]` に更新し、`kDouble` のまま。`SetDevice(Cpu)` 後もハンドルは使える。実際の
  デバイス移動は 4.8 の GPU テスト項目 5。
- **`SetKind(K)`**（`set_kind` → ルートの `Path::set_kind`）：全要素に
  `T.set_data(T.totype(K))`、その後 `FKind := K`。**`SetFloatKind(K)`**（tch-rs の
  `half` / `bfloat16` / `float` / `double`）：`is_floating_point` が真の要素のみ。
  明示する差異：tch-rs の `half()` は *新しい* 変数のデフォルト kind を `Float` のままに
  しますが、`SetFloatKind` は `FKind` も設定します。`TVarPath.SetKind` / `SetFloatKind`
  は部分木に限定します：名前がパスと等しいか、パス + `.` で始まる要素（tch-rs は素の
  `starts_with` で、パス `a` が `ab.x` にも一致する。修正、明示）。
- **`CopyFrom(Src)`**（`VarStore::copy`）：1回目のパスで `Self` のすべての名前が `Src` に
  あることを確認し、なければ何もコピーする前に
  `ETorchError('variable <name> not found in source var-store')` を投げます（tch-rs も
  同じ2パス）。2回目のパスは `NoGradGuard` の下で `Dst.CopyFrom(SrcT.&to(FDevice))`。
- **`Destroy`** は `FIndex` を解放します。配列を空にするとストアの参照が解放され、
  レイヤーと共有しているテンソルは生き続けます。解放済みのストアを指したままの
  `TVarPath` の値はぶら下がりポインタです（上記のとおりドキュメントで示す）。
  `Count = Length(FVars)`（tch-rs の `len()`）。

#### 4.6.3 保存と読み込み、`var_store.rs` と `wrappers/tensor.rs` より

- **`Save(FileName)`**（`VarStore::save` → `Tensor::save_multi`）：*すべての* 要素を
  登録順に、名前の `.` を `|` に置き換えて `at_save_multi(tensors, names, n, filename)`。
  Pascal 側は `array of AnsiString` を生かしたまま、その中を指す `array of PChar` を
  渡します。tch-rs は `.safetensors` 拡張子に対して Rust コードで safetensors を書きますが、
  libtch にその入口はないので、この拡張子は
  `ETorchError('safetensors files are not supported')` を投げます。
- **読み込み**（`VarStore::named_tensors`）：拡張子で分岐、tch-rs とまったく同じ：
  `.bin` / `.pt` → `at_loadz_callback_with_device`（Python から書き出した pickle の zip）、
  `.safetensors` → `ETorchError`、それ以外 →
  `at_load_callback_with_device(filename, data, @LoadCallback, FDevice.ToC)`。使わないので
  `TchSys` にも宣言しないもの：`at_load_multi`、`at_load_multi_`（tch-rs も使わない）と、
  デバイスなしの2つのコールバック形式（デバイスありの形式で足りる）。テンソルはストアの
  デバイス上に届きます。ファイル内の余分な名前は無視します。
- **コールバック**（tch-rs の `add_callback`。クラウドセッション4の M1 で、トランポリンを
  3回呼ぶ C のハーネスを使って計測）：

  ```pascal
  // TchSys
  TTorchLoadCallback = procedure(data: Pointer; name: PChar; t: PTorchTensor); cdecl;
  procedure at_load_callback_with_device(filename: PChar; data: Pointer;
    f: TTorchLoadCallback; device_id: cint); cdecl; external LibTch;
  // TchNN の implementation
  type
    TLoadContext = class
      Items: TNamedTensorArray;
      Error: Exception;                 // 取得した例外オブジェクト。nil = なし
    end;
  procedure LoadCallback(data: Pointer; name: PChar; t: PTorchTensor); cdecl;
  var Ctx: TLoadContext; N: String; T: TTensor;
  begin
    Ctx := TLoadContext(data);
    try
      T := TTensor.FromRaw(t);          // どの経路でもハンドルを所有する（2章）
      if Ctx.Error <> nil then Exit;    // 前のコールバックが失敗した：以後は飛ばす
      N := StringReplace(StrPas(name), '|', '.', [rfReplaceAll]);
      SetLength(Ctx.Items, Length(Ctx.Items) + 1);
      Ctx.Items[High(Ctx.Items)].Name := N;
      Ctx.Items[High(Ctx.Items)].Tensor := T;
    except
      Ctx.Error := Exception(AcquireExceptionObject);
    end;
  end;
  ```

  C の呼び出しから戻ったら：無条件に `P := get_and_reset_last_err`（どの経路でも
  スロットを空にしておく）。`Ctx.Error <> nil` なら `tchf_free(P)` し、オブジェクトを
  コンテキストから取り出して `raise`。そうでなく `P <> nil` なら `TchRaiseNative(P)`。
  計測結果：クラスのインスタンスは `data` を通して無傷で届く。トランポリン内で投げた
  例外はそこで捕まり、取得したオブジェクトは C のフレームを通って戻ったあとも生きていて、
  呼び出し後にクラスとメッセージを保ったまま再 raise できる。以後のコールバックは
  飛ばされる。渡されたハンドルはすべて所有される。借用の `name` はコールバックが
  戻る前にコピーします。
- **ストアへのコピー**（`load_internal`、`load_partial`、
  `copy_data_with_precision_update`）。`Load`：1回目のパスでストアのすべての名前が
  読み込んだ一覧にあることを確認し、なければ何も変更する前に
  `ETorchError('variable <name> not found in <file>')` を投げます（tch-rs は HashMap の
  順序で最初に欠けた名前で止まり、それより前のものは更新済みのまま。2パスにすれば
  決定的になる）。その後、各要素について `NoGradGuard` の下で
  `Dst.set_data(Dst.totype(Src.Kind))` してから `Dst.CopyFrom(Src)`：コピー先が
  *ファイルの* kind になるので、`kFloat` のストアが半精度のファイルを読むと `kHalf` に
  なります（tch-rs のテスト `save_and_load_var_store` の後半）。`LoadPartial`：1回目の
  パスなしで同じことをし、欠けていた名前を登録順に返します（tch-rs の
  `save_and_load_partial_var_store_incomplete_file` は `['a.b.t2']` を期待）。
  **(H15)**：本物の libtorch での精度の更新。
  **(H15) 解決**（ローカルセッション3）：`SetFloatKind(kHalf)` して保存し、新しい
  `kFloat` のストアに `Load` すると、両変数とも `kHalf` で平均は 42 と 2（tch-rs の
  `save_and_load_var_store` と同じ）。

#### 4.6.4 オプティマイザ、`nn/optimizer.rs`、`wrappers/optimizer.rs`、`torch_api.cpp` より

- **L2：** `TchSys` に `PTorchOptimizer = ^TTorchOptimizerOpaque;`（既存の `PTorchTensor` と
  同じ流儀、3章）と、
  `torch_api.h` の宣言どおりの external：

  ```pascal
  function ato_sgd(learning_rate, momentum, dampening, weight_decay: Double;
    nesterov: cint): PTorchOptimizer; cdecl; external LibTch;
  function ato_adam(learning_rate, beta1, beta2, weight_decay, eps: Double;
    amsgrad: Boolean): PTorchOptimizer; cdecl; external LibTch;      // C++ の bool（2章）
  function ato_adamw(...ato_adam と同じ...): PTorchOptimizer; cdecl; external LibTch;
  function ato_rms_prop(learning_rate, alpha, eps, weight_decay, momentum: Double;
    centered: cint): PTorchOptimizer; cdecl; external LibTch;
  procedure ato_add_parameters(opt: PTorchOptimizer; t: PTorchTensor; group: csize_t); cdecl; external LibTch;
  procedure ato_set_learning_rate(opt: PTorchOptimizer; learning_rate: Double); cdecl; external LibTch;
  procedure ato_set_learning_rate_group(opt: PTorchOptimizer; group: csize_t; learning_rate: Double); ...
  procedure ato_set_momentum(opt: PTorchOptimizer; momentum: Double); ...
  procedure ato_set_momentum_group(opt: PTorchOptimizer; group: csize_t; momentum: Double); ...
  procedure ato_set_weight_decay(opt: PTorchOptimizer; weight_decay: Double); ...
  procedure ato_set_weight_decay_group(opt: PTorchOptimizer; group: csize_t; weight_decay: Double); ...
  procedure ato_zero_grad(opt: PTorchOptimizer); ...
  procedure ato_step(opt: PTorchOptimizer); ...
  procedure ato_free(opt: PTorchOptimizer); ...
  ```

  `ato_free`（素の `delete`）以外はすべて `PROTECT` 付きなので、毎回 `TchCheck`。
  コンストラクタはエラー時に `nullptr` を返しますが、ポインタを見る前に `TchCheck` が
  例外にします。C++ の `bool` に対する `Boolean` 引数は手順4で計測済み
  （`at_autocast_set_enabled`）。
- **構築**（`OptimizerConfig::build`）：C のオプティマイザを作り、`FTrainable` の各要素を
  順に `ato_add_parameters(FOpt, Tensor.Raw, Group)`、
  `FVarsInOptimizer := Length(FStore.FTrainable)`。`ato_add_parameters` は `group` までの
  パラメータグループをデフォルトの複製として作るので、グループは飛び飛びでもよい
  （tch-rs と同じ）。`CreateRaw(AOpt, VS)` は4つの class function が使う private な
  コンストラクタで、FPC 3.2.2 は `(3018) Constructor should be public` と警告します
  （クラウドセッション5で計測：`strict private` でも同じ）。決定：private のまま — API は
  factory であり、生ポインタを取る public なコンストラクタは API にしない — 宣言を
  `{$push}{$warn 3018 off} … {$pop}` で囲んで警告を消します（計測：警告は出なくなる）。
- **遅延追加**（`add_missing_variables`）：`ZeroGrad`、`Step`、3つの `BackwardStep*` は
  まず `FStore.FTrainable[FVarsInOptimizer..]` をそれぞれのグループで追加し、カウントを
  更新します。`ClipGrad*` とセッターはしません。これは `TVarStore` の private
  フィールドを読むので、`TOptimizer` は `TchNN` に置きます（4.5）。
- **デフォルト値**（`nn/optimizer.rs` の `impl Default`）：SGD は momentum 0、
  dampening 0、weight decay 0、nesterov false。Adam は β₁ 0.9、β₂ 0.999、weight decay 0、
  eps 1e-8、amsgrad false。**AdamW は weight decay 0.01**、残りは Adam と同じ。RmsProp は
  alpha 0.99、eps 1e-8、weight decay 0、momentum 0、centered false。Pascal の引数の順序は
  tch-rs の struct に従い、`build(vs, lr)` と同じく `LR` を先頭にします。
- **`ClipGradValue(Max)`**（`clip_grad_value`）：学習対象の各要素について
  `G := T.grad; if G.Defined then G.clamp_(-Max, Max)`。
  **`ClipGradNorm(Max)`**（`clip_grad_norm`）：定義済みの各勾配の `G.norm`（引数なしの
  生成 op `norm`。平坦化した勾配の2ノルム）を集める。1つもなければ終了（tch-rs は空の
  リストの `stack` で panic する）。`Total := TTensor.stack(Norms, 0).norm.DoubleValue([])`、
  `Coef := Max / (Total + 1e-6)`、`Coef < 1` なら定義済みの各勾配に
  `G.mul_scalar_(Coef)`。どちらも `NoGradGuard` の下で実行します（tch-rs はノルム版だけ。
  PyTorch の `clip_grad_value_` も `@torch.no_grad()`）。tch-rs の `tests/nn_tests.rs`
  （`gradient_clip_test`）から手計算できる数値：`v1 = [1, 1]`、`v2 = [1]`、
  `v3 = [-1, -1]`、`loss = sum(cat([v1, 2·v2, 2·v3])²)` → 勾配は `[2, 2]`、`[8]`、
  `[-8, -8]`。`ClipGradValue(4)` → `[2, 2]`、`[4]`、`[-4, -4]`。`ClipGradNorm(1)`：
  全体のノルム `sqrt(4+4+64+64+64) = sqrt(200) = 14.1421`、係数 `0.070711` →
  `[0.1414, 0.1414]`、`[0.5657]`、`[-0.5657, -0.5657]`（小数4桁に丸め）。
- **セッター：** `SetLearningRate`（デフォルトと全グループ）、`SetLearningRateGroup`、
  `SetMomentum`（Adam/AdamW では β₁。libtch の `ato_set_momentum` のとおり）、
  `SetMomentumGroup`、`SetWeightDecay`、`SetWeightDecayGroup`。毎回 `TchCheck`。
  **`torch_api.cpp` を読んでいて見つけたフォークのパッチ：** `ato_set_momentum_group` の
  SGD の分岐が `} else if` ではなく `} if (auto sgd = ...)` になっているため、Adam、
  AdamW、RMSprop では値を設定したあとに `"unexpected optimizer"` を投げてしまいます
  （上流 tch-rs のバグ）。フォークでは `} else if` に直します（1トークン、
  `torch_api.cpp` の 564 行目）。**(H16)**：パッチ前のビルドでは Adam のオプティマイザへの
  `SetMomentumGroup(0, …)` が `ETorchNativeError('unexpected optimizer')` を投げ、
  パッチ後は投げない。
  **(H16) 解決**（ローカルセッション3）：パッチ前のソースのビルドに対して
  `build/nn_test h16` は「unexpected optimizer」で失敗し、パッチ後の `build/libtch` では通る。
- **`BackwardStep(Loss)`**：遅延追加、`ato_zero_grad`、`Loss.Backward`、`ato_step`。
  `BackwardStepClip` / `BackwardStepClipNorm` は backward と step の間にクリッピングを
  挟みます。`TrainableVariables` はストアのものを返します。`Destroy` は `ato_free` を
  呼び、ストアには触れません。パラメータグループは C++ の `Tensor` のコピーを持つので、
  ストアを先に解放しても libtorch のメモリは安全ですが、遅延追加が解放済みの `TVarStore`
  を参照してしまいます：オプティマイザをストアより先に解放すること（ドキュメントに書く）。

#### 4.6.5 マイルストーン2のレイヤー

対象：`TLinear`、`TConv2D`、`TBatchNorm`（Nd 1/2/3）、`TLayerNorm`、`TEmbedding`、
関数としての dropout（ユーザーの `Forward` の中で `X.dropout(P, Train)`、または
`TTensorFuncT` で `Seq.AddFn(@Drop)`）、それに `TFuncModule` と `TSequential`（4.6.6）。
同じ型でマイルストーン3に回すもの：`TConv1D` / `TConv3D` と次元ごとの `ConvConfigND`、
`TConvTranspose`、`TGroupNorm`（`group_norm` 上の `TLayerNorm` と同一）、
`TLSTM` / `TGRU`（`lstm` / `gru` は `out` 引数を持ち、状態の record と `ZeroState` が
要る）、`Id` — いずれも 4.6.10（設計セッション7）で設計済み。変数名、形、
デフォルトの初期化、各 `Forward` が呼ぶ生成 op は、すべて
名前を挙げた tch-rs のファイルから：

| レイヤー（tch-rs のファイル） | 変数：名前 `[形]`、デフォルトの初期化 | 設定のデフォルト | `Forward` |
|---|---|---|---|
| `TLinear`（`linear.rs`） | `weight [Out, In]` KaimingUniform。`Bias` なら `bias [Out]`：`HasBsInit` なら `BsInit`、そうでなければ `Uniform(-1/sqrt(In), 1/sqrt(In))` | `WsInit` KaimingUniform、`HasBsInit` False、`Bias` True | `X.linear(Weight, Bias)` — `atg_linear`、tch-rs と同じ。tch-rs の `matches_pytorch` テストは `linear` が `matmul(ws.tr()) + bs` と同等以上に PyTorch に近いことを示している。`Bias.IsNil` なら `TensorOption` の none |
| `TConv2D`（`conv.rs`、スカラーの `ConvConfig`） | `bias [Out]` `BsInit`（tch-rs と同じく先に登録）。`weight [Out, In div Groups, K, K]` `WsInit` | `Stride` 1、`Padding` 0、`Dilation` 1、`Groups` 1、`Bias` True、`WsInit` KaimingUniform、`BsInit` Constant(0)、`PaddingMode` pmZeros | `pmZeros`：`X.conv2d(Weight, Bias, [S, S], [P, P], [D, D], Groups)`。他のモード：`X.pad(FPadTwice, Mode, NoDouble).conv2d(Weight, Bias, [S, S], [0, 0], [D, D], Groups)`。`FPadTwice = [P, P, P, P]`（逆順の padding を2回繰り返したもの）、`Mode` は `'reflect'` / `'replicate'` / `'circular'`（`PaddingMode::to_string`） |
| `TBatchNorm`（`batch_norm.rs`） | `Affine` なら `weight [Out]` `WsInit`、`bias [Out]` `BsInit`。`running_mean [Out]` `ZerosNoTrain`。`running_var [Out]` `OnesNoTrain`（この登録順） | `CudnnEnabled` True、`Eps` 1e-5、`Momentum` 0.1、`Affine` True、`WsInit` Uniform(0, 1)、`BsInit` Constant(0) | まず次元チェック（Nd = 1：入力は 2-D か 3-D。それ以外は `Nd + 2` 次元。tch-rs の文言で `ETorchError`）、その後 `X.batch_norm(Weight, Bias, RunningMean, RunningVar, Train, Momentum, Eps, CudnnEnabled)`。マイルストーン2で唯一 `Train` を使うレイヤー |
| `TLayerNorm`（`layer_norm.rs`） | `ElementwiseAffine` なら `weight [NormalizedShape]` `WsInit`、`bias [NormalizedShape]` `BsInit` | `CudnnEnabled` True、`Eps` 1e-5、`ElementwiseAffine` True、`WsInit` Constant(1)、`BsInit` Constant(0) | `X.layer_norm(NormalizedShape, Weight, Bias, Eps, CudnnEnabled)` |
| `TEmbedding`（`sparse.rs`） | `weight [NumEmbeddings, EmbeddingDim]` `WsInit` | `Sparse` False、`ScaleGradByFreq` False、`WsInit` Randn(0, 1)、`PaddingIdx` -1 | `TTensor.embedding(Weight, X, PaddingIdx, ScaleGradByFreq, Sparse)`（クラス関数：レシーバの規則で `weight` が第1引数になった） |

各設定には `Default*Config` 関数があり、各レイヤーにはコンストラクタが2つ（設定あり・
なし）あります。変数名は tch-rs のものなので、`.ot` ファイルは相互に使えます。

**構築の失敗**（全体レビューの後、2026-10-13 に追加）。変数を登録したあとで例外を出す
コンストラクタは、以前は変数をストアに残していました（*実測*：`Groups = 0` の
`TConv2D` は `c.bias` を学習対象の変数として残し、後から作るオプティマイザがそれを拾い、
`Save` がそれを書き出す）。変数を登録するすべてのコンストラクタ（マイルストーン2・3の
レイヤーと `TTrainableJitModule.RegisterInto`）は、`inherited Create` の後で
`Mark := P.Store.Count` を記録し、例外が出たら `P.Store.RollbackTo(Mark)` を呼んで
再送出するようになりました。そのあと FPC が、作りかけのオブジェクトのデストラクタを
いつもどおり実行します。事前条件を先に確かめる方式ではなく巻き戻しを選んだのはユーザーの
判断で、事前の検査では予見できない失敗（重みの登録後に初期化が例外を出す場合、
`TestRollback` の項目3）も拾えます。以前からあった変数は決して取り除かれず、先に作った
オプティマイザにも影響しません（変数を取り込むのは `ZeroGrad`/`Step` のときだけ）。
テスト：`tests/nn/nn_test.pas` の `TestRollback`。

#### 4.6.6 `TSequential` と `TFuncModule`、`sequential.rs` と `func.rs` より

- **コンテナ：** `TModuleList = specialize TObjectList<TModule>`（`Generics.Collections`、
  `OwnsObjects` はデフォルトで True）。計測（M2）：デフォルト引数付きの仮想メソッドを持つ
  抽象基底クラスで 3.2.2 上でコンパイルでき、`for M in FLayers` が動き、`Free` が子を
  解放する。`Contnrs.TObjectList` も動くが `Items[I]` のたびにキャストが要る。名前の
  索引ですでに `Generics.Collections` を使うので、型付きのリストを使います。
- **`AddFn` は1つの名前に4つのオーバーロード：** `TTensorFunc`、`TTensorFuncT`、
  `TTensorMethod`（`of object`）、`TTensorMethodT`。計測（M3、objfpc）：
  `AddFn(@PlainFunc)`、`AddFn(@PlainFuncT)`、`AddFn(@Obj.Method)`、`AddFn(@Obj.MethodT)`
  はそれぞれ対応する手続き型に曖昧さなく解決し、返された `Self` を通したチェーンも動く。
  それぞれ `TFuncModule` を追加します。`TFuncModule` は4つのポインタのどれか1つを持ち、
  単体でも作れます。メソッドポインタの場合、オブジェクトは sequential より長く生きている
  必要があります（ドキュメントに書く）。
- **`Forward(X, Train)`** は `Train` を全ての子に渡します（`SequentialT::forward_t`。
  `TModule` がすでに2つのトレイトをまとめているので、1つのクラスで tch-rs の
  `Sequential` と `SequentialT` の両方を担う）。空の sequential は `X` を返します
  （同じハンドルの record コピー。tch-rs の `shallow_clone`）。`ForwardAll(X, Train, N)`
  は最初の `N` レイヤーの出力を返します（`forward_all_t`。`N = -1` は全部）。
- `Add(M)` は所有権を取り、チェーン用に `Self` を返します。`Count` とデフォルトの
  `Items[I]` プロパティで子にアクセスできます。

#### 4.6.7 ユニット構成、L2 の追加、マイルストーン2のテスト

- **ユニットは `TchNN.pas` 1つ**（`TchOptim` はなし）：`TOptimizer` は
  `TVarStore.FTrainable` / `FVars` を読みますが、同じユニット内なら private に
  アクセスできます（4.5）。`TchJit.pas` は JIT のマイルストーンで追加（4.6.8）。
- **`TchSys.pas` への追加：** `PTorchOptimizer`、`TTorchLoadCallback`、`at_save_multi`、
  `at_load_callback_with_device`、`at_loadz_callback_with_device`、4.6.4 の14個の `ato_*`
  （13個 + `ato_free`）。**`Tch.pas` への追加：** `at_copy_` を包む
  `TTensor.CopyFrom(const Src: TTensor)`。**フォークのパッチ：** `ato_set_momentum_group`
  の `} else if`（4.6.4）、その後 `libtch.so` を再ビルド。
- **`tests/nn/nn_test.pas`**（本物の libtorch。ビルド方法はヘッダ）、手計算できる数値。
  この一覧はローカルセッション3以降のテストの現状で、クラウドセッション5で確認したもの
  （クラウドセッション4の一覧にない追加は採用。まだ足していないものが 7d に1つ）：
  1. 初期化：`[4, 16]` への `KaimingUniform` はすべての値が `±sqrt(6/16) = ±0.6124` の
     範囲にあり、平均は 0 から 0.1 以内。`[8, 3, 5, 5]` の `FanForDims` = 75（in）／200
     （out）。`Constant(3)` はすべて 3、`Constant(1)` は要求した kind を保つ。`Orthogonal`
     の `[3, 5]`、`[5, 3]`、gain 2 の `[2, 3, 2]`（H14）、結果の形 = `Dims`、1次元は例外。
     `Apply`（H17）：ガードなしの学習対象の葉への `fill_` は例外、すべての `TInit` の
     `Apply` は成功し、変数は引き続き grad を要求する。
  2. ストア：`Sub` と `/` を通した `a.b.t2` という命名。`Sub('x.y')`、`Zeros('a.b', …)`、
     `Zeros('a|b', …)`、`Sub('')` は例外で、何も追加しない。`t123` を2回追加すると
     `Count = 4` で、2つ目の名前は `a.b.ccc.t123__3`（tch-rs の `save_and_load_var_store`）。
     `TryGet` は完全名で、パス経由で、存在しない名前で。既存の名前への `GetOrAdd` は
     要求した次元にかかわらず `[3, 1, 4]` のテンソルを返す。`ZerosNoTrain` は grad を
     要求しない。`TrainableVariables` は登録順。`Freeze` → `RequiresGrad = False`、
     `Unfreeze` → True。`VarCopy`。`Freeze; Step` は何も変えない（H18）。`TLinear` と SGD
     オプティマイザを作った後の `SetKind(kDouble)`：レイヤーの `Weight` は `kDouble`、
     ステップは手計算の `[0.9, 0.8]` を与え `kDouble` のまま（H13）。`SetDevice(Cpu)` は
     ハンドルを使える状態に保つ。部分木 `lin` への `TVarPath.SetKind(kFloat)` は `weight`
     と `bias` だけを変換する。
  3. 線形回帰（tch-rs の `optimizer_test`）：`xs = 1..14` を `[14, 1]` の float、
     `ys = 0.42·xs + 1.337`、両方の初期化を `Constant(0)` にした `TLinear(1, 1)`、
     `Sgd(VS, 0)` の後に `SetLearningRate(1e-2)`。最初の `mse_loss` =
     `mean((0.42x + 1.337)²) = (0.1764·1015 + 1.12308·105 + 14·1.787569) / 14 = 22.99967`。
     **1回** のステップ後：`w = 0.80955`、`b = 0.08974`（`∂/∂w = -2/14·Σx·y =
     -2/14·566.685 = -80.955`、`∂/∂b = -2/14·Σy = -2/14·62.818 = -8.974`）、float32 で
     1e-3 以内。49回の `BackwardStep` の後は loss < 0.25。両方に `Apply(Constant(0))`
     すると loss は初期値に戻る。`SetLearningRate(1e-10)` でさらに49ステップ：tch-rs の
     判定は `final - initial < 1e-5`（**符号付き**）。絶対値で 1e-5 未満は成り立たない：
     勾配はほぼ一定なので、1ステップごとに loss は `lr·‖g‖² = 1e-10 · (80.955² + 8.974²)
     = 1e-10 · 6634.2 = 6.634e-7` 下がり、49ステップで `3.25e-5`。実測は `-3.24e-5`
     （ローカルセッション3）で、23 付近の loss の float32 の分解能（ulp 1.9e-6）の範囲内。
     テストは両方を確認する：tch-rs の符号付きの上限と `Near(L - Initial, -3.25e-5,
     5e-6)`。計算はクラウドセッション5で確認。加えて `Bias False` の `TLinear` は変数を
     1つ登録し、`Bias.IsNil`、forward は `[4, 3] → [4, 2]`。
  4. Adam：パラメータ `p = [1, -2]`、`loss = sum(p²)`、`Adam(VS, 0.1)`、1回の
     `BackwardStep` → `p = [0.9, -1.9]`、1e-6 以内：Adam の最初のステップは
     `-lr·g/(|g| + eps)`、すなわち `lr·sign(g)`。同じ `p` に既定の weight decay 0.01 の
     AdamW：PyTorch は先に減衰 `p ← p·(1 - lr·wd) = [0.999, -1.998]`、次に Adam の
     ステップ `lr·sign(g)` → **`[0.899, -1.898]`**、1e-6 以内（ローカルセッション3の追加、
     計算を確認）。RmsProp のステップと `SetMomentum`、SGD の `SetMomentumGroup`、Adam の
     setter は例外を出さない。Adam への `SetMomentumGroup(0, 0.8)` はパッチ済みのフォーク
     では例外を出さない（H16。`build/nn_test h16` はこの確認だけを実行する）。
  5. 勾配クリッピング：4.6.4 の数値。勾配がないときの `ClipGradNorm` は静かに抜ける。
     `BackwardStepClip(4)` はクリップした勾配でステップする（`v2 = 1 - 4`）。
  6. 遅延追加：オプティマイザを作ってから学習対象の変数を追加し、1回の `BackwardStep` で
     それが変わり、`TrainableVariables` にも見える。グループ1の変数は
     `SetLearningRateGroup(1, 0)` で動かず、グループ0は動く。
  7. Save → Load。構成は tch-rs の `tests/var_store.rs` のもの：*full*
     （`save_and_load_var_store`：`a.b.t2 [3]`、`t1 [4]`、`a.b.ccc.t123 [3]` を**2回** →
     `t123__3`）、*add*（`t1`、`t123` 1回）、*add_partial*（`a.b.t2`、`t1`、`t123` 1回）。
     (a) full 構成のストア2つ。`NoGradGuard` の下で `u += 42`、`v *= 2`。一時的な `.ot`
     に `Save`。2つ目のストアが `Load`：平均は 42 と 2、入れ子の名前は `|` を通して往復し、
     読み込んだ変数は引き続き grad を要求する。(b) 余分な `extra.x` を持つ full 構成の
     ストアへの `Load` はその名前を含む `ETorchError` で、ストアは変わらない（tch-rs の
     `save_and_load_var_store_incomplete_file`、`should_panic`）。そこでの `LoadPartial` は
     `['extra.x']` を返し、残りを読み込む。(c) `SetFloatKind(kHalf)` して保存し、新しい
     float のストアに `Load` → 変数は `kHalf` で平均は同じ（H15）。(d) tch-rs の
     `save_and_load_partial_var_store_incomplete_file`：ストア1は *add*、ストア2は
     *add_partial*、`u1 += 42`、`LoadPartial` は **`['a.b.t2']`** を返し、`u2 = 42`、`v2`
     は手つかず（1）。クラウドセッション4はこの場合を full 構成で書いたが、それだと
     `a.b.ccc.t123__3` も欠ける。訂正（ローカルセッション3／クラウドセッション5）。
     **追加済み**（ローカルセッション4）、この tch-rs テストの後半：ストア1に
     `SetFloatKind(kHalf)` して保存し、新しい float の *add_partial* ストアに
     `LoadPartial` → `u2` は `kHalf` で平均 42、欠けている `v2` は `kFloat` のまま平均 1、
     missing = `['a.b.t2']`。(e) `.safetensors` への `Save` は `ETorchError`。存在しない
     ファイルの `Load` は `ETorchNativeError`。(f) `CopyFrom`：名前でコピーする
     （`u2 = 7`）。コピー元にない名前はその名前を含む `ETorchError`。
  8. レイヤー：`Padding 1`、`Bias False`、重みをすべて 1 にした `TConv2D(1, 1, 3)` を
     `[[1, 2], [3, 4]]`（NCHW `[1, 1, 2, 2]`）に適用：zeros padding → `[10, 10, 10, 10]`、
     reflect → `[27, 24, 21, 18]`、circular → `[27, 24, 21, 18]`、replicate →
     `[18, 21, 24, 27]`（tch-rs の `conv` テスト）。`TConv2D(4, 6, 3)` は `c.bias`、次に
     `c.weight` を登録し、`[2, 4, 8, 8] → [2, 6, 6, 6]`。`TBatchNorm(1, 40)` は4つの変数を
     登録する（`running_mean`、`running_var` は学習対象でない。`Affine` False なら2つ）、
     `[10, 40]` への train モードの forward が動いて running stats が変わり、
     `[10, 40, 3, 3]` は例外。`BatchNorm2d` の eval forward は形を保つ。`TLayerNorm([2])`
     のフィット（tch-rs の `layer_norm_parameters_test`：`xs = [[42, 42], [42, 24]]`、SGD
     lr 1.0、初期 loss > 1、49ステップ後 < 0.25、リセットで初期 loss に戻る）。
     `TEmbedding(10, 4)` を `randint(10, [5, 7])` に適用すると `[5, 7, 4]` で、`PaddingIdx`
     の行は `Weight` の行と等しい。`TLinear` は `weight` と `bias` を登録する（`Count` 2、
     バイアスなしなら 1）。
  9. Sequential：空の sequential は同じハンドルを返し、その `ForwardAll` は `[X]`。
     `[1, -1, 2]` への `AddFn(@Relu)` → `[1, 0, 2]`。4つの `AddFn` オーバーロードの
     チェーン（関数、関数+Train、メソッド、メソッド+Train。`Factor = 3` のオブジェクト）：
     `Forward(X, True)` = `[9, 0, 18]` で `TTensorFuncT` は `Train` を見る、`Forward(X)` =
     `[3, 0, 6]`。`ForwardAll` はレイヤーごとに1つのテンソルを返し、`ForwardAll(N = 2)`
     は2つ。`Items[0] is TFuncModule`。`TLinear` 2つと ReLU の MLP：`[4, 3] → [4, 2]`、
     変数は4つ。
  10. オプティマイザ、レイヤー、ストアをこの順に解放したあと（間に MLP への Adam の
      5ステップの学習ループ）、`TchLiveHandles` が開始時の値に戻り、最後には 0。
- **mock で確認できること**（`tests/mock/mock_tch.c` を拡張。配線のみ）：カウンタ構造体
  上の `ato_*` スタブ（グループごとの追加数、zero_grad と step の回数を `mock_opt_*`
  として公開）→ 構築と遅延追加の回数。名前を記録する `at_save_multi` → `.`→`|` の変換と
  順序。`a|b|t2`、`t1` と mock のテンソルでコールバックを呼ぶ
  `at_load_callback_with_device`、および最初のコールバックの後でエラースロットを設定する
  ファイル名 → トランポリン、`|`→`.` の変換、エラーの順序。`atg_set_requires_grad`、
  `atg_set_data`、`atg_fill_`、`atg_uniform_`（形だけ）→ ストアの帳簿、`Freeze`、`TInit`
  の配線。`add_scalar` 上の `TSequential` / `TFuncModule` のチェーン。そこで確認できない
  もの：数値に関わるすべて（分布、QR、`linear`、`conv2d`、`batch_norm`、backward、
  `step`）。これは上の本物の libtorch のテストで確認します。

#### 4.6.8 JIT（`TchJit`）、`wrappers/jit.rs`、`nn/mod.rs`、`tests/jit_tests.rs`、`torch_api.cpp` より

クラウドセッション5で、同じ tch-rs のコミットに対して設計しました。フォークの
`torch_api.{h,cpp}` の `atm_*`/`ati_*` の領域は上流とバイト単位で同一です（`diff` で
確認）。本物の libtorch が必要なものは **(H19)**〜**(H25)**、クラウドの FPC 3.2.2 で
計測したものは*実測*と記します。下のインターフェース全体（`TIValue`、`TJitModule`、
`TTrainableJitModule`、`Jit*` 関数）は、本体をスタブにした使い捨てのユニットとして本物の
`Tch`/`TchNN` に対してコンパイルしました（*実測*、HANDOFF の M8）：エラーはなく、テストが
使う呼び出し形は解決します。

**範囲（マイルストーン3）。** TorchScript モジュールの読み込み、実行、保存、トレース。
`ati_tag` の値 0〜13（None、Tensor、Double、Int、Bool、Tuple、IntList、DoubleList、
BoolList、String、TensorList、GenericList、GenericDict）に対する `TIValue` と、入力専用の
2つの値 StringList と Device。`TTrainableJitModule`。TorchScript のソースから作る
スクリプト化モジュール（下記の3関数のフォーク追加）。プロファイリング／fuser の
スイッチ。**先送り**（L2 の行も含めて）：TorchScript のオブジェクト（タグ 14 —
`ati_object_method_`、`ati_object_getattr_`、`ati_clone`、`atm_create_class_`。tch-rs の
`Object`、テスト `jit6` と `jit_double_free`、資材 `foo6.pt`/`foo7.pt`）。オブジェクトは
C の `IValue` を生かし続けるので `TTensorHandle` のような参照カウント付きハンドルが必要で、
微調整の用途には要らないからです — **その後 4.6.9 で設計済み**（設計セッション6）。
それと `atm_fuser_cuda_*`（CUDA と一緒に）— **その後 4.8 で設計済み**（設計セッション8、
`JitFuserCudaEnabled`/`SetJitFuserCudaEnabled`）。

**L2（`TchSys.pas`）。** `PTorchModule`（`torch::jit::script::Module*`）と
`PTorchIValue`（`torch::jit::IValue*`）はそれぞれ専用の空レコードへのポインタ（3章）、
`PPTorchIValue = ^PTorchIValue`。
external は `torch_api.h` のとおりで、型は2章のもの（`int` に `cint`、C++ の `bool` に
`Boolean`、`csize_t`、`PChar`、`PPChar`、`PInt64`、`PDouble`）。`atm_named_parameters` は
load コールバックと同じシグネチャなので `TTorchLoadCallback` を再利用します：

```pascal
function  atm_load(filename: PChar): PTorchModule; cdecl; external LibTch;
function  atm_load_on_device(filename: PChar; device: cint): PTorchModule; cdecl; external LibTch;
function  atm_load_str(data: PChar; sz: csize_t): PTorchModule; cdecl; external LibTch;
function  atm_load_str_on_device(data: PChar; sz: csize_t; device: cint): PTorchModule; cdecl; external LibTch;
function  atm_forward(m: PTorchModule; tensors: PPTorchTensor; ntensors: cint): PTorchTensor; cdecl; external LibTch;
function  atm_forward_(m: PTorchModule; ivalues: PPTorchIValue; nivalues: cint): PTorchIValue; cdecl; external LibTch;
function  atm_method(m: PTorchModule; method_name: PChar; tensors: PPTorchTensor; ntensors: cint): PTorchTensor; cdecl; external LibTch;
function  atm_method_(m: PTorchModule; method_name: PChar; ivalues: PPTorchIValue; nivalues: cint): PTorchIValue; cdecl; external LibTch;
procedure atm_eval(m: PTorchModule); cdecl; external LibTch;
procedure atm_train(m: PTorchModule); cdecl; external LibTch;
procedure atm_free(m: PTorchModule); cdecl; external LibTch;
procedure atm_to(m: PTorchModule; device, dtype: cint; non_blocking: Boolean); cdecl; external LibTch;
procedure atm_save(m: PTorchModule; filename: PChar); cdecl; external LibTch;
function  atm_get_profiling_mode: cint; cdecl; external LibTch;
procedure atm_set_profiling_mode(b: cint); cdecl; external LibTch;
procedure atm_set_tensor_expr_fuser_enabled(b: cint); cdecl; external LibTch;
function  atm_get_tensor_expr_fuser_enabled: Boolean; cdecl; external LibTch;
procedure at_set_graph_executor_optimize(b: Boolean); cdecl; external LibTch;
procedure atm_named_parameters(m: PTorchModule; data: Pointer; f: TTorchLoadCallback); cdecl; external LibTch;
function  atm_create_for_tracing(modl_name: PChar; inputs: PPTorchTensor; ninputs: cint): PTorchModule; cdecl; external LibTch;
procedure atm_end_tracing(m: PTorchModule; fn_name: PChar; outputs: PPTorchTensor; noutputs: cint); cdecl; external LibTch;
// フォークの追加（下記）
function  atm_create(modl_name: PChar): PTorchModule; cdecl; external LibTch;
procedure atm_register_parameter(m: PTorchModule; name: PChar; t: PTorchTensor; is_buffer: Boolean); cdecl; external LibTch;
procedure atm_define(m: PTorchModule; src: PChar); cdecl; external LibTch;

function  ati_none: PTorchIValue; cdecl; external LibTch;
function  ati_tensor(t: PTorchTensor): PTorchIValue; cdecl; external LibTch;
function  ati_int(v: Int64): PTorchIValue; cdecl; external LibTch;
function  ati_double(v: Double): PTorchIValue; cdecl; external LibTch;
function  ati_bool(v: cint): PTorchIValue; cdecl; external LibTch;
function  ati_string(s: PChar): PTorchIValue; cdecl; external LibTch;
function  ati_tuple(ivalues: PPTorchIValue; n: cint): PTorchIValue; cdecl; external LibTch;
function  ati_generic_list(ivalues: PPTorchIValue; n: cint): PTorchIValue; cdecl; external LibTch;
function  ati_generic_dict(ivalues: PPTorchIValue; npairs: cint): PTorchIValue; cdecl; external LibTch;  // 2*npairs 個の ivalue：k0, v0, k1, v1, ...
function  ati_int_list(v: PInt64; n: cint): PTorchIValue; cdecl; external LibTch;
function  ati_double_list(v: PDouble; n: cint): PTorchIValue; cdecl; external LibTch;
function  ati_bool_list(v: PChar; n: cint): PTorchIValue; cdecl; external LibTch;   // 0/1 のバイト
function  ati_string_list(v: PPChar; n: cint): PTorchIValue; cdecl; external LibTch;
function  ati_tensor_list(v: PPTorchTensor; n: cint): PTorchIValue; cdecl; external LibTch;
function  ati_device(device: cint): PTorchIValue; cdecl; external LibTch;
function  ati_tag(i: PTorchIValue): cint; cdecl; external LibTch;
function  ati_to_tensor(i: PTorchIValue): PTorchTensor; cdecl; external LibTch;
function  ati_to_int(i: PTorchIValue): Int64; cdecl; external LibTch;
function  ati_to_double(i: PTorchIValue): Double; cdecl; external LibTch;
function  ati_to_string(i: PTorchIValue): PChar; cdecl; external LibTch;   // strdup 済み：tchf_free
function  ati_to_bool(i: PTorchIValue): cint; cdecl; external LibTch;
function  ati_length(i: PTorchIValue): cint; cdecl; external LibTch;
function  ati_tuple_length(i: PTorchIValue): cint; cdecl; external LibTch;
procedure ati_to_tuple(i: PTorchIValue; outputs: PPTorchIValue; n: cint); cdecl; external LibTch;
procedure ati_to_generic_list(i: PTorchIValue; outputs: PPTorchIValue; n: cint); cdecl; external LibTch;
procedure ati_to_generic_dict(i: PTorchIValue; outputs: PPTorchIValue; npairs: cint); cdecl; external LibTch;  // 2*npairs 個を書く
procedure ati_to_int_list(i: PTorchIValue; outputs: PInt64; n: cint); cdecl; external LibTch;
procedure ati_to_double_list(i: PTorchIValue; outputs: PDouble; n: cint); cdecl; external LibTch;
procedure ati_to_bool_list(i: PTorchIValue; outputs: PChar; n: cint); cdecl; external LibTch;
procedure ati_to_tensor_list(i: PTorchIValue; outputs: PPTorchTensor; n: cint); cdecl; external LibTch;
procedure ati_free(i: PTorchIValue); cdecl; external LibTch;
```

`atm_free`、`ati_free`、`at_set_graph_executor_optimize` 以外はすべて `PROTECT` 付きなので
毎回 `TchCheck`。コンストラクタはエラー時に nil を返し、ポインタを見る前に `TchCheck` が
例外にします（`ati_to_bool`/`ati_to_int` はエラー時に -1 を返すが、これも同じ検査で
拾う）。C に渡すすべての `tensor` は先に `TchCheckArg` を通します（4.2）。宣言しないもの
（4.6.3 の「使わない入口は宣言しない」規則）：`atm_create_class_`、`ati_object_method_`、
`ati_object_getattr_`、`ati_clone`、`atm_fuser_cuda_set_enabled`、
`atm_fuser_cuda_is_enabled`。

**フォークの追加**（3関数。autocast と `ato_set_momentum_group` の修正と同じくパッチ。
`torch_api.h` では `atm_create_for_tracing` の隣に宣言）：

```c
module atm_create(char *modl_name) {
  PROTECT(auto m = new torch::jit::script::Module(modl_name);
          m->register_attribute("training", c10::BoolType::get(), true);
          return m;)
  return nullptr;
}
void atm_register_parameter(module m, char *name, tensor t, bool is_buffer) {
  PROTECT(m->register_parameter(name, *t, is_buffer);)
}
void atm_define(module m, char *src) { PROTECT(m->define(src);) }
```

理由：tch-rs のテスト用モジュールは `tests/create_jit_models.py` で作られています。
Python なしで、パラメータを持つモジュール、テンソル以外のシグネチャのメソッド、
`training` フラグをテスト時に作る唯一の方法が `torch::jit::Module::define` — libtorch の
TorchScript コンパイラ、公開 C++ API — です。`atm_create_for_tracing` ではできません：
トレース中の関数内で使ったテンソルは定数になり、grad を要求するテンソルはそもそも定数
としてトレースできません。`training` を登録するのは、`Module::train()` がこの属性のない
モジュールを黙って飛ばし（`module.cpp`。assert は上流でコメントアウト）、メソッド内の
`self.training` にも必要だからです。Python の `ScriptModule` も持っています。**(H20)**：
ビルドでき、下のテストのとおりに振る舞う。これは機能でもあります（Pascal からの
TorchScript）。`CreateEmpty`/`RegisterParameter`/`Define` として公開し、tch-rs からの差異
として明示します。

**`TIValue`。** タグの値は `ati_tag` にある分はそれと同じにします（*実測*：
`TIValueTag(12) = ivGenericList`）ので、`FromC` は範囲検査のあとキャストするだけです。
自分自身の配列は `TTensorArray` と同じく入れ子の型で（H10）：

```pascal
type
  TIValueTag = (ivNone = 0, ivTensor = 1, ivDouble = 2, ivInt = 3, ivBool = 4, ivTuple = 5,
    ivIntList = 6, ivDoubleList = 7, ivBoolList = 8, ivString = 9, ivTensorList = 10,
    ivGenericList = 12, ivGenericDict = 13,
    ivStringList = 20, ivDevice = 21);   // 入力専用：ati_tag の値がない（下記）
  TBooleanArray = array of Boolean;      // これを使う record より前に

  TIValue = record
  public type
    TIValueArray = array of TIValue;
  public
    Tag: TIValueTag;              // Default(TIValue) は None
    Tensor: TTensor;              // ivTensor
    I: Int64;                     // ivInt
    D: Double;                    // ivDouble
    B: Boolean;                   // ivBool
    S: String;                    // ivString
    Ints: TInt64Array;            // ivIntList
    Doubles: TDoubleArray;        // ivDoubleList
    Bools: TBooleanArray;         // ivBoolList
    Strings: TStringArray;        // ivStringList（入力専用）
    Tensors: TTensorArray;        // ivTensorList
    Items: TIValueArray;          // ivTuple, ivGenericList。ivGenericDict: k0, v0, k1, v1, ...（C 側と同じく平坦）
    Dev: TDevice;                 // ivDevice（入力専用）
    class function None: TIValue; static;
    class function FromTensor(const T: TTensor): TIValue; static;
    class function FromInt(V: Int64): TIValue; static;
    class function FromDouble(V: Double): TIValue; static;
    class function FromBool(V: Boolean): TIValue; static;
    class function FromString(const V: String): TIValue; static;
    class function FromDevice(const V: TDevice): TIValue; static;
    class function Tuple(const A: array of TIValue): TIValue; static;
    class function IntList(const A: array of Int64): TIValue; static;      // TIValue の中では Tch の IntList にユニット名が要る
    class function DoubleList(const A: array of Double): TIValue; static;
    class function BoolList(const A: array of Boolean): TIValue; static;
    class function StringList(const A: array of String): TIValue; static;
    class function TensorList(const A: array of TTensor): TIValue; static;
    class function GenericList(const A: array of TIValue): TIValue; static;
    class function GenericDict(const KeysAndValues: array of TIValue): TIValue; static;  // 偶数個。でなければ ETorchError
    class operator :=(const V: TTensor): TIValue;
    class operator :=(V: Int64): TIValue;
    class operator :=(V: Double): TIValue;
    class operator :=(V: Boolean): TIValue;
    class operator :=(const V: String): TIValue;
    function IsNone: Boolean;
    function TagName: String;                                 // 'Tensor', 'Tuple', ...（tch-rs の type_str）
    function AsTensor: TTensor;        // タグが合わなければ ETorchError('ivalue: expected Tensor, got Tuple')
    function AsInt: Int64;  function AsDouble: Double;  function AsBool: Boolean;  function AsString: String;
    function AsIntList: TInt64Array;  function AsDoubleList: TDoubleArray;
    function AsBoolList: TBooleanArray;  function AsTensorList: TTensorArray;
    function Count: Integer;           // タプル／リスト：Length(Items)。辞書：Length(Items) div 2。型付きリスト：その長さ
    function Item(Index: Integer): TIValue;                   // ivTuple または ivGenericList（tch-rs も両方を展開する）
    function Key(Index: Integer): TIValue;  function Value(Index: Integer): TIValue;   // ivGenericDict
    function ToC: PTorchIValue;                               // 新しい C の ivalue。呼び出し側が所有（ati_free）
    class function FromC(P: PTorchIValue): TIValue; static;   // P を消費する（どの経路でも ati_free）
  end;
  TIValueArray = TIValue.TIValueArray;
```

- *実測*（M5）：明示したタグ値を持つ record がコンパイルでき、入れ子にできる。`V := 42`
  / `2.5` / `0.9` / `True` / `'foo'` / record は `:=` 演算子を通して期待どおりのタグになる。
  そして **`array of TIValue` 引数に渡した `[T, 42, 1.5]` は、これらの演算子を通して
  要素ごとに変換される**ので、`M.ForwardIV([X, 42, 1.5])` と書けます。配列からの演算子は
  意図的に置きません（曖昧になる）。名前付きのコンストラクタで足ります。
- 意味論は 4.6 のとおり：コピーは `Items` を共有する。変更しないものとして扱う。
- **`ToC`**（tch-rs の `to_c`）、タグごとに：`ati_none`。`TchCheckArg` の後の
  `ati_tensor(T.Raw)`。`ati_int`/`ati_double`/`ati_bool(Ord(B))`。`ati_string(PChar(S))`。
  型付きリストは record 自身の配列の上で（`ati_bool_list(PChar(@Bools[0]), n)` —
  `SizeOf(Boolean) = 1`、実測、値は 0/1。`ati_string_list` は `Strings` から作った
  `array of PChar` の上で。`ati_tensor_list` は `Raw` の上で、各要素を `TchCheckArg`）。
  `ati_device(Dev.ToC)`。コンテナ：まず子を nil で初期化した `array of PTorchIValue` に
  変換し、`ati_tuple` / `ati_generic_list` / `ati_generic_dict(…, Length(Items) div 2)` で
  作り、`finally` で nil でない子をすべて解放する — C のコンテナは `IValue` をコピーして
  いる（tch-rs も解放する）。奇数個の辞書は `ETorchError`。空の配列は `nil` を渡す
  （空の配列の `@A[0]` は決して使わない。`ati_tuple(nullptr, 0)` は問題ない）。各 `ati_*`
  の後に `TchCheck`。
- **`FromC`**（tch-rs の `from_c`）：`try … finally ati_free(P)`。`nil` は `ETorchError`。
  `Tag := ati_tag(P); TchCheck` — 14 は `ETorchError('ivalue: TorchScript objects are not
  supported yet')`（4.6.9 まで）、列挙の外の他の値も例外（Device に対しては C 自身が "unsupported tag"
  を投げる）。その後：Tensor → `TchCheck` の後の `TTensor.FromRaw(ati_to_tensor(P))`。
  スカラー → `ati_to_int`/`double`/`bool` + `TchCheck`。String → `ati_to_string`、
  `StrPas`、`tchf_free`（`strdup` 済み、2章）。型付きリスト → `N := ati_length`、`N` 個の
  バッファ、`ati_to_*_list(P, PtrOrNil(buf), N)`（BoolList は `Byte` のバッファを通して
  `<> 0`）。TensorList → nil で初期化した `PTorchTensor` のスロット、エラー時は
  `TchCheckSlots`（Tch.pas）、でなければ各要素を `FromRaw`。Tuple / GenericList → `N :=
  ati_tuple_length` / `ati_length`、`ati_to_tuple` / `ati_to_generic_list` を nil で
  初期化した `array of PTorchIValue` に、そして子ごとに `C := Cs[K]; Cs[K] := nil;
  Items[K] := FromC(C)` として、後の変換が例外を投げたときに `finally` がまだ消費して
  いない子を `ati_free` できるようにする。GenericDict → `N := ati_length`（ペア数）、`2·N`
  個のスロット、`ati_to_generic_dict(P, Cs, N)`、同じ消費の仕方。C 側はサイズを検査して
  スロットを書く前に例外を投げ、`new` は途中で `bad_alloc` を出し得るので、スロットは nil
  で初期化する（4.2 の固定 N 出力の規則）。
- **入力専用の値。** `ivStringList` は `c10::List<string>` を作り、`ati_tag` はそれを 12
  と報告します：String 要素の GenericList として戻ってきます（tch-rs の `jit5` が
  まさにそれを期待している）。`ivDevice` には `ati_tag` の値がなく、Device の出力は
  `ati_tag` から `ETorchNativeError` になります。GenericDict のペアは挿入順で戻ります：
  `c10::Dict` は順序を保つハッシュマップで、tch-rs の往復テストもそれに依存しています
  **(H24)**。

**`TJitModule`**（tch-rs の `CModule`）：

```pascal
type
  TTraceFunc   = function(const Inputs: TTensorArray): TTensorArray;
  TTraceMethod = function(const Inputs: TTensorArray): TTensorArray of object;

  TJitModule = class
  private
    FModule: PTorchModule;
    {$push}{$warn 3018 off}
    constructor CreateRaw(M: PTorchModule);          // 所有権を取る。M <> nil（TchCheck 済み）
    {$pop}
  public
    constructor Create(const FileName: String); overload;                           // atm_load
    constructor Create(const FileName: String; const ADevice: TDevice); overload;   // atm_load_on_device
    constructor CreateFromStream(S: TStream); overload;                             // atm_load_str
    constructor CreateFromStream(S: TStream; const ADevice: TDevice); overload;     // atm_load_str_on_device
    constructor CreateEmpty(const ModuleName: String);                              // atm_create（フォーク）
    class function CreateByTracing(const ModuleName, FnName: String;
      const Inputs: array of TTensor; Fn: TTraceFunc): TJitModule; overload; static;
    class function CreateByTracing(const ModuleName, FnName: String;
      const Inputs: array of TTensor; Fn: TTraceMethod): TJitModule; overload; static;
    destructor Destroy; override;                                                   // atm_free
    function Forward(const Inputs: array of TTensor): TTensor;                      // atm_forward
    function ForwardIV(const Inputs: array of TIValue): TIValue;                    // atm_forward_
    function Method(const Name: String; const Inputs: array of TTensor): TTensor;   // atm_method
    function MethodIV(const Name: String; const Inputs: array of TIValue): TIValue; // atm_method_
    procedure SetEval;                                                              // atm_eval
    procedure SetTrain;                                                             // atm_train
    procedure ToDevice(const ADevice: TDevice; AKind: TKind; NonBlocking: Boolean = False);  // atm_to
    procedure Save(const FileName: String);                                         // atm_save
    function NamedParameters: TNamedTensorArray;                                    // atm_named_parameters
    procedure RegisterParameter(const Name: String; const T: TTensor; IsBuffer: Boolean = False);  // フォーク
    procedure Define(const Source: String);                                         // フォーク：TorchScript のソース
    property Raw: PTorchModule read FModule;
  end;

function  JitGetProfilingMode: Boolean;              procedure JitSetProfilingMode(B: Boolean);
function  JitGetTensorExprFuserEnabled: Boolean;     procedure JitSetTensorExprFuserEnabled(B: Boolean);
procedure JitSetGraphExecutorOptimize(B: Boolean);
```

- `Forward`/`Method` はテンソルを、`ForwardIV`/`MethodIV` は `TIValue` を返します。これは
  C 側の分け方です（タプルの結果に対して `atm_forward` は "forward did not return a
  tensor" を投げる。下のテストはこのメッセージに依存する）。テンソルの入力：各要素を
  `TchCheckArg`、`Raw` の `array of PTorchTensor`、空なら `nil`。IValue の入力：各要素を
  `ToC` で nil 初期化した配列に、呼び出し、`TchCheck`、`FromC(結果)`。入力は `finally` で
  解放します（tch-rs も呼び出しの後に解放する）。
- `NamedParameters`：4.6.3 の `LoadCallback` とまったく同じ `cdecl` のトランポリンを、
  `TchJit` 内の独自の `TParamContext` で（`TchNN` の private な補助を公開するより15行の
  重複を選ぶ）。名前はそのまま（`|`→`.` は残すが無害）。呼び出しの後に無条件で
  `get_and_reset_last_err`、取得した例外は再 raise。バッファはパラメータではない：
  `foo.pt` の `value` は空のリストになります。
- `CreateByTracing`：`atm_create_for_tracing(Name, inputs)`、`TchCheck`。`Outputs :=
  Fn(TTensorArray としての Inputs)`（同じハンドル。tch-rs もクロージャに `inputs` を
  渡す）。`atm_end_tracing(M, FnName, outputs, n)`、`TchCheck`。`Fn` が例外を投げたら：
  libtorch のトレース状態はグローバルで、libtch に「中断」の入口はないので、ハンドラは
  `atm_end_tracing(M, PChar(FnName), nil, 0)` を呼び、エラースロットを空にし
  （`get_and_reset_last_err` → `tchf_free`）、`atm_free(M)` して再 raise します — できる
  範囲で、**(H23)**：その後の `CreateByTracing` が動く（でなければ "cannot nest tracing
  calls"）。
- `CreateFromStream` は `S.Size - S.Position` バイトを `TBytes` に読み、
  `atm_load_str(@Buf[0], Length(Buf))` を呼びます（C は `std::string` にコピーする）。
  空のストリームは呼び出しの前に `ETorchError`。
- `ToDevice` は tch-rs の `to(device, kind, non_blocking)` を保ちます：`atm_to` の dtype
  は省略できません。
- `Define(Source)`：TorchScript のテキスト。`def` は0桁目、本体は4スペース、行は `#10`
  で結合。1回の呼び出しに複数の `def` があってもよい。コンパイルエラーは
  `ETorchNativeError` として届きます。
- グローバル：`atm_get_profiling_mode <> 0`、`atm_set_profiling_mode(Ord(B))`、
  `atm_set_tensor_expr_fuser_enabled(Ord(B))`、`atm_get_tensor_expr_fuser_enabled`
  （C++ の `bool` → `Boolean`）、`at_set_graph_executor_optimize(B)`（`PROTECT` なし。
  検査するものはない）。

**`TTrainableJitModule`**（tch-rs の `TrainableCModule`、`nn/mod.rs`）：

```pascal
type
  TJitMode = (jmUnknown, jmTrain, jmEval);
  TTrainableJitModule = class(TModule)
  private
    FInner: TJitModule;           // 所有する
    FMode: TJitMode;
    procedure RegisterInto(const P: TVarPath);
  public
    constructor Create(const FileName: String; const P: TVarPath);       // atm_load_on_device(P.Device)
    constructor CreateFromStream(S: TStream; const P: TVarPath);
    destructor Destroy; override;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
    function ForwardIV(const Inputs: array of TIValue): TIValue;
    function Method(const Name: String; const Inputs: array of TTensor): TTensor;
    function MethodIV(const Name: String; const Inputs: array of TIValue): TIValue;
    procedure Save(const FileName: String);
    procedure SetTrain;  procedure SetEval;                                // FMode も設定する
    property Inner: TJitModule read FInner;
  end;
```

- 登録 = tch-rs の `TrainableCModule::load`：`FInner.NamedParameters` の各 `(Name, T)` に
  ついて `P.Add(StringReplace(Name, '.', '_', [rfReplaceAll]), T, T.RequiresGrad)` —
  変数名は `.` を拒否するので `.`→`_`（`encoder.layer1.weight` → `P` の接頭辞の下の
  `encoder_layer1_weight`）。学習対象 = 読み込んだテンソルの `requires_grad`。`Add` は
  ハンドルを共有します：ストアの要素はモジュールのパラメータ*そのもの*です
  （`new torch::Tensor(v)` は `TensorImpl` を共有する）。よってストアへの `TOptimizer`
  はスクリプト化モジュールをその場で更新し、`SetDevice`/`SetKind`（`set_data`）は
  それを動かし、`Save` は学習済みの値を書きます **(H21)**。ストアの kind は適用しません
  （tch-rs と同じ）。デバイスは `atm_load_on_device` による `P.Device`。
- `Forward(X, Train)` = `FInner.Forward([X])`。tch-rs は `train` を無視します
  （`forward_t(&self, xs, _train)`：`set_train` には `&mut self` が要る）。差異（明示）：
  Pascal 版はこれを適用します — `FMode` が `jmUnknown` か `Train` と食い違うときに
  `atm_train`/`atm_eval` を呼んで記憶する — ので、dropout や batch-norm を持つ
  スクリプト化モデルも `TSequential` の `Train` の下で `TchNN` のレイヤーと同じように
  振る舞います。読み込んだモジュールの `training` フラグは Python が保存したままなので、
  最初の `Forward` までは `jmUnknown`。`SetTrain`/`SetEval` も `FMode` を設定します。

**Python なしのテスト資材（決定）：次の両方。** それぞれ、もう一方にできないことのために。
1. **tch-rs の `tests/foo.pt` … `foo8.pt` を `tests/jit/models/` に取り込む**（9ファイル、
   15 KB、PyTorch の zip 形式バージョン3。ライセンスは我々と同じ MIT OR Apache-2.0。
   CLAUDE.md に従い tch-rs の2つのライセンスファイルを隣にコピーし、コミットメッセージに
   出典として `tch-rs 4227b89b tests/foo*.pt` と `tests/create_jit_models.py` を書く）。
   本物の Python が書き出したファイル — それこそが用途 — で、`jit_tests.rs` が期待値を
   与えます。`foo6.pt`/`foo7.pt` はオブジェクト待ち。内容（zip の `code/__torch__.py`
   から）：`foo` は `2x + y + value`、バッファ `value = [42.0]`。`foo1` は `2x + y`。`foo2`
   は `(2x + y, x - y)`。`foo3` は要素の積。`foo4` は `Tuple[float, float, int]` →
   `x0 + x1·x2`。`foo5` は `List[str]` → 各文字列の末尾1文字を除いたもの。`foo8` は
   `generate(Dict[str, Tensor])` → `(d['foo'], d['bar'])`。**(H19)**：libtorch 2.13 で
   読み込め（tch-rs の CI はこのコミットでそうしている）、下の数値を与える。
2. **Pascal でモジュールを作る**。パラメータや `self.training` が要るところは
   `CreateEmpty` + `RegisterParameter` + `Define`（フォーク、H20）で、tch-rs の
   `create_traced` には `CreateByTracing` で。トレースだけを唯一の手段にする案は却下：
   パラメータも、タプルも、テンソル以外のシグネチャも作れない。

**`tests/jit/jit_test.pas`**（本物の libtorch。tch-rs のテストと同じくリポジトリの
ルートから実行。0次元の入力は `TTensor.scalar_tensor(42, kInt64, TDevice.Cpu)`。ファイル
は `tests/jit/models/` の下）、手計算できる数値：
1. `foo.pt`（`jit`）：`x = [3, 1, 4, 1, 5]`、`y = [7]`（kFloat）：`Forward([x, y]) = 2x +
   y + 42 = [55, 51, 57, 51, 59]`。`Method('forward', …)` でも同じ。`NamedParameters` は空
   （`value` はバッファ）。`Create(file, TDevice.Cpu)` も同じ結果。
2. `foo1.pt`（`jit1`）：0次元 kInt64 の `42` と `1337` → `2·42 + 1337 = 1421`、kind は
   `kInt64`。`Forward` と `Method('forward')` で。
3. `foo2.pt`（`jit2`）：`ForwardIV([42 のテンソル, 1337 のテンソル])` → `Tag = ivTuple`、
   `Count = 2`、`Item(0).AsTensor` = `1421`、`Item(1)` = `42 - 1337 = -1295`。`MethodIV`
   でも同じ。タプルへの `AsTensor` は両方のタグを含む `ETorchError`。テンソル API の
   `Forward` は `ETorchNativeError` "forward did not return a tensor"。
4. `foo3.pt`（`jit3`）：`[1, 2, 3, 4, 5]` → `120`（0次元）。
5. `foo4.pt`（`jit4`）：`ForwardIV([TIValue.Tuple([2.0, 3.0, 4])])` → `ivDouble` の
   `2 + 3·4 = 14`。`NamedParameters` は空。
6. `foo5.pt`（`jit5`）：`ForwardIV([TIValue.StringList(['foo', 'bar', 'foobar'])])` →
   3つの `ivString` の `ivGenericList`：`'fo'`、`'ba'`、`'fooba'`。
7. `foo8.pt`（`specialized_dict`、tch-rs issue 597）：`MethodIV('generate',
   [TIValue.GenericDict(['bar', T[1, 7], 'foo', T[1, 2, 3]])])` → タプル `([1, 2, 3],
   [1, 7])`。**(H22)**：`ati_generic_dict` はすべてのキーが文字列ですべての値がテンソルの
   とき `Dict[str, Tensor]` に特化し、メソッドのスキーマはそれを要求する。
8. 往復（tch-rs の `ivalue_round_trip`。公開した `ToC`/`FromC` を通して）：`None`。`True`、
   `False`。`-1`、`42`、`15`。`''`、`'foobar'`。`Tuple([42, Pi])`。`IntList([42, 1337])`。
   `DoubleList([e, Pi, 299792458.00001])`。`Tuple([BoolList([T, F, T, T]), DoubleList(…)])`。
   `GenericList([42, 'foobar'])`。`GenericDict([42, 'foobar', 'foo', 'bar'])` は同じ順で
   戻る（H24）。加えて `Tensor` `[1, 2, 3]`（値と kind を保つ）、空の `Tuple([])`（nil
   ポインタの経路）、`ivString` の `ivGenericList` として戻る `StringList(['a', 'b'])`。
   奇数個の `GenericDict` は `ETorchError`。
9. トレース（`create_traced`）：`CreateByTracing('MyModule', 'MyFn', [0次元 kDouble の
   0.0, 1.0], @AddFn)`、`AddFn = [Inputs[0] + Inputs[1]]`。一時ファイルに `Save`、`Create`
   で読み戻し、`Method('MyFn', [[1, 2, 3, 4, 5], [41, 1335, Pi - 3, 4, 5]])`（kDouble）=
   `[42, 1337, Pi, 8, 10]` と正確に一致（`Pi - 3` は Sterbenz の補題により正確なので
   `(Pi - 3) + 3 = Pi`）。`Method('nope', …)` は `ETorchNativeError`。`ETorchError` を
   投げるクロージャはそれを伝播させ、その後の2回目の `CreateByTracing` は動く（H23）。
10. ソースからのスクリプト化モジュール（H20）：`M := TJitModule.CreateEmpty('Lin')`。
    `RegisterParameter('weight', requires_grad 付きの zeros [1, 3])`、`('bias',
    requires_grad 付きの zeros [1])`、`('scale', ones [1], grad なし)`。`Define('def
    forward(self, x):'#10'    return (torch.matmul(x, torch.t(self.weight)) + self.bias) *
    self.scale'#10)`。`Forward([[1, 2, 3]]) = 0`。`NamedParameters` = `weight`、`bias`、
    `scale`（3つ、登録順）。一時的な `.pt` に `Save`。次に `J :=
    TTrainableJitModule.Create(file, VS.Root / 'jit')`：`VS.Count = 3`（`jit.weight`、
    `jit.bias`、`jit.scale`）、`TrainableVariables` は2つ（`scale` は grad なし）。
    `Sgd(VS, 0.1)`、`X = [[1, 2, 3]]`、`Y = [[1]]`、`mse_loss = 1`。1回の `BackwardStep`：
    `∂/∂w = -2·x·(1 - 0) = [-2, -4, -6]`、`∂/∂b = -2` → `w = [0.2, 0.4, 0.6]`、`b = 0.2`
    で **`J.Forward(X) = 0.2 + 0.8 + 1.8 + 0.2 = 3.0`**（H21：モジュールがストアの
    ステップを見る）。`J.Save`、`TJitModule` として読み戻し、`Forward([X]) = 3.0`。
11. Train フラグ（H20）：`CreateEmpty('Mode')`、`Define('def forward(self, x):'#10'    if
    self.training:'#10'        return x * 2'#10'    return x'#10)`：新しいモジュールは
    `Forward([X]) = 2X`（`training` の既定は True）、`SetEval` → `X`、`SetTrain` → `2X`。
    保存して `TTrainableJitModule` として読み戻す：`Forward(X, True) = 2X`、`Forward(X) =
    X`、再び `Forward(X, True) = 2X`。
12. グローバル：新しいプロセスで `JitGetProfilingMode` は True **(H25)**、
    `JitSetProfilingMode(False)` の後は False、再び True。
    `JitSetTensorExprFuserEnabled(True/False)` を読み戻す。
    `JitSetGraphExecutorOptimize(True)` は例外を出さない。
13. エラーとハンドル：`TJitModule.Create('tests/jit/models/missing.pt')` →
    `ETorchNativeError`。`Define('def forward(self, x): return')` → `ETorchNativeError`。
    すべてのモジュール、ストア、オプティマイザを解放したあと `TchLiveHandles` は開始時の
    値に戻り、最後には 0。

**モック**（`tests/mock/mock_tch.c`、配線のみ。`tests/mock/jit_mock_test.pas`）：`ivalue`
は実際のペイロードを持つタグ付き構造体で、`mock_live_ivalues` カウンタ付き（`ati_*` は
タグ 0〜13 について忠実に実装、文字列リストの `ati_tag` は 12 を報告）→ 項目8の往復を
すべてモックで、その後 `mock_live_ivalues = 0`、奇数個の辞書、nil ポインタ。`module`
構造体と `mock_live_modules`：`atm_load*` は名前に `missing` を含むと失敗、
`atm_forward`/`atm_method` は最初のテンソルのコピーを返す（ないときはエラー）、
`atm_forward_`/`atm_method_` は入力のクローンのタプルを返しメソッド名を記録する
（`mock_last_method`）、`atm_eval`/`atm_train` → `mock_module_training`、`atm_to` は
デバイスと dtype を、`atm_save` はファイル名を記録、`atm_named_parameters` は `weight`
`[2, 3]`（grad あり）と `sub.bias` `[2]`（grad なし）でコールバック →
`TTrainableJitModule` は `jit.weight` を学習対象として、`jit.sub_bias` を学習対象でなく
登録する。`atm_create_for_tracing` / `atm_end_tracing` は呼び出し回数を数える（例外を
投げるクロージャの経路は `atm_end_tracing` を出力 0 で1回呼ぶ）。`atm_create` /
`atm_register_parameter` / `atm_define` は回数と最後のソースを記録。`atm_free` は減らす。
確認できないもの：TorchScript そのものと、項目1〜11のすべての数値。

**仮説（本物の libtorch が必要）：**
- **(H19)** 取り込んだ `foo*.pt` は libtorch 2.13 で読み込め、項目1〜7の数値を与える。
- **(H20)** フォークの追加：`Module::define` は上の2つのソース（`torch.matmul`、`torch.t`、
  `self.training`）を libtorch 2.13 でコンパイルし、`register_attribute("training", Bool,
  true)` で `self.training` と `atm_train`/`atm_eval` が働き、`named_parameters` は登録した
  3つのパラメータ（バッファではない）をその `requires_grad` とともに返す。
- **(H21)** パラメータの共有：ストアへの1回の SGD ステップの後に `J.Forward(X) = 3.0`
  で、保存したモジュールは学習済みの値で読み戻せる。
- **(H22)** `ati_generic_dict` の `Dict[str, Tensor]` への特化が `foo8.pt` の `generate`
  に受け入れられる。
- **(H23)** 例外を投げるクロージャの後の `atm_end_tracing(M, name, nil, 0)` でトレースは
  引き続き使える。
- **(H24)** `GenericDict` の往復は挿入順を保つ。
- **(H25)** プロファイリングモードは既定で on。

**結果（ローカルセッション4、libtorch 2.13.0 CPU）：H19〜H25 はすべて成立。**
`tests/jit/jit_test.pas` は上の項目 1〜13 を書かれたとおりに通る：
- **(H19) 解決：** 使う7つのモデルはすべて読み込め（`CreateFromStream` と
  `Create(file, TDevice.Cpu)` でも）、`jit_tests.rs` の数値になる。
- **(H20) 解決：** `Module::define` は両方のソースをコンパイルする。新しい
  `CreateEmpty` のモジュールは `self.training` の分岐を通り、`SetEval`/`SetTrain` で
  切り替わる。`NamedParameters` は `weight`、`bias`、`scale` を登録順に
  `requires_grad` 付きで返す。
- **(H21) 解決：** ストア上で SGD を1ステップ回すと `w = [0.2, 0.4, 0.6]`、`b = 0.2`、
  `J.Forward(X) = 3.0`。`J.Save` で保存したモジュールを読み直しても `Forward = 3.0`。
- **(H22) 解決：** `foo8.pt` の `generate` は特化した辞書を受け入れる。
- **(H23) 解決：** 例外を投げるクロージャの後でも、次の `CreateByTracing` は動く。
- **(H24) 解決：** `GenericDict([42, 'foobar', 'foo', 'bar'])` は挿入順で戻る。
- **(H25) 解決：** プログラム開始時の `JitGetProfilingMode` は True。

実装メモ（上のスケッチからの小さな逸脱）：
- `TIValueTag` は値を明示した列挙型で、FPC はそれを配列の添字に使えない
  （"enums with assignments cannot be used as array index"、実測）ので、`TagName`
  は `case` で書いた。
- `CreateByTracing` の後始末（`atm_end_tracing(M, FnName, nil, 0)`、エラースロットの
  クリア、`atm_free`）は、`Fn` の例外に限らず `atm_create_for_tracing` 以降の
  *あらゆる* 失敗で走る。出力の nil テンソルや（トレース状態を戻す前の）
  `atm_end_tracing` の失敗でもトレースが残るため。
- `FromC` はポインタを包む前に `ati_to_tensor` を確認する。`Item`、`Key`、`Value` は
  範囲外の添字で `ETorchError`。
- モック（`tests/mock/jit_mock_test.pas`）は、`ToC`（nil テンソル）や `FromC`
  （Device）で子が失敗しても C の ivalue が残らないことも確認する。

#### 4.6.9 TorchScript のオブジェクト（`ivObject`、タグ 14）、`wrappers/jit.rs`（`Object`）、`tests/jit_tests.rs`（`jit6`、`jit_double_free`）、`torch_api.cpp` より

設計セッション6（2026-10-11）でローカル機上で設計した。つまり本物の libtorch 2.13.0
（CPU）とビルド済みの `libtch.so` に対して行ったので、以下で *実測* と記したものはすべて
生の C エントリポイントを叩く使い捨てプローブの結果（HANDOFF の M9〜M11）。プローブで
届かなかったものが **(H26)**〜**(H28)**。範囲：4.6.8 が未宣言のまま残した4つのエントリ
ポイント（`ati_object_method_`、`ati_object_getattr_`、`ati_clone`、`atm_create_class_`）、
tch-rs の `Object`、テスト `jit6` と `jit_double_free`、取り込み済みの `foo6.pt`/`foo7.pt`。
4.6.8 のそれ以外は変えない。

**C 側がしていること**（`torch_api.cpp`、上流とバイト単位で同一）：
- `ati_tag` は `isObject()` に 14 を返す。*実測*：`foo6` の `forward` の結果と `foo7` の
  `make_input_object` の結果はタグ 14。
- `ati_object_method_(i, name, ivalues, n)` は `*i` の *コピー* を `self` として、続けて
  引数のコピーを積み、`i->toObjectRef().type()->getMethod(name)` を実行する。結果は新しい
  `IValue`。ポインタ `i` は読まれるだけ。*実測*：`foo6` のオブジェクトの `y()` は
  `x = [3, 4, 5]` に対して `[6, 8, 10]`。
- `ati_object_getattr_(i, name)` は属性を持つ新しい `IValue` を返す（*実測*：`x` →
  `[3, 4, 5]`。`foo7` の `foo`/`bar` → `[1, 2, 3]`/`[4, 5, 6]`）。
- `ati_clone(i)` は `new IValue(*i)`。Object の場合、`IValue` のコピーコンストラクタは
  `c10::intrusive_ptr<ivalue::Object>` をコピーする（`c10/core/ivalue.h`）。C のヒープ
  セルは2つ、TorchScript のオブジェクトは1つ。*実測*：元を `ati_free` した後も、
  **モジュールを `atm_free` した後も**、クローンの `y()` は動く — `ivalue::Object` は
  `StrongTypePtr`、つまりコンパイル単位への `shared_ptr` を持つので、オブジェクトは
  モジュールを生かしておく必要がない。
- `ati_to_tuple` / `ati_to_generic_list` / `ati_to_generic_dict` はスロットごとに新しい
  `new IValue(child)` を書く。*実測*：オブジェクトから作ったタプルを解放してから展開
  すると、元と異なる子ポインタが得られ、タプルが消えた後も `y()` が動く。
- `atm_create_class_(m, clz, ivalues, n)` は `m->create_class(QualifiedName(clz), stack)`：
  モジュールのコンパイル単位からクラスを **修飾名** で探し、`__init__` を実行する。
  *実測*：`foo7` に `'__torch__.InputObject'` とテンソル2つで、`add_them` が受け取る
  オブジェクトができる（`[5, 7, 9]`）。素の `'InputObject'` は失敗する。（この関数の
  未使用ローカル `base` は無害で、パッチしない。領域を上流と同一のままにする。）
- メッセージ（*実測*、`what()` の1行目、libtorch 2.13.0）：

  | 呼び出し | メッセージ |
  |---|---|
  | `getattr 'nope'` | `__torch__.TorchScriptClass (of Python compilation unit at: 0x…) does not have an attribute with name 'nope'` |
  | `method 'nope'` | `Couldn't find method: 'nope' on class: '__torch__.TorchScriptClass (…)'` |
  | 引数1つの `method 'y'` | `Expected at most 1 argument(s) for operator 'y', but received 2 argument(s). Declaration: y(__torch__.TorchScriptClass self) -> Tensor` |
  | オブジェクトへの `ati_to_tensor` | `Expected Tensor but got Object` |
  | オブジェクトへの `ati_length` | `unsupported tag for length Object`（-1 を返す） |
  | `create_class 'InputObject'` / `'__torch__.Nope'` | `Could not find class with name: 'InputObject' in module.` |
  | 引数1つの `create_class` | `__init__() is missing value for argument 'bar'. Declaration: __init__(__torch__.InputObject self, Tensor foo, Tensor bar) -> NoneType` |
  | `add_them(5)` | `add_them() Expected a value of type '__torch__.InputObject (…)' for argument 'data' but instead found type 'int'.` |
  | 非オブジェクトへの `ati_object_getattr_`/`_method_` | `isObject() INTERNAL ASSERT FAILED at ".../ivalue_inl.h":1699, please report a bug to PyTorch. Expected Object but got Int` |

  最後の行は生ポインタでしか到達できない。Pascal の API はタグ 14 のポインタしか包まない
  ので、これに対するガードは足さない。

**ハンドル（決定）。**

| 選択肢 | 判定 |
|---|---|
| `TIValue` に生の `PTorchIValue` を持ち手で解放 | 却下：`TIValue` は自由にコピーされるレコード（`Items`、開配列、戻り値）で、コピーが二重解放する — tch-rs の issue 475（`jit_double_free`）はまさにオブジェクトの `IValue` の2回目の解放だった。 |
| 管理オペレータ付きレコード | 4.1 と同じ理由で却下。 |
| `TTensor` のようにハンドルを包むレコード `TJitObject` | コンパイラの事実で却下：`TIValue` がフィールドを必要とし、オブジェクトのメソッドは `TIValue` を受け取り返すが、FPC はレコードを前方宣言できない。 |
| **`TInterfacedObject` で参照カウントするインターフェース `IJitObject`、実装クラスは非公開** | **採用。** FPC はインターフェースを前方宣言できる：`IJitObject = interface;` → `Obj: IJitObject` フィールドを持つ `TIValue` → `TIValue` を使う完全な宣言。*実測*（M10、FPC 3.2.2）：コンパイルできる。`B := A` はハンドルを共有（同じ `Raw`）、一方を解放しても他方は生き、最後の参照が消えると生存数は 0 に戻る。タグとインターフェースのレコードの `SizeOf` は 16。 |

4.1 が公開インターフェースを避けた理由はここでは当たらない：演算子オーバーロードなし、
メソッドは3つ、実装クラス `TJitObjectHandle` は implementation 部に宣言するので、誰も
クラス参照で持てない。スレッド安全性は 4.1 と同じ：`TInterfacedObject` のインターロック
された参照カウント。TorchScript のオブジェクト自体はテンソルと同様に同期されない。
生存数は `TchLiveHandles` と同じ方式：ハンドルのコンストラクタ／デストラクタで
`InterlockedIncrement`/`Decrement` する `LiveObjects` カウンタを `JitLiveObjects` で読む。

```pascal
unit TchJit;  // 追加分
type
  TIValueTag = (..., ivGenericDict = 13, ivObject = 14,
    ivStringList = 20, ivDevice = 21);

  IJitObject = interface;                       // 前方宣言：TIValue が持ち、そのメソッドが TIValue を使う

  TIValue = record
    ...
    Obj: IJitObject;                            // ivObject（それ以外は nil）
    class function FromObject(const O: IJitObject): TIValue; static;
    class operator :=(const O: IJitObject): TIValue;
    function AsObject: IJitObject;              // 不一致なら ETorchError('ivalue: expected Object, got Tuple')
    ...
  end;

  { TorchScript のオブジェクト（tch-rs の Object）。TIValue のコピーは共有し、
    最後の参照が消えたとき C の IValue が解放される。モジュールを生かしておかず、
    その必要もない。 }
  IJitObject = interface
    ['{...新しい GUID...}']
    function Raw: PTorchIValue;                 // 借用。常にタグ 14
    function MethodIV(const Name: String; const Inputs: array of TIValue): TIValue;  // ati_object_method_
    function GetAttr(const Name: String): TIValue;                                   // ati_object_getattr_
  end;

  TJitModule = class
    ...
    { atm_create_class_：QualifiedName は例 '__torch__.InputObject'（ClassName ではない：TObject.ClassName と重複識別子になる。ローカルセッション6で実測） }
    function CreateClass(const QualifiedName: String; const Inputs: array of TIValue): IJitObject;
  end;

function JitLiveObjects: Integer;               // 生きている TJitObjectHandle の数。TchLiveHandles と同じ

implementation
type
  TJitObjectHandle = class(TInterfacedObject, IJitObject)
  private
    FRaw: PTorchIValue;
  public
    constructor Create(P: PTorchIValue);        // 所有権を取る。本体は代入2つで例外を出せない
    destructor Destroy; override;               // ati_free(FRaw)。決して例外を出さない
    function Raw: PTorchIValue;
    function MethodIV(const Name: String; const Inputs: array of TIValue): TIValue;
    function GetAttr(const Name: String): TIValue;
  end;
```

- `TagName` は `'Object'`。`Count` はスカラーと同様にオブジェクトで例外。`IsNone` は
  変わらない。非オブジェクトへの `AsObject` は通常の不一致例外。`Obj` が nil の
  `ivObject` は `FromC` からは出てこず、nil テンソルと同じ扱い：`ToC` が
  `ETorchError('ivalue: nil object')`。
- `CreateClass` は `TIValue` ではなくオブジェクトを返す（tch-rs の `create_class_is`
  からの逸脱、明記）：`Module::create_class` は常に Object を作るので、結果を `FromC`
  と `AsObject` に通す（ありえない非オブジェクトには `AsObject` が例外を出す）。クラス名は
  実測したメッセージのとおり修飾名。
- `array of TIValue` 引数としての `[O, 42]` は、`[T, 42, 1.5]`（M5）と同様に `:=`
  オペレータで要素ごとに変換されるはず。ローカルセッション6で *実測*：変換される
  （`add_them([O])`、`Tuple([O, 42])`）。

**すべての経路での所有権**（設計の核心。各行で誰が何を解放するかを言う）：
1. **`FromC`、タグ 14。** `Result.Tag := ivObject; Result.Obj :=
   TJitObjectHandle.Create(P); Keep := True` — 以後 `P` はハンドルが所有する。`finally` は
   `FreeIValues(Cs); if not Keep then ati_free(P)` になる。`Keep` は False で初期化する
   ローカル。コンストラクタの本体は `inherited Create; InterlockedIncrement(LiveObjects);
   FRaw := P` — 代入を最後にして、その前で何かが例外を出しても（FPC はデストラクタを
   走らせる）`FRaw` は nil のまま、デストラクタは何も解放せず、`finally` が `P` を解放する
   （`Keep` は未設定）。他のタグは変わらず、引き続き `P` を消費する。
2. **`ToC`、`ivObject`。** `Result := ati_clone(Obj.Raw); TchCheck`。呼び出し側がクローンを
   所有し、他の `ToC` の結果と同様に解放する（`ForwardIV`/`MethodIV`/`CreateClass` と
   コンテナ分岐の `finally FreeIValues(Cs)`）。ハンドル自身のポインタは解放のために C に
   渡されることがない。これが tch-rs の issue 475 の修正：同じオブジェクトを2回渡しても、
   渡した後に Pascal の値が死んでも安全（C レベルで*実測*：同じポインタで `add_them` を
   2回呼ぶと `[5, 7, 9]` が2回。Pascal 経路は下のテスト項目 d）。
3. **コンテナ内のオブジェクト、`ToC`。** 子は他の子と同様にスロットへクローンされ、C の
   コンテナがそれをコピーし（intrusive_ptr がもう1つ増える）、`FreeIValues(Cs)` が
   クローンを解放する。後の子が `ToC` で失敗すると、すでに作ったクローンは
   `IValuesToC` の `except` が解放し、ハンドルには触れない。
4. **コンテナ内のオブジェクト、`FromC`。** `ati_to_*` はスロットごとに新しい `IValue` を
   書く（*実測*）。再帰する `FromC` がそれをハンドルで包む（手順1）。後の子が失敗した
   とき：未消費のスロットは `FreeIValues(Cs)` が解放する。すでに変換済みの子は
   `IValuesFromC` のローカルな結果配列にあり、巻き戻し中にコンパイラがそれを終了処理
   してハンドルを解放し、デストラクタがポインタを `ati_free` する。漏れも二重解放も
   ない。モックのテストが確認する（オブジェクトの後に Device）。
5. **`MethodIV` / `GetAttr` / `CreateClass`。** `TJitModule.MethodIV` と同じ形：
   `Cs := IValuesToC(Inputs)`（オブジェクトはクローン）。`P := ati_object_method_(FRaw,
   PChar(Name), Cs, n)` / `ati_object_getattr_(FRaw, PChar(Name))` /
   `atm_create_class_(FModule, PChar(QualifiedName), Cs, n)`。`try … finally FreeIValues(Cs)`
   の中で `TchCheck`。`Result := TIValue.FromC(P)`。C は `self` をコピーする
   （`inputs.push_back(*i)`）ので `FRaw` は有効なまま。`GetAttr` は tch-rs の nil 確認を
   残す（`ETorchError('ivalue: getattr returned nil')`。`PROTECT` 下では `TchCheck` の後は
   到達不能、`FromC` 自身のものと同様）。
6. **Destroy。** `if FRaw <> nil then ati_free(FRaw)`、`InterlockedDecrement(LiveObjects)`。
   決して例外を出さず、エラースロットも読まない（4.1）。
7. **モジュールの寿命。** オブジェクトは `TJitModule` より長生きする（上で*実測*）。
   `IJitObject` はモジュールへの参照を持たない。ユニットヘッダに書く。
8. **一時変数。** H1（4.1）と同じ：式の中で作られたオブジェクトはルーチンが戻るまで
   ルーチンの一時スロットで生きる（M10 で*実測*：名前付き変数をすべて解放した後も
   ルーチン内では生存数 1、戻った後に 0）。したがってテストは `JitLiveObjects` と
   `TchLiveHandles` を呼び出し側のルーチンで比較する。

**L2（`TchSys.pas`）**、`torch_api.h` のとおり：

```pascal
function  atm_create_class_(m: PTorchModule; clz_name: PChar; ivalues: PPTorchIValue;
  nivalues: cint): PTorchIValue; cdecl; external LibTch;
function  ati_object_method_(i: PTorchIValue; method_name: PChar; ivalues: PPTorchIValue;
  nivalues: cint): PTorchIValue; cdecl; external LibTch;
function  ati_object_getattr_(i: PTorchIValue; attr_name: PChar): PTorchIValue; cdecl; external LibTch;
function  ati_clone(i: PTorchIValue): PTorchIValue; cdecl; external LibTch;
```

4つとも `PROTECT` されエラー時は nil を返す（各呼び出し後に `TchCheck`）。ユニット
コメントの「未宣言」リストは `atm_fuser_cuda_*` だけになる。**フォークへのパッチ：なし。**

**`tests/jit/jit_test.pas`、グループ 14「Objects」**（手計算できる数値。`x = [3, 4, 5]`、
`T1 = [1, 2, 3]`、`T2 = [4, 5, 6]`、すべて kFloat。`Before := JitLiveObjects` と
`TchLiveHandles` は呼び出し側で取る）：
- a. `jit6`：`foo6.pt`、`R := M.ForwardIV([x])` → `R.Tag = ivObject`、`R.TagName =
  'Object'`。`O := R.AsObject`。`O.MethodIV('y', []).AsTensor = [6, 8, 10]`。
  `O.GetAttr('x').AsTensor = [3, 4, 5]`。`R.AsTensor` は `ETorchError` `'ivalue: expected
  Tensor, got Object'`。`M.Forward([x])` は `ETorchNativeError` "forward did not return a
  tensor"（`atm_forward` の `isTensor` 確認。**(H27)**）。
- b. エラー（`ETorchNativeError`、メッセージが含む）：`O.GetAttr('nope')` → `does not have
  an attribute with name 'nope'`。`O.MethodIV('nope', [])` → `Couldn't find method:
  'nope'`。`O.MethodIV('y', [7])` → `Expected at most 1 argument(s)`。
- c. `jit_double_free`：`foo7.pt`、`Inp := M.MethodIV('make_input_object', [T1, T2])` →
  `ivObject`。`M.MethodIV('add_them', [Inp]).AsTensor = [5, 7, 9]`。**同じ `Inp` で同じ
  呼び出しをもう一度** → `[5, 7, 9]`（issue 475 の回帰：ハンドルは渡されても生き残る）。
  `Inp.AsObject.GetAttr('foo') = [1, 2, 3]`、`'bar' = [4, 5, 6]`。
- d. `CreateClass`：`O := M.CreateClass('__torch__.InputObject', [T1, T2])`。
  `M.MethodIV('add_them', [O]) = [5, 7, 9]`（または `[TIValue.FromObject(O)]`）。
  `CreateClass('InputObject', [T1, T2])` → `Could not find class with name: 'InputObject'
  in module.`。`CreateClass('__torch__.InputObject', [T1])` → `__init__() is missing value
  for argument 'bar'`。`M.MethodIV('add_them', [5])` → `Expected a value of type
  '__torch__.InputObject`。`foo6.pt` で：`CreateClass('__torch__.TorchScriptClass',
  [x]).MethodIV('y', []) = [6, 8, 10]`（**(H27)**）。
- e. コンテナ：`W := TIValue.FromC(TIValue.Tuple([O, 42]).ToC)` → `W.Count = 2`、
  `W.Item(1).AsInt = 42`、`W.Item(0).AsObject.GetAttr('foo') = [1, 2, 3]`、
  `W.Item(0).AsObject.Raw <> O.Raw`（新しい `IValue`、同じオブジェクト）。同じ
  オブジェクトを `GenericList([O])`（`Item(0)`）と `GenericDict(['k', O])`（`Value(0)`）
  でも（**(H26)**）。
- f. 共有と寿命：`A := TIValue.FromObject(O); B := A; A.AsObject.Raw = B.AsObject.Raw`。
  `A := Default(TIValue)`。`B.AsObject.GetAttr('foo')` は引き続き `[1, 2, 3]`。
  `O.GetAttr('bar')` の **前に** `M.Free` → 引き続き `[4, 5, 6]`（オブジェクトは
  モジュールより長生き）。グループのルーチンが戻った後：`JitLiveObjects = Before`、
  `TchLiveHandles` は開始時の値。プログラム最終行に `TchLiveHandles = 0` と並べて
  `JitLiveObjects = 0` を足す。
- g. リークループ（**(H28)**）：小さなルーチン内で `foo6` のオブジェクトに `10^4` 回
  `O.MethodIV('y', [])`。その後 `JitLiveObjects` と `TchLiveHandles` は不変（C++ 側に
  カウンタはないので、Pascal のカウンタと 4.1 のループと同様の平坦な RSS が証拠）。

**モック**（`tests/mock/mock_tch.c`、配線のみ）：`mock_ivalue` にタグ 14 用の `char *cls`
と `char **names` を足す。属性は `items` に（`n` 個）、名前はコンストラクタ順に `a0`、
`a1`、…。`atm_create_class_(m, clz, ivs, n)` は `mock_last_class` を記録し、`clz` に
`missing` を含むと失敗、そうでなければ `n` 個のクローンした属性を持つオブジェクトを
返す。`ati_object_getattr_(o, name)`：`expect_tag(o, 14)`、名前の属性のクローン、
未知の名前は `set_err("mock: no attribute …")` で nil。`ati_object_method_(o, name, ivs,
n)`：`expect_tag(o, 14)`、`mock_last_method` を記録。`name == "fail"` はエラーで nil、
それ以外は属性のクローンの後に引数のクローンを並べたタプル。`ati_clone` → `iv_clone`
（モックではディープコピーで、生きている ivalue として数える。モックは配線を確認する
もので同一性は確認しない）。`iv_clone` と `ati_free` は `cls` と `names` をコピー／解放
する。14 への `ati_length` は libtorch と同様に失敗する。既存の `atm_forward_`/
`atm_method_`（クローンのタプル）はそのままオブジェクトを運べる。
`tests/mock/jit_mock_test.pas` に新しい `TestObjects`：
1. `O := M.CreateClass('__torch__.Foo', [1, 2.5])` → `mock_last_class`、
   `mock_live_ivalues = 1`、`JitLiveObjects = 1`。
2. `O.GetAttr('a1').AsDouble = 2.5`。`GetAttr('zz')` → `ETorchNativeError`。それぞれの後
   `mock_live_ivalues` は 1 に戻る。
3. `O.MethodIV('m', ['x'])` → タプル `(1, 2.5, 'x')`、`mock_last_method = 'm'`。
   `MethodIV('fail', [O])` は例外を出し `mock_live_ivalues = 1` のまま（クローンした
   入力は解放された）。
4. 共有：`A := TIValue.FromObject(O); B := A; A := Default(TIValue)`。
   `B.AsObject.Raw = O.Raw`。3つすべてを解放するまで数は不変（呼び出し側で確認）。
5. 往復 `FromC(Tuple([O, 42]).ToC)`：`Item(0).Tag = ivObject`、
   `Item(0).AsObject.GetAttr('a0').AsInt = 1`。両オブジェクトが生きている間
   `mock_live_ivalues = 2`（モックのクローンは別セル）、呼び出し側がすべて解放すると 0。
6. モックのモジュールで `M.MethodIV('f', [O])`：`Item(0).Tag = ivObject`、その後数は戻る。
7. 失敗する兄弟：`FromC(Tuple([O, TIValue.FromDevice(Cpu)]).ToC)` は Device の子で例外。
   `mock_live_ivalues` はオブジェクト自身のセルだけに戻り、`JitLiveObjects` は不変
   （所有権リストの手順4）。
8. プログラムの最終行に `JitLiveObjects = 0` を足す。
   *実装では*（ローカルセッション6）、モックのオブジェクトは1セル＋属性ごとに1セルなので、
   上の「1」と「2」は `Cells`（`[1, 2.5]` で 3）と `2 * Cells` になる。項目7は文の前後の
   差分で確認する。項目5〜6の一時変数がまだハンドルを持っているため（H1）。

**仮説（本物の libtorch が必要。上のそれ以外はすべて実測）：**
- **(H26)** オブジェクトは、タプル（実測）と同様に `GenericList` と `GenericDict` の値と
  しても往復する：コンテナより長生きする新しいタグ 14 の `IValue`。
- **(H27)** `foo6.pt` への `atm_create_class_('__torch__.TorchScriptClass', [x])` は
  `y()` が `2x` のオブジェクトを与え、`foo6.pt` への `atm_forward`（テンソル API）は
  "forward did not return a tensor" を出す（`torch_api.cpp` の `isTensor` 確認は読んだ
  だけで、走らせていない）。
- **(H28)** `10^4` 回のオブジェクトメソッド呼び出しで `JitLiveObjects`、`TchLiveHandles`、
  RSS が平坦。
- **結果（ローカルセッション6、2026-10-12、libtorch 2.13.0 CPU）：** H26、H27、H28 は
  成立。タプル、`GenericList`、`GenericDict` の値はそれぞれ新しいタグ 14 のポインタ
  （`Raw` が異なる）を与え、属性が読み戻せる。
  `CreateClass('__torch__.TorchScriptClass', [x]).y() = [6, 8, 10]`。`Forward` は
  "forward did not return a tensor" を出す。`10^4` 回のメソッド呼び出し：生存ハンドル 2、
  オブジェクト 1 が前後で同じ、RSS 127148 KiB → 127148 KiB。テストした6つのメッセージ（項目 a、b、d）は
  表どおりに一致。
- 取り込み済みの資材では確認できず、よって主張しないこと：一方のクローンを通じた変更が
  他方から見えること（変更するメソッドを持つ資材がなく、`Define` は TorchScript の
  クラスを宣言できない）。`IValue` のコピーコンストラクタから従うが、後の資材で確認
  してよい。

#### 4.6.10 マイルストーン3のレイヤー、`nn/conv.rs`、`conv_transpose.rs`、`group_norm.rs`、`rnn.rs`、`mod.rs`（`Id`）、`tests/nn_tests.rs` より

設計セッション7（ローカル機、本物の libtorch 2.13.0 CPU、FPC 3.2.2）。4.6.5 の
先送りリストを 4.6.5 と同じ型で：設定 record + `Default*Config`、コンストラクタ2つ、
tch-rs の変数名と登録順（`.ot` ファイルが相互に読める）。以下の数値はすべて生成 op に
対して*実測*（プローブはスクラッチパッド内、コミットしない）。レイヤークラス自体は
ローカルの実装者の仕事。

**tch-rs の `ConvConfigND<ND>` を FPC でどう表すか（決定）。** tch-rs は
`ND = [i64; 1|2|3]` 上のジェネリックな設定とレイヤーを1つ持ち、スカラーの `ConvConfig`
を取る `conv1d/2d/3d` と、スカラーを繰り返す `Create::make_array` を添えている。Pascal
では*ジェネリックでない1つの* `TConvConfigND`（次元ごとのフィールドは動的配列、
`Nd = Length`）、`Forward` で `FNd` により分岐する*1つの*基底クラス `TConvND`、そして
スカラー設定のコンストラクタだけを持つ薄いサブクラス `TConv1D/2D/3D`。FPC のジェネリック
record は測らずに却下：`specialize TConvConfigND<TInt3>` は互いに無関係な3つの型になり、
それぞれに `Default` 関数が要るうえ、基底クラスはどうせ次元で分岐する（Pascal には
`AsRef<[i64]>` も型ごとの trait 実装もない）ので、ジェネリックは何も買わない。採用した
形が頼るものは*実測*（M-A）：基底のコンストラクタ
`Create(P, In, Out, const KSizes: array of Int64; const Cfg: TConvConfigND)` とサブ
クラスの `overload` コンストラクタ2つは、`TConv2D.Create(P, 1, 1, 3)`、
`TConv2D.Create(P, 1, 1, 3, Cfg)`、**および**継承された
`TConv2D.Create(P, 1, 1, [3, 3], CfgND)` のどれも曖昧さなく解決する。サブクラスの
コンストラクタは `inherited Create(P, In, Out, [K, K], ConvConfigToND(Cfg, 2))` を呼ぶ。

```pascal
  TConvConfigND = record                     // ConvConfigND<[i64; N]>、N = Length(Stride)
    Stride, Padding, Dilation: TInt64Array;  // 3つとも長さ Nd
    Groups: Int64; Bias: Boolean;
    WsInit, BsInit: TInit; PaddingMode: TPaddingMode;
  end;
  function DefaultConvConfigND(Nd: Integer): TConvConfigND;          // [1..], [0..], [1..], 1, True, KaimingUniform, Constant(0), pmZeros
  function ConvConfigToND(const Cfg: TConvConfig; Nd: Integer): TConvConfigND;  // Create::conv の make_array
  function PadWithMode(const X: TTensor; Mode: TPaddingMode;
    const Pad: array of Int64): TTensor;     // PaddingMode::pad: X.pad(Pad, Name, NoDouble)

  TConvND = class(TModule)                   // Conv<ND>; nn::conv
  private
    FNd: Integer; FCfg: TConvConfigND;
    FPadTwice, FZeroPad: TInt64Array;        // reversed_padding_repeated_twice; [0, ..]
  public
    Weight, Bias: TTensor;
    constructor Create(const P: TVarPath; InDim, OutDim: Int64;
      const KSizes: array of Int64; const Cfg: TConvConfigND); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
    property Nd: Integer read FNd;
  end;
  TConv1D = class(TConvND)                   // conv1d。TConv2D と TConv3D も同一
  public
    constructor Create(const P: TVarPath; InDim, OutDim, KSize: Int64); overload;
    constructor Create(const P: TVarPath; InDim, OutDim, KSize: Int64; const Cfg: TConvConfig); overload;
  end;

  TConvTransposeConfig = record              // ConvTransposeConfig（スカラー）
    Stride, Padding, OutputPadding, Dilation, Groups: Int64; Bias: Boolean;
    WsInit, BsInit: TInit;                   // PaddingMode はない（tch-rs と同じ）
  end;
  TConvTransposeConfigND = record
    Stride, Padding, OutputPadding, Dilation: TInt64Array;
    Groups: Int64; Bias: Boolean; WsInit, BsInit: TInit;
  end;
  function DefaultConvTransposeConfig: TConvTransposeConfig;         // 1, 0, 0, 1, 1, True, KaimingUniform, Constant(0)
  function DefaultConvTransposeConfigND(Nd: Integer): TConvTransposeConfigND;
  function ConvTransposeConfigToND(const Cfg: TConvTransposeConfig; Nd: Integer): TConvTransposeConfigND;
  TConvTransposeND = class(TModule)          // ConvTransposeND<ND>
  private FNd: Integer; FCfg: TConvTransposeConfigND;
  public
    Weight, Bias: TTensor;
    constructor Create(const P: TVarPath; InDim, OutDim: Int64;
      const KSizes: array of Int64; const Cfg: TConvTransposeConfigND); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
  end;
  TConvTranspose1D = class(TConvTransposeND) { スカラーのコンストラクタ2つ } end;  // 2D、3D も

  TGroupNormConfig = record CudnnEnabled: Boolean; Eps: Double; Affine: Boolean; WsInit, BsInit: TInit; end;
  function DefaultGroupNormConfig: TGroupNormConfig;                 // True, 1e-5, True, Constant(1), Constant(0)
  TGroupNorm = class(TModule)
  private FCfg: TGroupNormConfig; FNumGroups, FNumChannels: Int64;
  public
    Weight, Bias: TTensor;                   // Affine が False なら IsNil
    constructor Create(const P: TVarPath; NumGroups, NumChannels: Int64); overload;
    constructor Create(const P: TVarPath; NumGroups, NumChannels: Int64; const Cfg: TGroupNormConfig); overload;
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;
    property NumGroups: Int64 read FNumGroups;  property NumChannels: Int64 read FNumChannels;
  end;

  TRNNConfig = record                        // RNNConfig、LSTM と GRU で共通
    HasBiases: Boolean; NumLayers: Int64; Dropout: Double; Train: Boolean;
    Bidirectional, BatchFirst: Boolean;
    WIhInit, WHhInit, BIhInit, BHhInit: TInit;   // b_*_init は tch-rs では Option<Init>。逸脱の項を参照
  end;
  function DefaultRNNConfig: TRNNConfig;     // True, 1, 0, True, False, True, KaimingUniform x2, Constant(0) x2
  TRNNState = record H, C: TTensor; end;     // LSTMState((h, c))。GRUState(h) は C を nil のまま
  TRNN = class abstract                      // trait RNN。TModule ではない（tch-rs の LSTM/GRU も Module を実装しない）
  private
    FFlatWeights: TTensorArray; FHiddenDim: Int64; FCfg: TRNNConfig;
  protected
    constructor Create(const P: TVarPath; InDim, AHiddenDim, GateMul: Int64; const Cfg: TRNNConfig);  // rnn_weights
    function BatchDimIndex: Integer; inline; // BatchFirst なら 0、でなければ 1
  public
    function ZeroState(BatchDim: Int64): TRNNState; virtual; abstract;
    function Step(const Input: TTensor; const State: TRNNState): TRNNState;       // [batch, features]
    function Seq(const Input: TTensor; out State: TRNNState): TTensor;             // BatchFirst なら [batch, seq, features]
    function SeqInit(const Input: TTensor; const InState: TRNNState; out OutState: TRNNState): TTensor; virtual; abstract;
    property FlatWeights: TTensorArray read FFlatWeights;
    property HiddenDim: Int64 read FHiddenDim;
    property Config: TRNNConfig read FCfg;
  end;
  TLSTM = class(TRNN)
  public
    constructor Create(const P: TVarPath; InDim, AHiddenDim: Int64); overload;
    constructor Create(const P: TVarPath; InDim, AHiddenDim: Int64; const Cfg: TRNNConfig); overload;
    function ZeroState(BatchDim: Int64): TRNNState; override;
    function SeqInit(const Input: TTensor; const InState: TRNNState; out OutState: TRNNState): TTensor; override;
  end;
  TGRU = class(TRNN)  { 同じ4メンバ } end;

  TIdentity = class(TModule)                 // nn::Id
    function Forward(const X: TTensor; Train: Boolean = False): TTensor; override;  // Result := X
  end;
```

レイヤーごと — 変数（名前 `[形]`、デフォルトの初期化、登録順）、設定のデフォルト、
`Forward` が呼ぶ op：

| レイヤー（tch-rs のファイル） | 変数、登録順 | 設定のデフォルト | `Forward` |
|---|---|---|---|
| `TConvND` / `TConv1D` / `TConv3D`（`conv.rs`。`TConv2D` も同じ基底に移る、API は不変） | `Bias` なら `bias [Out]` `BsInit`。`weight [Out, In div Groups, K1, .., KNd]` `WsInit` | `DefaultConvConfig` は 4.6.5 のとおり。`DefaultConvConfigND(Nd)` は同じ値を `Nd` 回繰り返したもの | `pmZeros`：`X.conv{Nd}d(Weight, Bias, Stride, Padding, Dilation, Groups)`。他のモード：`PadWithMode(X, Mode, FPadTwice).conv{Nd}d(Weight, Bias, Stride, FZeroPad, Dilation, Groups)`。`case FNd of 1: conv1d; 2: conv2d; 3: conv3d`。コンストラクタは `Length(KSizes)` が 1..3 で `Stride`、`Padding`、`Dilation` がその長さでなければ `ETorchError` |
| `TConvTransposeND` / `1D` / `2D` / `3D`（`conv_transpose.rs`） | `Bias` なら `bias [Out]` `BsInit`。`weight [In, Out div Groups, K1, .., KNd]` `WsInit`（`In` が先） | `Stride` 1、`Padding` 0、`OutputPadding` 0、`Dilation` 1、`Groups` 1、`Bias` True、`WsInit` KaimingUniform、`BsInit` Constant(0) | `X.conv_transpose{Nd}d(Weight, Bias, Stride, Padding, OutputPadding, Groups, Dilation)` — 生成された引数順（groups が dilation の前）は C のもの。パディングモードなし |
| `TGroupNorm`（`group_norm.rs`） | `weight [NumChannels]` `WsInit`、`bias [NumChannels]` `BsInit`、どちらも `Affine` のときだけ | `CudnnEnabled` True、`Eps` 1e-5、`Affine` True、`WsInit` Constant(1)、`BsInit` Constant(0) | `X.group_norm(NumGroups, Weight, Bias, Eps, CudnnEnabled)` |
| `TLSTM` / `TGRU`（`rnn.rs`、`rnn_weights`） | `L` in `0..NumLayers-1`、`D` in `0..NumDirections-1`（`D = 1` なら `Sfx` = `'_reverse'`）の順に：`weight_ih_l{L}{Sfx} [GateDim, InL]` `WIhInit`、`weight_hh_l{L}{Sfx} [GateDim, Hidden]` `WHhInit`、次に `HasBiases` なら `bias_ih_l{L}{Sfx} [GateDim]` `BIhInit`、`bias_hh_l{L}{Sfx} [GateDim]` `BHhInit`。`InL = InDim`（`L = 0`）、それ以外は `Hidden * NumDirections`。`GateDim = 4 * Hidden`（LSTM、ゲート i, f, g, o）または `3 * Hidden`（GRU、ゲート r, z, n）。`FFlatWeights` は同じ並びの同じリスト（`lstm`/`gru` の `params`） | `HasBiases` True、`NumLayers` 1、`Dropout` 0、`Train` True、`Bidirectional` False、`BatchFirst` True、`WIhInit`/`WHhInit` KaimingUniform、`BIhInit`/`BHhInit` Constant(0) | `SeqInit`：LSTM は `Input.lstm([InState.H, InState.C], FFlatWeights, HasBiases, NumLayers, Dropout, Train, Bidirectional, BatchFirst, Result, OutState.H, OutState.C)`、GRU は `Input.gru(InState.H, FFlatWeights, ..., Result, OutState.H)`。`ZeroState(B)`：`TTensor.zeros([NumLayers * NumDirections, B, Hidden], FFlatWeights[0].Kind, FFlatWeights[0].Device)` を `H` に（LSTM は同じハンドルを `C` にも、tch-rs の `shallow_clone`）。`Step(X, S)`：`SeqInit(X.unsqueeze(1 - BatchDimIndex), S, Result)`、出力は捨てる。`Seq(X, S)`：`SeqInit(X, ZeroState(X.Shape[BatchDimIndex]), S)` |
| `TIdentity`（`mod.rs` の `Id`） | なし | — | `X` を返す（record のコピー、同じハンドル） |

決定事項と理由：
- **族ごとに基底1つ、サブクラスはスカラーのコンストラクタのためだけ。** `TConv2D` の
  公開 API（コンストラクタ2つ、`Weight`、`Bias`、`Forward`）は変わらない。本体は
  `TConvND` に移り、`TConv2D.Create(P, In, Out, K, Cfg)` は
  `inherited Create(P, In, Out, [K, K], ConvConfigToND(Cfg, 2))` になる。4.6.7 の
  グループ8の数値はこの形で再実行して不変（*実測*）。次元ごとの設定が欲しい
  ユーザーは `TConvConfigND` を組んで `TConvND.Create` か `TConv2D` の継承コンストラクタ
  を使う。
- **`PadWithMode` は公開**（tch-rs の `PaddingMode::pad`）。tch-rs の `pad` テストを
  移植でき、`TConvND.Forward` もこれを使う。`pmZeros` は `'constant'`（tch-rs
  `PaddingMode::to_string`。現在の private な `ModeNames` はそのスロットが `'zeros'`
  だが `Forward` は到達しない — 置き換える）。
- **reversed padding repeated twice は tch-rs ではなく PyTorch に従う（逸脱）。**
  `Padding = [Ph, Pw]` のとき `pad` が欲しいのは `[Pw, Pw, Ph, Ph]`（最後の次元の
  左右が先）。tch-rs の `conv()` は `[Pw, Ph, Pw, Ph]`（反転してもう一度反転）を作り、
  パディングが全部等しいとき — つまり皆が使うスカラー設定のとき — だけ正しい。*実測*：
  `TConv2D` の ND で `Padding [1, 0]`、reflect、`KSizes [3, 1]`、重み 1、入力
  `[[1, 2], [3, 4]]` は PyTorch の順で `[[7, 10], [5, 8]]`、tch-rs の順では
  `[1, 1, 1, 3]` の `[5, 8, 5]`。よって
  `FPadTwice[2*I] = FPadTwice[2*I + 1] = Padding[Nd - 1 - I]`。
- **`TRNNState` は両レイヤーで1つの record（逸脱）。** tch-rs は `LSTMState((h, c))`
  と `GRUState(h)` を `RNN` trait の関連型として持つ。関連型のジェネリックがないので、
  共通の抽象 `TRNN` には状態型が1つ要り、`TGRU` は `C` を nil のまま（`C.IsNil`）に
  する。アクセサ `h()`/`c()`/`value()` は単にフィールド。
- **`Seq`/`SeqInit` は出力を返し、状態は `out` で戻す**（tch-rs はタプル
  `(output, state)` を返す）。`Step` は tch-rs と同じく新しい状態を結果として返す。
  *実測*（M-B）：FPC は `TTensor` の record の `out` 引数を入口で finalize する
  （H8 の再現）ので、`L.SeqInit(X, S, S)` は本体の前に `S.H` を nil にし、op は
  `ETorchError: undefined tensor passed as hx to gru` を投げる — きれいな失敗。
  文書化：`InState` と `OutState` は別の変数でなければならない。*実測*（M-B2）：
  `S := L.Step(X, S)` は安全。関数結果は一時変数を経由し、本体は古い `S` を見る。
- **`BatchFirst = False` が動く（逸脱）。** tch-rs の `seq` は `batch_first` に
  関わらず `size()[0]` をバッチとし、`step` は `unsqueeze(1)` するので、
  `batch_first: false` では両方が間違ったバッチサイズを `zero_state` に渡す。Pascal
  は両所で `BatchDimIndex`（0 か 1）を使う。コストは `if` 2つ。*実測*：`batch_first`
  False の `gru` は `[3, 5, 2]` に対し `[3, 5, 4]`、`h [1, 5, 4]` を返す。
- **`BIhInit`/`BHhInit` は素の `TInit`**（tch-rs は `Option<Init>` で、`has_biases`
  のとき `unwrap()` — `None` は panic するだけ）。素のフィールドで panic 経路が消える。
  `HasBiases` False なら無視。
- **`ZeroState` は kind と device を呼び出し時に `FFlatWeights[0]` から読む**（tch-rs は
  `vs.device()` を生成時に保存し、kind は呼び出し時に読む）。生成後の store への
  `SetKind`/`SetDevice` が反映される。小さな逸脱、厳密により寛容。
- **cuDNN の重み平坦化** はここでは CUDA/ROCm マイルストーンに回し、4.8（H30）で実装
  済み：store が CUDA かつ cuDNN ありのとき、`TRNN` のコンストラクタが
  `_cudnn_rnn_flatten_weight` を呼ぶ。バイアスなしの重みのストライドは 2（PyTorch に従う。
  tch-rs は 4 を渡す）。CPU と ROCm（cuDNN なし）では呼ばない。
- **`TRNN` は `TModule` ではない**。tch-rs と同じ。op が受け取る `Train` は
  `Config.Train`（層間の dropout にだけ効く）で、`Forward` の引数ではない。
  `TSequential` に RNN を入れたいユーザーは `Seq` を `TFuncModule` のメソッドで包む。
- **`Id` は `TIdentity`**（名前だけ。Pascal で `Id` は「識別子」と読める）。
  `TSequential` のスロットを条件付きで埋めるための退化したレイヤー。

ここの CPU libtorch では測れず、仮説として残すもの：
- **(H29)** tch-rs の `lstm`/`gru`/`conv_transpose2d`/`group_norm` が書いた `.ot`
  ファイルとの相互運用（名前と形は構成上一致する。ファイルを作るには Rust ツール
  チェーンが要る）。
- **(H30)** CUDA/ROCm の store での cuDNN 平坦化呼び出し（項目3）— 条件・呼び出し・
  テストは 4.8（「GPU 上の H13 と H30」、GPU テスト項目 8）に移った。

**ローカルセッション7（2026-10-12）で `src/TchNN.pas` に実装。** `tests/nn/nn_test.pas`
のグループ 11（44 チェック）は libtorch 2.13.0 CPU で上の数値どおりにすべて通る。設計が
見落としていたコンパイラの事実が2つ（どちらも *実測*）：コンストラクタの引数名
`HiddenDim` はプロパティ `HiddenDim` と重複識別子になる（FPC は引数名をクラスのメンバと
照合する）ので、RNN のコンストラクタは `AHiddenDim` を取る。protected の `TRNN.Create` は
警告 3018（"Constructor should be public"）を出すので、`TJitModule.CreateRaw` と同じく
`{$push}{$warn 3018 off}` で抑える。任意のモック確認（ローカル手順の項目7）は省いた：
名前と順序は libtorch に対して確認している。

テスト一覧、`tests/nn/nn_test.pas` のグループ11「マイルストーン3のレイヤー」
（数値は tch-rs と記したもの以外、ここで生成 op に対して*実測*）：
  1. `PadWithMode`（tch-rs `pad`）：`[1, 2, 3]` を zeros `[1, 1]` →
     `[0, 1, 2, 3, 0]`。`[1, 2, 3, 4].view([1, 2, 2])` を reflect `[1, 1, 1, 1]` →
     `[4, 3, 4, 3, 2, 1, 2, 1, 4, 3, 4, 3, 2, 1, 2, 1]`。
  2. `TConv1D(1, 1, 3)`、`Padding 1`、`Bias False`、重み 1、入力 `[1, 2, 3]`
     （`[1, 1, 3]`）：zeros `[3, 6, 5]`、reflect `[5, 6, 7]`、replicate `[4, 6, 8]`、
     circular `[6, 6, 6]`。`TConv1D(4, 6, 3)` は `bias [6]` の次に `weight [6, 4, 3]`
     を登録。
  3. `TConv2D`：グループ8の4結果は不変。ND の非対称パディング `[1, 0]` reflect、
     `KSizes [3, 1]`、重み 1 → `[[7, 10], [5, 8]]`（形 `[1, 1, 2, 2]`）。
     `DefaultConvConfigND(2)` は `ConvConfigToND(DefaultConvConfig, 2)` とフィールド
     ごとに等しい。長さ4の `KSizes`、または長さの違う `Stride` は `ETorchError`。
  4. `TConv3D(1, 1, 2)`、重み 1、バイアスなし、`1..8` を `[1, 1, 2, 2, 2]` として →
     `[36]`、形 `[1, 1, 1, 1, 1]`。`TConvND(2, 3, [3, 3, 3])` に `Padding [1, 0, 0]`
     で `[1, 2, 4, 4, 4] → [1, 3, 4, 2, 2]`、weight `[3, 2, 3, 3, 3]`。
  5. `TConvTranspose2D(1, 1, 2)`、重み 1、`Bias False`、入力 `[[1, 2], [3, 4]]`：
     stride 1 → `[1, 1, 3, 3]` `[1, 3, 2, 4, 10, 6, 3, 7, 4]`。stride 2 →
     `[1, 1, 4, 4]` `[1, 1, 2, 2, 1, 1, 2, 2, 3, 3, 4, 4, 3, 3, 4, 4]`。
     `TConvTranspose1D(1, 1, 2)` に `[1, 2, 3]` → `[1, 3, 5, 3]`。stride 2、
     `OutputPadding 1` → `[1, 1, 7]` `[1, 1, 2, 2, 3, 3, 0]`。
     `TConvTranspose3D(2, 3, 3)`：weight `[2, 3, 3, 3, 3]`（`bias [3]` の後に登録）、
     `[1, 2, 4, 4, 4] → [1, 3, 6, 6, 6]`。
  6. `TGroupNorm(2, 4)` に `[1, 2, 3, 4].view([1, 4, 1])` → `[-1, 1, -1, 1]` の
     1e-4 以内（`Eps` 1e-5 でちょうど ±0.99998）。`weight [4]`、`bias [4]` を登録。
     `Affine False` は何も登録せず、それでも正規化する。tch-rs `group_norm_test`：
     `TGroupNorm(2, 10)` に `randn [1, 10, 7]` で形を保つ。
  7. `TGRU` と `TLSTM`、tch-rs の5設定（デフォルト。`HasBiases` False。
     `Bidirectional`。`NumLayers 2`。両方）、`InDim 2`、`Hidden 4`、バッチ 5、
     seq 3：`ZeroState(5)` からの `randn [5, 2]` への `Step` は `H`（と `C`）
     `[LayerDim, 5, 4]`。`randn [5, 3, 2]` への `Seq` は `[5, 3, 4 * NumDirections]`。
     変数数は `4 * NumLayers * NumDirections`（バイアスなしなら `2 *`）。2層双方向の
     ケースの名前は `weight_ih_l0`、`weight_hh_l0`、`bias_ih_l0`、`bias_hh_l0`、
     `weight_ih_l0_reverse`、…、`weight_ih_l1 [12, 8]`（GRU）… `bias_hh_l1_reverse`、
     この順。`BatchFirst False`：`[3, 5, 2]` への `Seq` → `[3, 5, 4]`。
  8. 手計算の数値：`TGRU(1, 1)`、重みすべて 0、`bias_ih_l0 := [0, 0, 1]`
     （`NoGradGuard` 下）、`zeros [1, 1]` への `Step` → `H = 0.380797`
     （`= tanh(1) / 2`：r = z = σ(0) = ½、n = tanh(1)、h' = (1 − z)·n）。
     `TLSTM(1, 1)`、`bias_ih_l0 := [0, 0, 1, 0]` → `C = 0.380797`
     （`= ½·tanh(1)`：i = ½、g = tanh(1)）、`H = 0.181700`（`= ½·tanh(0.380797)`）。
     どちらも 1e-5 以内。
  9. `L.SeqInit(X, S, S)` は `ETorchError`（メッセージに `hx`）。
     `S := L.Step(X, S)` は動く。
  10. `TIdentity.Forward(X).Raw = X.Raw`。`TIdentity` + `AddFn(@Relu)` の
      `TSequential` は ReLU 単体と同じ振る舞い。
  11. レイヤーと store を解放した後、`TchLiveHandles` が開始時の値に戻る。

### 4.7 勾配モードと全体設定

```pascal
function  SetGradEnabled(Enabled: Boolean): Boolean;   // 以前の値を返す。libtorch ではスレッドローカル
function  NoGradGuard: IInterface;                     // 解放されると以前のモードに戻す
procedure ManualSeed(Seed: Int64);
procedure SetNumThreads(N: Integer); function GetNumThreads: Integer;
function  CudaIsAvailable: Boolean; function CudaDeviceCount: Integer;
```

使い方：`var G: IInterface; ... G := NoGradGuard; Loss := Model.Forward(X);`。
**(H11)** FPC はインターフェース型のローカル変数をルーチンの終わり（ブロックの
終わりではない）で解放するので、ガードはルーチンの残り全体に効きます。範囲を狭めたい
ときは、`SetGradEnabled` と `try..finally` を使うのが代わりの方法です。autocast も
後で同じ形にします。
**(H11) 解決**（手順7）：ローカル変数に持ったガードは、ルーチンの最後の文のあと
（内側の `begin..end` ブロックの終わりではない）に解放され、例外でルーチンを抜けるときは
巻き戻しの途中で解放されます。**落とし穴：** 戻り値を代入せずに `NoGradGuard;` と
呼ぶと、ガードは次の文より前にすぐ解放されるので効果がありません。API のコメントに
書くこと。

### 4.8 GPU デバイス：CUDA と ROCm（決定、設計セッション8）

範囲：既存の Pascal API を、libtorch 2.13.0 の CUDA 版または ROCm（HIP）版で、同じ
`TchSys`/`Tch`/`TchNN`/`TchJit` のソースのまま 1 枚の GPU で動かす。最初の対象は手元の
AMD Radeon RX 9070（`gfx1201`）での ROCm。CUDA との違いは展開する libtorch アーカイブ
だけ。**(H31)**〜**(H36)** には ROCm 版 libtorch が必要だった。すべてこの節末尾の
「結果」（ローカルセッション8）で答えが出ており、本文と食い違う箇所は「結果」が優先する。

**ローカルで確認したこと（設計セッション8、2026-10-11）：**
- `rocm-smi --showproductname`：GPU[0] RX 9070、GFX version `gfx1201`；GPU[1] Raphael の
  iGPU、`gfx1036`。`/sys/class/kfd/kfd/topology/nodes/` にも両方ある
  （`gfx_target_version` 120001 と 100306）ので、カーネル側（amdgpu + KFD、kernel 7.0.0）
  は動いている。
- インストール済みの ROCm ユーザー空間は `rocm-smi 7.1.1` と `librocm_smi64`（Ubuntu
  パッケージ）だけ。`/opt/rocm` なし、`libamdhip64` なし、MIOpen なし、
  `rocminfo`/`hipconfig` なし。ユーザーは `render`/`video` グループに入っていないが、
  `/dev/kfd` と `/dev/dri/renderD*` にはシートの ACL が付いていて、デスクトップのログイン
  からは既に読み書きできる。
- `libtorch/include/ATen/Context.h` 638〜650 行（CPU アーカイブのヘッダはどの変種とも
  同じ）：*"HIP masquerades to be CUDA (e.g., when you say CUDA, on a HIP build of ATen,
  this actually means HIP)"*。つまり ROCm 版 libtorch では `at::kCUDA`、
  `device_of_int(d >= 0)`、`torch::cuda::*`、`atc_*`、`atm_fuser_cuda_*`、`TDevice.Cuda(N)`
  がそのまま AMD GPU を指す。以下の API で「CUDA」は「GPU バックエンド」の意味。
- `libtorch/share/cmake/Caffe2/Caffe2Config.cmake`：CPU アーカイブでは
  `if (OFF) include(public/LoadHIP.cmake)`。ROCm アーカイブでは `if (ON)` で、
  `LoadHIP.cmake` は `$ROCM_PATH` か `/opt/rocm` の ROCm SDK を探す（`find_package(hip ...)`）。
  つまり **ROCm 版 libtorch に対する `find_package(Torch)` はランタイムだけでなく ROCm SDK
  の cmake ファイルを要求する**。
- 実測：libtch は **`find_package(Torch)` なしで**ビルド・リンクできる（スクラッチパッドの
  `manual-link/CMakeLists.txt`、28 秒）：インクルード `<dir>/include` と
  `<dir>/include/torch/csrc/api/include`、`-D_GLIBCXX_USE_CXX11_ABI=1`、リンク
  `libtorch.so libtorch_cpu.so libc10.so`、`BUILD_RPATH <dir>/lib`。できた .so の `NEEDED`
  は `libtorch_cpu.so` と `libc10.so` だけ：リンカの `--as-needed` が傘の `libtorch.so` を
  落とした。GPU ビルドではこれが重要：バックエンドは `libtorch_cuda.so` / `libtorch_hip.so`
  にあり、`libtorch.so` 経由でしか引き込まれないので、傘は `-Wl,--no-as-needed` で
  リンクしなければならない（TorchConfig.cmake は `find_package` 利用者に対してまさに
  それをしている）。

#### ビルドとリンク

- **ディレクトリ構成。** 変種ごとに libtorch を CPU 版の隣に置く：`libtorch/`（CPU、
  今のまま）、`libtorch-rocm/`、`libtorch-cuda/`（展開したアーカイブ。`libtorch/` と同様に
  git-ignore）。libtch のビルドディレクトリも変種ごと：`build/libtch`（CPU）、
  `build/libtch-rocm`、`build/libtch-cuda`。ほかは何も複製しない：`libtch.so` のエクスポート
  シンボルはどの変種でも同じで、Pascal ユニットは一切変わらない。
- **`csrc/libtch/CMakeLists.txt` に手動モードを追加**（フォークの変更。ファイル先頭の
  コメントに記す）：

  ```cmake
  option(TCH_LIBTORCH_DIR "libtorch root; when set, link it directly instead of find_package(Torch)" "")
  if(TCH_LIBTORCH_DIR)
    add_library(tch SHARED torch_api.cpp torch_api_generated.cpp)
    target_include_directories(tch PRIVATE ${TCH_LIBTORCH_DIR}/include
      ${TCH_LIBTORCH_DIR}/include/torch/csrc/api/include)
    target_compile_definitions(tch PRIVATE _GLIBCXX_USE_CXX11_ABI=1)
    target_link_libraries(tch -Wl,--no-as-needed ${TCH_LIBTORCH_DIR}/lib/libtorch.so
      -Wl,--as-needed ${TCH_LIBTORCH_DIR}/lib/libtorch_cpu.so ${TCH_LIBTORCH_DIR}/lib/libc10.so)
    set_target_properties(tch PROPERTIES BUILD_RPATH ${TCH_LIBTORCH_DIR}/lib)
  else()
    find_package(Torch REQUIRED)         # 今の経路、CPU アーカイブ
    ...
  endif()
  ```

  既定（`find_package`）は CPU アーカイブ用にそのまま残すので、HANDOFF の既存コマンドは
  動き続ける。GPU 変種は `cmake -S csrc/libtch -B build/libtch-rocm
  -DTCH_LIBTORCH_DIR=$PWD/libtorch-rocm -DCMAKE_BUILD_TYPE=Release` で、ビルド機に ROCm SDK
  は要らない。**(H31)** この手動リンクで動く GPU 版 libtch ができる：変種間のコンパイル時
  の差はヘッダのマクロだけ（`USE_ROCM`/`USE_CUDA` は `torch_api.cpp` には不要。
  `torch::cuda::*` と `at::globalContext()` は実行時に解決されるフックを通る）。ROCm
  アーカイブのヘッダが正しい ABI に define（例 `__HIP_PLATFORM_AMD__`）を要するなら、
  本節のテストプログラムが落ちるので、`if(TCH_LIBTORCH_DIR MATCHES rocm)` の下に追加する。
- **ランタイムライブラリ。** ROCm の `libtorch_hip.so` は `libamdhip64.so`、`libMIOpen.so`、
  `librocblas.so`、`libhipblaslt.so`、`librccl.so`、… を `NEEDED` する。**(H32)**
  `libtorch-cxx11-abi-shared-with-deps` の ROCm アーカイブ（実際の名前は
  `libtorch-shared-with-deps-2.13.0+rocm7.1.zip`。`cxx11-abi` の部分はないが cxx11 ABI）
  はそれらを `lib/` に同梱している
  （ROCm 版 *wheel* は同梱。`ls libtorch-rocm/lib | grep -iE 'hip|miopen|rocblas'` と
  `ldd libtorch-rocm/lib/libtorch_hip.so | grep 'not found'` で確認）。していなければ、
  ユーザーが対応バージョンの AMD ROCm ランタイムパッケージ（`rocm-hip-runtime`、
  `miopen-hip`、`rocblas`、`hipblaslt`、`rccl`、`hipfft`、`hipsparse`、`rocsolver`、
  `hiprand`/`rocrand`）を入れる — アーカイブの ROCm バージョンは名前（`+rocmX.Y`）にあり、
  設計のほかの部分は何も変わらない。どちらにせよカーネルドライバは既にある。
  **(H32) 解決**（ローカルセッション5、`2.13.0+rocm7.1`）：`ldd` で not found なし。
  `libamdhip64`、`libMIOpen`、`librocblas`、`libhipblaslt`、`librccl`、`libhsa-runtime64` が
  `lib/` に同梱。全体の `LD_LIBRARY_PATH` をここに向けないこと（システムのツールが同梱の
  `libtinfo.so.6` を読む）。
  ローカルセッション8で **修正**：zip にはシンボリックリンクがなく、何かを読み込む前に
  8つ足す必要がある（「結果」参照）。
- **Pascal のリンク行は不変**：`external 'tch'`、`-Fl<build dir> -k-rpath=$PWD/<build dir>`；
  `libtch.so` 自身の RUNPATH（cmake が設定）が変種の `lib/` の `libtorch*.so` を見つける。
  変種の切り替え = 別の `-Fl`/`-k-rpath` でテストを再コンパイル、または CPU リンクの
  バイナリの前に `LD_LIBRARY_PATH=build/libtch-rocm`（同じ ABI、同じシンボル — 今
  `build/libtch-unpatched` を差し替えているのと同じやり方）。
- **デバイスの可視性。** iGPU（`gfx1036`）は対応ターゲットではなく `cuda:1` として
  現れてしまうので、GPU テストは必ず `HIP_VISIBLE_DEVICES=0`（CUDA：
  `CUDA_VISIBLE_DEVICES=0`）で走らせ、`CudaDeviceCount = 1` にして下の数値を決定的にする。
  **(H33)** libtorch 2.13 の ROCm アーカイブに `gfx1201` のコードオブジェクトが入っている：
  `strings -n 7 libtorch-rocm/lib/libtorch_hip.so | grep -oE 'gfx[0-9a-f]+' | sort -u` で
  手で確認できる（オフロードバンドルの id は平文）。`gfx1201` がなければこの GPU には
  新しいアーカイブが要る。`HSA_OVERRIDE_GFX_VERSION` の小細工はしない（ISA が違う）。
  **(H33) 解決**（ローカルセッション5）：`2.13.0+rocm7.1` のアーカイブに gfx1201 がある。
  gfx1200、gfx11xx、gfx1030、gfx9xx もあり、gfx1036 はない。
- **C ラッパーと Pascal 層：意味的な変更なし。** `device_of_int`、`at_device`、すべての
  `atc_*` は既に `torch_api.{h,cpp}`（tch-rs のもの）にある。追加するのは下の L2 宣言と
  L3 ラッパーだけ。

#### Pascal の API（`Tch.pas`、`TchSys.pas`、`TchJit.pas`）

既にあるもの：`TDevice`（4.3、`ToC` −1/≥0/−2/−3、`Cuda(N)`、`CudaIfAvailable`、`IsCuda`）、
`TTensor.Device`、生成された `to_device`、`TVarStore.SetDevice`（4.6.2）、store のデバイス
へのロード（4.6.3）、`TJitModule.ToDevice`（4.6.8）、`CudaIsAvailable`、`CudaDeviceCount`
（4.7）、L2 の `atc_cuda_device_count`、`atc_cuda_is_available`。

追加するもの。tch-rs の `Cuda`（`src/wrappers/device.rs`）に従い、`Tch.pas` に名前空間なしの
関数群として（既存の 2 つに合わせて接頭辞 `Cuda`）：

```pascal
// TchSys.pas (L2)、torch_api.h どおり
function  atc_cudnn_is_available: cint; cdecl; external LibTch;      // エラー時 -1
procedure atc_manual_seed(seed: QWord); cdecl; external LibTch;
procedure atc_manual_seed_all(seed: QWord); cdecl; external LibTch;
procedure atc_synchronize(device_index: Int64); cdecl; external LibTch;
function  atc_user_enabled_cudnn: cint; cdecl; external LibTch;      // エラー時 -1
procedure atc_set_user_enabled_cudnn(b: cint); cdecl; external LibTch;
procedure atc_set_benchmark_cudnn(b: cint); cdecl; external LibTch;
function  at_context_has_cuda: Boolean; cdecl; external LibTch;      // C bool = 1 バイト
function  at_context_has_cudart: Boolean; cdecl; external LibTch;    // ローカルセッション8で追加（H35）
function  at_context_has_hip: Boolean; cdecl; external LibTch;
function  at_context_has_cudnn: Boolean; cdecl; external LibTch;
function  at_context_version_cudart: Int64; cdecl; external LibTch;
function  at_context_version_cudnn: Int64; cdecl; external LibTch;
procedure atm_fuser_cuda_set_enabled(b: Boolean); cdecl; external LibTch;
function  atm_fuser_cuda_is_enabled: Boolean; cdecl; external LibTch;

// Tch.pas (L3)、4.7 のブロックはこうなる：
function  CudaIsAvailable: Boolean; function CudaDeviceCount: Integer;   // 既存
function  CudnnIsAvailable: Boolean;                 // atc_cudnn_is_available > 0（ROCm では False：H34 不成立）
procedure CudaManualSeed(Seed: QWord);               // 現在のデバイス
procedure CudaManualSeedAll(Seed: QWord);            // 全デバイス
procedure CudaSynchronize(DeviceIndex: Int64 = -1); // -1 = 現在のデバイス、torch::cuda::synchronize どおり
function  CudnnUserEnabled: Boolean; procedure SetCudnnUserEnabled(B: Boolean);
procedure SetCudnnBenchmark(B: Boolean);
type TGpuBackend = (gbNone, gbCuda, gbRocm);
function  GpuBackend: TGpuBackend;                   // 下記
function  GpuRuntimeVersion: Int64;                  // at_context_version_cudart（ROCm では HIP ランタイム）
function  CudnnVersion: Int64;                       // at_context_version_cudnn
```

- L3 の各関数は C 呼び出しのあと `TchCheck` を呼ぶ（`atc_*` のゲッターは `PROTECT` 内で
  −1 を返し、`TchCheck` が `ETorchNativeError` にする）。CPU ビルドでは（ローカル
  セッション8で *実測*。設計ではもっと多くが例外になると見ていた）例外になるのは
  `CudaSynchronize`（"No CUDA GPUs are available"）、`GpuRuntimeVersion`、`CudnnVersion`
  だけで、ほかは CPU ビルドの値を返す（`CudaIsAvailable` False、`CudaDeviceCount` 0、
  `GpuBackend = gbNone`、`CudnnIsAvailable` False、`CudnnUserEnabled` True、シードと cuDNN
  のスイッチは受け付ける）。`tests/api` がちょうどこれを確認する。GPU テストは今も最初に
  `CudaIsAvailable` を確かめる。
- **`GpuBackend`**（H35 の実測後の実装）：`at_context_has_hip` のとき、または
  `at_context_has_cuda` かつ `at_context_has_cudart` でないとき `gbRocm`。CUDA と CUDART が
  報告されれば `gbCuda`、それ以外 `gbNone`。**(H35)** は「ROCm 版 libtorch で
  `at_context_has_hip` は True」だったが、*実測* では False で、`has_cuda` は True、
  `has_cudart` は False。設計どおりの「has_hip なら gbRocm」では CUDA と報告してしまう。
  規則の CUDA 側はここでは測れない。`ManualSeed`（4.7、`at_manual_seed` = `torch::manual_seed`）
  は libtorch 内で既に全 CUDA デバイスにもシードを入れる；`CudaManualSeedAll` は tch-rs
  との対応のために残す。
- `TDevice`：`CudaIfAvailable(AIndex)` のオーバーロードは追加しない（tch-rs にも
  `cuda_if_available()` しかない）。テスト出力用に `function TDevice.ToString: String`
  （`'cpu'`、`'cuda:0'`、`'mps'`、`'vulkan'`）を追加。tch-rs にはないが費用はゼロ。
- **`TchJit`**：4.6.8 のプロファイリング/フューザーのスイッチの隣に `JitFuserCudaEnabled:
  Boolean` / `SetJitFuserCudaEnabled`；ユニットコメントの「未宣言」リストは空になる。設計では
  CPU ビルドでただのフラグとしていたが、*実測* では libtorch 2.13 のどのビルドでも有効化が
  例外になる（nvfuser は削除済み）。「結果」参照。
- **モック**（`tests/mock/mock_tch.c`）。CPU ビルドの実測の振る舞いに合わせて実装した：
  `atc_cudnn_is_available` → 0、シードと cuDNN のスイッチは何もしない、
  `atc_user_enabled_cudnn` → 1、`at_context_has_*`（`has_cudart` を含む）→ 0。
  `atc_synchronize` と `at_context_version_*` はエラーを設定する。
  `atm_fuser_cuda_set_enabled(true)` はエラーを設定し、`(false)` はフラグを下ろす。
  `mock_test.pas` は `GpuBackend = gbNone`、`CudaIsAvailable` と `CudnnIsAvailable` が
  False、`CudnnUserEnabled` が True、3つが例外になることを確認する。`jit_mock_test.pas` は
  フューザーフラグ（False は読み戻せ、True は例外）を確認する。

#### GPU 上の H13 と H30

- **H13（実デバイスへの移動）。** 4.6.7 の手で設定した重みで `TLinear(VS.Root / 'l', 2, 1)`
  を作ったあと `VS.SetDevice(TDevice.Cuda(0))`：その後 `VS.Device.IsCuda`、
  `L.Weight.Device.ToC = 0`、`VS.Variables` の全要素が `cuda:0` 上、移動の**あとに**作った
  SGD が `w` を CPU と同じ `[0.9, 0.8]` に更新する（`to_device(Cpu)` で読み戻す）。次に
  `SetDevice(Cpu)` で値を保ったまま戻り、`TchLiveHandles` は不変（set_data はストレージを
  差し替えるだけで新しいハンドルは作らない）。移動の*前に*作ったオプティマイザはテストに
  **含めない**：tch-rs が非対応と明記し、4.6.2 もそうしている。
- **H30（cuDNN/MIOpen の RNN 重み平坦化）。** tch-rs の `rnn.rs`（**H36 解決**：取りまとめ側のセッションが
  tch-rs 4227b89b `src/nn/rnn.rs` の 154〜166 行と 239〜251 行で確認。tch-rs はバイアスなしでも
  `4` を渡すので、下の `2` は PyTorch に合わせた明記済みの逸脱）：重みを作ったあと `if vs.device().is_cuda() &&
  Cuda::cudnn_is_available() { Tensor::internal_cudnn_rnn_flatten_weight(&flat_weights, 4,
  input_dim, mode, hidden_dim, proj_size = 0, num_layers, batch_first, bidirectional) }`、
  `mode` 2 = LSTM、3 = GRU（cuDNN `cudnnRNNMode_t`）、`4` = バイアスありのときの層×方向あたり
  の重み数。`TRNN` の protected コンストラクタにまさにその条件を入れ、生成された class
  function `TTensor._cudnn_rnn_flatten_weight(FFlatWeights, WeightStride0, InputSize, Mode,
  HiddenSize, 0, NumLayers, BatchFirst, Bidirectional)` を `WeightStride0 = 4`（`HasBiases`
  のとき、それ以外 `2`）で呼び、結果は捨て、`try ... except on ETorchNativeError do ; end`
  で囲む — 平坦化は性能のヒントであり、ROCm では拒否されうる（`_cudnn_rnn_flatten_weight`
  は cuDNN ディスパッチの op で、MIOpen には独自の `miopen_rnn` がある）。H30 の計測では
  gfx1201 でどちらが起きたかと、4.6.10 の GRU/LSTM の数値（`0.380797`、`0.1817`）が GPU
  でもどちらにせよ再現することを記録する。

#### GPU テスト：`tests/gpu/gpu_test.pas`（+ `run.sh`）

`tests/nn` と同じ作り方だが `build/libtch-rocm`（または `-cuda`）にリンクする（`run.sh` は
変種を `$1` で受け、既定 `rocm`、`HIP_VISIBLE_DEVICES=0` / `CUDA_VISIBLE_DEVICES=0` を設定）。
最初の文：`if not CudaIsAvailable then begin WriteLn('SKIP: no GPU in this libtorch');
Halt(0); end;` — 同じプログラムが `build/libtch`（CPU）の下では 0 で終了するので、回帰
テストの一覧に無条件で入れられる。数値は以前のグループの CPU の数値なので手で確認できる：

1. 能力の印字（検査せず HANDOFF に記録）：`GpuBackend`、`CudaDeviceCount`（可視性変数ありで
   1 のはず）、`CudnnIsAvailable`、`GpuRuntimeVersion`、`CudnnVersion`、
   `at_context_has_cuda`/`has_hip`。ローカルセッション8で項目 1b として追加し、検査する：`CudaDeviceCount = 1`
   （H33）、コマンドラインで指定した変種について `GpuBackend = gbRocm` と
   `CudnnIsAvailable` が False（H35、H34）、または `gbCuda`。
2. `T := TTensor.FromArray([1.0, 2.0, 3.0]).to_device(Cuda(0), kFloat)`：`T.Device.ToC = 0`、
   `T.Device.IsCuda`；`(T * 2 + 1).to_device(Cpu)` → `3 5 7`；`T.sum.to_device(Cpu)` → `6`；
   CUDA テンソルのまま `T.sum.DoubleValue([])` は例外になると見ていたが、*実測* では 6 を
   返す（libtorch がスカラーをホストへコピーする）。テストはそれを確認する。
3. `[64, 64]` の ones の `matmul` のあと `CudaSynchronize` → `to_device(Cpu)` が全部 `64`；
   `CudaManualSeedAll(7); A := randn([4], Cuda(0)); CudaManualSeedAll(7); B := randn([4],
   Cuda(0))` → `A.equal(B)` が True（同シードの再現性。値は手計算しない）。
4. GPU での autograd：`cuda:0` 上の `x := [3.0]` に `requires_grad_`；`(x * x).sum.Backward`；
   `x.grad.to_device(Cpu)` → `6`。
5. 上記の H13（`TLinear`、`SetDevice`、SGD → `[0.9, 0.8]`、CPU へ戻す）。
6. `Cuda(0)` で作った store への 4.6.7 の `.ot` ファイルの `TVarStore.Load`：変数は `cuda:0`
   に到着（`device_id = 0` の `at_load_callback_with_device`）、値は CPU ロードと等しい。
   実装では CPU の store が書いた1変数のファイルを使う（入れ子の名前は GPU では試して
   いない）。
7. JIT：`TJitModule.Create('tests/jit/models/foo1.pt')`、`ToDevice(Cuda(0), kFloat)`、入力を
   `cuda:0` に移して forward → 4.6.8 のグループ 1 と同じ結果を `to_device(Cpu)` で読み戻す。
   `SetJitFuserCudaEnabled(True)` で設定して True を読み戻す予定だったが、*実測* では
   libtorch 2.13 のどのビルドでも例外になる（nvfuser は削除済み）ので、テストは例外を
   確認する。実装では `foo1.pt`（0 次元 Int64）の代わりに `foo.pt`（float 入力2つ）を
   使い、CPU の結果と比べる。
8. H30：`Cuda(0)` 上の VS で `TGRU(…, 1, 1)` と `TLSTM(…, 1, 1)` を 4.6.10 の手計算の
   重みで → `0.380797` / `0.380797, 0.181700` を CPU で読み戻す。平坦化の条件を印字する
   （ROCm では False）。GPU での `TConv2D` グループ 8 の数値（MIOpen の conv 経路）。
   訓練モードの `TBatchNorm` は同じ入力で CPU と比べる（出力と `running_var` が 1e-5 以内）。
9. デバイス混在のエラー：`TTensor.FromArray([1.0]) + T`（CPU + CUDA）はメッセージに
   "Expected all tensors to be on the same device" を含む `ETorchNativeError`；プロセスは
   続行する。
10. 最後に `TchLiveHandles = 0`。

CPU のみでの実行の期待結果：`SKIP` の 1 行だけ。`tests/mock` は影響なし（GPU テストは
モックにリンクしない）。

#### 結果（ローカルセッション8、2026-10-12、RX 9070、`2.13.0+rocm7.1`）

上のとおり実装。`tests/gpu/run.sh rocm` は全項目を通り、`run.sh cpu` は `SKIP` の1行
だけを出す。仮説と設計に対する実測：

- **(H31) 成立。** 手動リンクの libtch は追加の define なしで `libtorch-rocm/` に対して
  ビルドでき（警告は CPU ビルドと同じく libtorch ヘッダ由来の `-Wc++20-extensions` 4件）、
  動作する。
- **(H32) 修正。** `ldd libtorch_hip.so` は問題なかったが、アーカイブ（zip）には
  シンボリックリンクがない：7つのライブラリはバージョンなしのファイル名でしか存在せず、
  SONAME と依存側はバージョン付きの名前を使う。また `libtorch_rocshmem.so` の初期化
  処理はバージョンなしの `libnuma.so` を `dlopen` し、見つからないとプロセスを終了
  させる。展開後の対処（git 管理外のディレクトリ、元に戻せる）：
  `cd libtorch-rocm/lib && for f in libamd_comgr.so libamdhip64.so
  libhipblas.so libhipsparse.so libhsa-runtime64.so librocblas.so
  libroctx64.so; do ln -s $f $(readelf -d $f | sed -n
  's/.*SONAME.*\[\(.*\)\]/\1/p'); done && ln -s libnuma.so.1 libnuma.so`。
  それ以外の `dlopen`（`libibverbs.so`、`libmlx5.so`、`libbnxt_re.so`、
  `libionic.so`、RDMA 用）は失敗しても害はないが、起動時に stderr へ
  `(null): No such file or directory` を4回出す。
- **(H33)** 実行時にも確認：`HIP_VISIBLE_DEVICES=0` で `CudaDeviceCount = 1`、使った
  カーネルはすべて gfx1201 で動く。
- **(H34) 不成立。** ROCm では `CudnnIsAvailable` も `at_context_has_cudnn` も False。
  これらのフック経由では MIOpen は cuDNN の代わりにならない。`CudnnVersion` は
  "Cannot query CuDNN version if ATen_cuda is not built with CuDNN" を出す。よって
  `TRNN` の平坦化の条件は ROCm では False で、呼び出しは行われない（H30：拒否される
  ものがない）。GRU `0.380797`、LSTM `0.380797 / 0.181700` は GPU で再現する。
- **(H35) 判明、設計を変更。** ROCm では `at_context_has_hip` は **False**、
  `at_context_has_cuda` は True なので、「has_hip なら ROCm」では CUDA と報告してしまう。
  そこでは `at_context_has_cudart` は False で、`at_context_version_cudart` は
  "Cannot query CUDART version because CUDART is not available" を出す。したがって
  `GpuBackend` は、HIP が報告されるか CUDART なしで CUDA が報告されるとき `gbRocm`、
  CUDART ありの CUDA で `gbCuda`（L2 に `at_context_has_cudart` を追加）。CUDA 側は
  ここでは測れない。`GpuRuntimeVersion` は ROCm と CPU のビルドでは例外になる。
- **nvfuser。** libtorch 2.13 では CPU を含むどのビルドでも
  `atm_fuser_cuda_set_enabled(true)` が例外になり（"nvfuser support in torchscript is
  removed and cannot be enabled!"）、両アクセサとも非推奨の警告を出す。
  `SetJitFuserCudaEnabled` は互換のため残す：False は何もせず、True は例外。CPU の jit
  テストと GPU の項目 7 がちょうどそれを確認する。
- **CMake。** `option()` は真偽値しか取らないので、`TCH_LIBTORCH_DIR` は `CACHE PATH`
  変数にした。既定の経路は不変（再構成後も CPU の `libtch.so` はビット単位で同一）。
- 項目 2：GPU 上のスカラーへの `DoubleValue` は値（6）を返し、例外にはならない
  （libtorch がホストへコピーする）。GPU 上の H13：新しいハンドルはできず、SGD で
  `[0.9, 0.8]`、CPU へ戻しても値はそのまま。訓練モードの BatchNorm2d は CPU との差が
  2.4e-7。CPU 向けにリンクした `tests/nn` と `tests/jit` は
  `LD_LIBRARY_PATH=build/libtch-rocm` でも通る。`tests/api` はそこでは CPU ビルド用の
  3つの確認が当然ながら失敗する。
- HIP の起動にはプロセスごとにシステム時間で約4秒かかる。

## 5. コード生成（決定）

クラウドセッション3で実装済み。以下はコード（`gen/gen.ml`、`gen/tchgen.pas`）が
実際にしていることで、libtorch 2.13.0 の `Declarations.yaml`（2,657 op）で実測
しています。

- gen.ml（OCaml）はすでに `Declarations-v2.13.0.yaml` を解析しており、
  引数の本当の種類を知っています。フォークでは出力を1つ足します。一覧ファイル
  `gen/ops.tsv` で、`gen.exe <Declarations.yaml> <csrc/libtch のディレクトリ>
  <ops.tsv>` として実行したときに書かれます（このモードでは Rust のファイルは
  書かない。引数なしなら上流と同じ振る舞いで、バイト一致の確認用）。1行に1つの op、
  TAB 区切り、`#` の行はコメントです。

  ```
  name  receiver  result  arg:Type[=default]...  [->ret,ret,...]
  ```

  | 列 | 値 |
  |---|---|
  | name | 公開名。C の関数は `atg_<name>` |
  | receiver | `self`、`input`（Pascal のレシーバーになる Tensor 引数。tch-rs のルール）、または `-`（静的なクラス関数） |
  | result | `nothing`、`fixed<N>`（N = 1..7）、`dynamic`、`bool`、`int64`、`double` |
  | args | C の順番の全引数（レシーバーを含む）。`Type` は gen.ml のコンストラクタ名（`Tensor`、`TensorOption`、`Int64Option`、`IntList`、…、`LayoutOption`）。`=default` は YAML にデフォルトがあるときだけ |
  | `->` | N ≥ 2 の `fixed<N>` だけ。`returns[].name` 由来の N 個の結果名（YAML にないときは `result0..`） |

  デフォルト値の文字列は正規化してあります（gen.ml の `default_text`）。yaml
  ライブラリが素のスカラーに型を付ける（`1` が `Float 1.` になる）ためです：
  `true`/`false`、整数は小数点なし（`-1`、`0`）、それ以外の数は `%.16g`
  （`1e-05`）、文字列は C++ リテラルの引用符も含めてそのまま（`"constant"`、
  `::std::nullopt`、`at::Reduction::Mean`、`{}`）。名前に `:`、`=`、TAB は含まれず、
  デフォルト値に TAB と改行は含まれません（検査済み）。例：

  ```
  add	self	fixed1	self:Tensor	other:Tensor
  max_dim	self	fixed2	self:Tensor	dim:Int64	keepdim:Bool=false	->values,indices
  conv2d	input	fixed1	input:Tensor	weight:Tensor	bias:TensorOption={}	stride:IntList=1	...	groups:Int64=1
  zeros	-	fixed1	size:IntList	options:TensorOptions={}
  split	self	dynamic	self:Tensor	split_size:Int64	dim:Int64=0
  sort_values	self	fixed2	values:Tensor	indices:Tensor	self:Tensor	dim:Int64=-1	descending:Bool=false	->values,indices
  ```

- Pascal の生成器 `gen/tchgen.pas`（FPC のプログラム。`fpc gen/tchgen.pas` か
  `instantfpc`）は `gen/ops.tsv` と `src/Tch.pas` を読み、`src/TchSysGenerated.pas`、
  `src/TchTensorGenerated_intf.inc`、`src/TchTensorGenerated_impl.inc` を書きます。
  Pascal 固有の方針はすべてここが受け持ちます（4.3、4.4）：引数の種類ごとの
  Pascal の型、op 名と引数名の予約語の `&` エスケープ（FPC の予約語と修飾子の表。
  `result` → `result_`。`self` は常にレシーバーだけ）、デフォルト引数の範囲、
  out 引数の有無、nil ハンドルのチェック、Scalar とテンソルリストの一時変数。
  `Tch.pas` の `TTensor = record` 宣言を走査して手書きのメンバー名を集め、次の場合は
  エラーで止まります：op 名がメンバー名と同じ（大文字小文字を無視）、生成する
  ローカル変数（`<引数>__`、`Outs__`、`P__`、`R__`）がメンバー名と同じ、引数名が
  `system`/`tch*`/`ttensor`/`self`、結果名と引数名が一部だけ重なる、変換できない
  デフォルト値、未知の引数の種類。黙って飛ばすことはしません。Python/Node は
  使いません（CLAUDE.md）。
- 再生成（libtorch を上げるときだけ。OCaml はメンテナーの道具）：

  ```
  eval $(opam env --switch=tch-fpc)
  (cd gen && dune build ./gen.exe)
  gen/_build/default/gen.exe path/to/Declarations-v2.XX.yaml csrc/libtch gen/ops.tsv
  fpc -FUbuild/gen -obuild/gen/tchgen gen/tchgen.pas && build/gen/tchgen gen/ops.tsv src
  ```

  クラウドセッションでは opam の `yaml` パッケージが入らなかった（プロキシ）ので、
  同じ gen.ml を、このファイルのブロック構文だけを ocaml-yaml と同じスカラーの
  型付けで読む 150 行の代替 `Yaml` モジュールと組み合わせて動かしました。できた
  `torch_api_generated.{h,cpp}` はコミット済みのものとバイト一致。コミットした
  `ops.tsv` はその実行の出力です。ローカルでは本物のライブラリで一度再生成して
  ください（一致するはず）。
- 生成したファイル（`ops.tsv`、`torch_api_generated.*`、`TchSysGenerated.pas`、
  `.inc`）はコミットするので、OCaml が要るのは libtorch を上げるときだけで、
  tch-fpc のビルドには不要です。2,657 op 入りの `Tch.pas` は 2.7 秒でコンパイル
  できます（48,691 行）。
- `tests/mock`（クラウドセッション3）：C で書いたモックの `libtch.so`（すべての
  `atg_*` を `gen_stubs.sh` でスタブ化して「mock: not implemented」を返し、十数個は
  double 配列の小さなテンソルで実装）と `mock_test.pas`。libtorch なしで生成層を
  動かします：結果1つ、out 引数、結果が入力そのもの、可変個、スカラーの結果、
  Scalar の一時ハンドルの解放、テンソルのリスト（nil 要素は Pascal で、空リストは
  C で拒否）、`IntListOption` の nil と空の区別、String + `DoubleOption`、
  デフォルト引数、エラーの分割、リークのカウンタ。45 項目、`tests/mock/run.sh`。
  配管のテストであって、数値のテストではありません。
- 不採用：`torch_api_generated.h` を直接解析する方法。2 章で挙げた型の区別が
  失われるため。当面は不採用：Pascal で YAML パーサーを書く方法。可能ではあるが、
  gen.ml に積み重なった特例処理を二重に持つことになるため。

## 6. 最初のマイルストーンの範囲

CPU のみ、Linux x86-64、libtorch 2.13.0：
Pascal の配列からテンソルを作る、データを読み戻す、表示する、算術演算子、
生成された op をいくつか、エラー → `ETorchError`、一時値を 10^6 回作るループで
リークしないこと、FPU マスクの確認。その後、自動微分（`at_backward`、
`requires_grad_`）、オプティマイザ、VarStore/nn、JIT モジュール、CUDA の順に進めます。

**状況（ローカルセッション2、2026-10-10）：マイルストーン1完了。** 手書き API は
4.1/4.3/4.7 の草案どおり `src/Tch.pas` に実装（`FromInt32Array`、`CopyData`、
`ZeroGrad`、`Backward(KeepGraph, CreateGraph)`、4.4 のファクトリのオーバーロードを含む）。
テスト：`tests/generated`（本物の libtorch での生成 op）、`tests/api`（手書き API、
要素サイズ）、それに既存の `tests/ownership`、`tests/fpu`、`tests/abi`、`tests/mock`、
`tests/compiler`。自動微分の基本（`requires_grad_`、`Backward`、`grad`、`NoGradGuard`）は
入った。次はオプティマイザ、VarStore/nn（4.6）、JIT、CUDA の順。

**マイルストーン2（クラウドセッション4、2026-10-10 で設計）：** JIT を除く 4.6 の
すべて — `TInit`、`TVarStore`/`TVarPath`、save/load、`TOptimizer`、`TLinear`、
`TConv2D`、`TBatchNorm`、`TLayerNorm`、`TEmbedding`、`TFuncModule`、`TSequential` —
と 4.6.7 の受け入れテスト。実装の順序と新しい仮説 H13〜H18 は HANDOFF_jp.md に
あります。

**状況（ローカルセッション3、2026-10-10）：マイルストーン2完了。** `src/TchNN.pas` が
JIT を除く 4.6 を実装。`tests/nn/nn_test.pas`（本物の libtorch）は 4.6.7 の数値すべてで
通り、H13〜H18 は解決（結果は上の各仮説の横）。配線は `tests/mock/nn_mock_test.pas` が
確認する。次は JIT（`TchJit`）、その後 CUDA。

**マイルストーン3（クラウドセッション5、2026-10-10 で設計）：JIT。** 4.6.8 のとおりの
`src/TchJit.pas` — タグ 0〜13 の `TIValue`、`TJitModule`、`TTrainableJitModule`、トレース、
3関数のフォーク追加による TorchScript のソースからのスクリプト化モジュール、
プロファイリング／fuser のスイッチ — と、`tests/jit/models/` に取り込む tch-rs の
`tests/foo*.pt`、`tests/jit/jit_test.pas`、モックのスタブ。TorchScript のオブジェクト
（タグ 14）と `atm_fuser_cuda_*` は先送り。同じローカルセッションで 4.3 の `FromArray` の
改訂と 4.6.7 の積み残しも適用する。順序と仮説 H19〜H25 は HANDOFF_jp.md にあります。

**状況（ローカルセッション4、2026-10-11）：マイルストーン3完了。** `src/TchJit.pas` が
4.6.8 を実装し、フォーク追加は `csrc/libtch` に。`tests/jit/jit_test.pas` は項目 1〜13 を
通り、H19〜H25 は成立（結果は 4.6.8 の末尾）。配線は `tests/mock/jit_mock_test.pas` が
確認する。`FromArray` の改訂（4.3）と 4.6.7 の積み残しも反映済み。残り：TorchScript の
オブジェクト（タグ 14）、マイルストーン3のレイヤー（4.6.5 の先送りリスト）、CUDA/ROCm。（3つとも
その後、下のローカルセッション6・7・8で実装済み。）

**TorchScript のオブジェクト（設計セッション6、2026-10-11 で設計。ローカルセッション6、2026-10-12 で実装）：** 4.6.9 —
`ivObject = 14`、`TIValue` 内の参照カウント付きハンドル `IJitObject`（`MethodIV`、
`GetAttr`）、`TJitModule.CreateClass`、`JitLiveObjects`、L2 の external 4つ、フォークへの
パッチなし。取り込み済みの `foo6.pt`/`foo7.pt` に対するテスト `jit6`/`jit_double_free` を
`tests/jit/jit_test.pas` のグループ 14 として、加えてモックの `TestObjects`。大半は
libtorch 2.13.0 に対して実測済み。H26〜H28 は成立（結果は 4.6.9）。その後も
残るもの：マイルストーン3のレイヤー（その後ローカルセッション7で実装）と CUDA/ROCm。

**マイルストーン3のレイヤー（設計セッション7、2026-10-11 で設計。ローカルセッション7、
2026-10-12 で実装）：** 4.6.10 — `TConvND` と `TConv1D/2D/3D`（`TConv2D` は基底を付け替え、
API は不変）、転置畳み込みの一族、`TGroupNorm`、`TRNN`/`TLSTM`/`TGRU`、`TIdentity`。
`tests/nn/nn_test.pas` のグループ 11 が実測済みの数値をすべて再現する。H29（tch-rs との
`.ot` の相互運用）は Rust ツールチェーンが要るため未解決のまま。

**CUDA/ROCm（設計セッション8、2026-10-11 で設計。ローカルセッション8、2026-10-12 で実装し RX 9070 で実行。結果は 4.8 の末尾）：** 4.8 — 変種ごとに libtorch ディレクトリ
1つと `build/libtch-<変種>` 1つ、フォークの CMakeLists に `TCH_LIBTORCH_DIR` の手動リンク
モード（CPU アーカイブに対してビルドできることを実測。ROCm SDK の cmake ファイルを不要に
する）、C と ABI の変更なし（HIP は CUDA を装う。ローカルのヘッダで確認）、残っていた
`atc_*` / `at_context_*` / `atm_fuser_cuda_*` の外部宣言とそのラッパー
`Cuda*`/`Cudnn*`/`GpuBackend`、`TRNN` の cuDNN RNN 平坦化呼び出し、CPU ビルドでは `SKIP` を
出して 0 で終了する `tests/gpu/gpu_test.pas`。RX 9070 での実測：H31 成立、H32 修正（展開後に
シンボリックリンク8つ）、H33 確認、H34 不成立、H35 判明（判定規則を変更）、H36 解決、H30 は
ROCm では対象外。CUDA の経路は未実測。これで「引き継ぎ（ローカルセッション4の終了時点）」
の設計項目はすべて実装済み。

## 7. LLM 向けの知識パッケージ（決定、設計セッション9）

ユーザーとそのコーディングエージェント（Claude Code、Hermes Agent、ほか）が正しい
tch-fpc のコードを書けるように、このリポジトリに同梱するスキル。プロジェクトの検索用・
few-shot 用の資料であり、8 章でローカルの Qwen が読むものでもある。手本は
`tankoha/polyglot-scripting` の `pascal-dialects` プラグイン（知識は `skills/`、例と
落とし穴はスクリプトで検証）。以下はまだ何も実装していない。実行して確かめる必要がある
記述には **(H37)**〜**(H39)** を付けた。

### 7.1 置き場所と形式

```
.claude-plugin/marketplace.json     リポジトリのルート。プラグイン1つ、"source": "./plugin"
plugin/
  .claude-plugin/plugin.json        name は tch-fpc、license は "MIT OR Apache-2.0"
  skills/tch-fpc/
    SKILL.md                        エージェントが必ず読むのはこれだけ
    reference/                      1ファイル1話題。必要なときに読む
      naming.md  ownership.md  autograd.md  nn.md  jit.md
      devices.md  build.md  errors.md
    examples/NN_name.pas + NN_name.expected
    pitfalls/pNN_name.pas           コンパイルが失敗すること（{ expect-error: ... }）
    traps/tNN_name.pas + tNN_name.expected   コンパイルは通る。誤りと正解を示す
    scripts/build-example.sh        ビルド行を1つにまとめ、引数化したもの
tests/skill/check-examples.sh       検証（7.4）
tests/skill/check-index.sh          SKILL.md の表・ドキュメント索引とファイルの照合
```

- **スキルは1つ。分けない。** API は1つのライブラリで、ユニットごとに分けると
  エージェントがどのスキルを読むか推測することになる。段階的な開示はスキルの中で
  行う。`SKILL.md` には、誤りの大半を防ぐ規則と、表を3つ（例、落とし穴と罠、
  ドキュメント索引）。`reference/` と例のファイルは1つずつ読む。
- **分量の上限（64k コンテキストのモデル向け）：** `SKILL.md` は 160 行以内、
  `reference/*.md` はそれぞれ 120 行以内、例はそれぞれ 80 行以内で話題は1つ。
  行数の上限は `check-index.sh` が検査する。トークン数では測っていない。上限は出発点で、
  H39 の後に見直す。
- **リポジトリのルートではなく、プラグイン用のサブディレクトリに置く。**
  `"source": "./plugin"` にすると、生成された 53,000 行とドキュメントがプラグインの
  キャッシュに入らない。代わりに、導入されたプラグインからは `docs/` も `src/` も
  見えない。そこでドキュメント索引は、参照先を2通りで書く：チェックアウト内のパス
  （`docs/DESIGN.md` と見出しの文言）と、リリースタグに固定した URL。tch-fpc を使う
  人は、いずれにせよチェックアウトを持っている（ユニットと C ラッパーはそこから
  ビルドする）。
- **読み込み側は2つ、ツリーは1つ。** Claude Code：`/plugin install tch-fpc
  --marketplace tankoha/tch-fpc` が `plugin/skills/` を読む。Hermes：
  `skills.external_dirs` に `<チェックアウト>/plugin/skills` を足す。`SKILL.md` の
  フロントマターには `pascal-dialects` と同じく `name`、`description`、`version`、
  `metadata.hermes`（tags、category）を書く。スキル内のファイルの読み方は両方の書き方で
  示す（スキルのディレクトリからの相対パスで Read。
  `skill_view(name="tch-fpc", file_path=...)`）。**(H37)** 両方の読み込み側が、この
  ツリーをこの配置のまま受け付ける。配置は動いているものから写したが、このリポジトリ
  では実行していない。
- **最初の版にはフックを入れない。** `pascal-dialects` は読ませる強制をし、書き込みの
  たびにコンパイルする。ここではコンパイルにビルド済みの `libtch` とそのパスが要り、
  フックからは分からない。代わりにスキルはエージェントにコマンドを1つ渡す：
  `scripts/build-example.sh <file.pas> [<libtch のビルドディレクトリ>]`
  （`TCH_FPC_ROOT`。既定はスクリプトが置かれているチェックアウト）。報告する前に
  コンパイルして実行するよう指示する。`check-examples.sh` が呼ぶのも同じスクリプト
  なので、文書のビルド行と、検証されるビルド行がずれることはない。方言の規則は
  `pascal-dialects` に残す。スキルには、ユーザーコードは `{$mode objfpc}{$H+}` だと
  書き、そちらを指す。
- **言語。** 英語のみ。`_jp` の規則の例外とする。`SKILL.md` を2つ置くと、同じ条件で
  起動するスキルが2つになる。`README.md` / `README_jp.md` に導入の短い節を足す。
- **ライセンス。** すべてのファイルがリポジトリと同じ `MIT OR Apache-2.0`。例はこの
  リポジトリのために書く。tch-rs の `examples/` から移したものは、元のファイル名を
  先頭のコメントとコミットメッセージに書く。JIT の例は `tests/jit/models/foo*.pt` を
  パスで読む（tch-rs のライセンスファイルはすでに隣にある）。モデルファイルは
  プラグインに写さない。モデルが要る例はその旨を書き、チェックアウトなしで導入された
  プラグインでは飛ばす。
- **バージョン。** `plugin.json` と `SKILL.md` のフロントマターに、対象の tch-fpc の
  リリースを書く。`SKILL.md` には libtorch のバージョン（2.13.0）と FPC 3.2.2 を書く。

### 7.2 `SKILL.md` の中身

1. *使う場面*と、対象でないもの（PyTorch の入門ではない。方言の規則でもない）。
2. *規則* — 番号付き。それぞれ1行と、2行のコードの対：
   - ユニットとモード：`uses Tch, TchNN, TchJit`、`{$mode objfpc}{$H+}`、ビルド行。
     グローバルな `LD_LIBRARY_PATH` は使わない（ビルドごとの rpath）。
   - 名前：生成された op は PyTorch の名前のままの snake_case（`t.max_pool2d`、
     `t.add_(u)`）、手書きの API は CamelCase。予約語には `&` を付ける（`t.&div(u)`、
     `t.&to(dev)`、`&out`、`&end`）。引数 `result` は `result_`。`self`/`input` の
     テンソルを持たない op は `TTensor.zeros(...)`。省略可能な引数は `NoInt64`、
     `NoDouble`、`NoIntList`、`IntList([...])`。
   - 所有権：`TTensor` は管理型のレコードで、`Free` しない。`B := A` は同じテンソルを
     共有する。`ShallowClone` は同じ記憶域への新しいハンドル、`Copy` は新しい記憶域。
     `IsNil` と `Defined` は別物。クラス（`TVarStore`、`TModule` の子孫、
     `TOptimizer`、`TJitModule`）は `try..finally` で手で解放し、ストアを最後にする。
     `TVarPath` をストアより長く生かさない。
   - データの出し入れ：配列リテラルの型は最初の要素で決まる（`[1.0, 2.0]` は Double で
     `kFloat`、`[1, 2]` は Int64）。`FromSingleArray`、`FromInt32Array`、`FromBytes`。
     `DoubleValue`、`ToSingleArray`、`CopyData`。
   - 演算子：`*` は要素ごと。行列積は `matmul`。スカラーとの多重定義は左右どちらも。
   - 自動微分：`set_requires_grad`、`Backward`、`grad`、`ZeroGrad`。
     `G := NoGradGuard;` はローカル変数に持つ。
   - `TchNN`：`VS := TVarStore.Create(Device)`、`VS.Root / 'name'`、レイヤーの
     コンストラクタはパスを取る、`Forward(X, Train)`、オプティマイザはクラス関数
     （`TOptimizer.Adam(VS, LR)`）、`BackwardStep`、`Save`/`Load`。FPC 3.2.2 に無名
     関数はないので、`TFuncModule` には名前のある関数かメソッドを渡す。
   - `TchJit`：`TJitModule.Create(FileName[, Device])`、`Forward`、`TIValue` を使う
     `ForwardIV`、`TTrainableJitModule`。
   - デバイス：`TDevice.CudaIfAvailable`。ROCm ビルドでは「Cuda」が AMD の GPU を指す。
     iGPU があるときは `HIP_VISIBLE_DEVICES=0`。ROCm では `CudnnIsAvailable` は False、
     `GpuRuntimeVersion` は例外。ROCm のアーカイブにはシンボリックリンクが8つ要る。
   - エラー：`ETorchError`、`ETorchNativeError`（`Message`、`Detail`）。libtorch は
     FPU 例外のマスクを必要とし、ユニットが起動時に行う。マスクを外さない。
3. *例*、*落とし穴*、*罠* — それぞれ表を1つ：ファイル、示す内容、落とし穴には
   コンパイラのメッセージ。
4. *どこを見るか* — ドキュメント索引（7.3）。
5. *報告の前に*：`build-example.sh` でコンパイルして実行し、出力を引用する。

`reference/*.md` には1行に収まらないものを置く：予約語の全一覧、レシーバの規則、
クラスの所有権の表、ストアの変数名の付け方、`TIValue` のタグ、ビルドの変種。DESIGN から
短く書き起こし、それぞれの末尾に、要約元の DESIGN の節を書く。規則を言い直すだけで、
理由までは写さない。

### 7.3 写さずに索引を置く

`SKILL.md` に「問い → 場所」の表を置く：話題、チェックアウト内のファイルと見出し、
固定 URL。予定している行：テンソルの所有権（4.1）、エラーと FPU マスク（4.2）、値型と
`FromArray`（4.3）、生成された op と名前（4.4）、nn の概観と 4.6.1〜4.6.10 のそれぞれ、
勾配モード（4.7）、GPU ビルドと ROCm の結果（4.8）、UML の図。正確なシグネチャは
`src/Tch.pas`、`src/TchNN.pas`、`src/TchJit.pas`（interface 部）と
`src/TchTensorGenerated_intf.inc`。後者は読まずに `function <op>` で検索するよう指示する
（4,835 行ある）。`check-index.sh` は、索引に載せた見出しをすべて、名指ししたファイルで
grep し、消えていれば失敗する。索引が黙って古くなることはない。

### 7.4 例、落とし穴、罠と、その検証

種類は3つ。tch-fpc の誤りの多くはコンパイルが通ってしまうからである。

| 種類 | ファイル | 検査 |
|---|---|---|
| 例 | `examples/NN_name.pas`、`.expected` | コンパイルが通り、CPU で動き、出力が `.expected` と一致 |
| 落とし穴 | `pitfalls/pNN_name.pas` | コンパイルが失敗し、ログに `expect-error:` の文言がある |
| 罠 | `traps/tNN_name.pas`、`.expected` | コンパイルが通って動く。誤った結果か例外を出し、続けて正しい書き方を示す。出力が `.expected` と一致 |

予定の内容（1つにつき話題は1つ。名前は実装で変わってよい）：

- 例：`01_tensor_basics`（生成、形、種別、演算子、スカラーの取り出し）、
  `02_generated_ops`（snake_case、`&` のエスケープ、静的なファクトリ、省略可能な引数）、
  `03_ownership`（代入、`ShallowClone`、`Copy`、`const` 越しのインプレース）、
  `04_data_in_out`（`FromBytes`、`CopyData`、`FromInt32Array`、`totype`）、
  `05_autograd`（小さな関数の勾配、ローカルに持つ `NoGradGuard`、`ZeroGrad`）、
  `06_train_linear`（ストア、`TLinear`、Adam、損失が下がる、解放の順序）、
  `07_custom_module`（`TModule` の子孫、`TSequential`、名前のある関数を渡す
  `TFuncModule`）、`08_save_load`（変数名、`Save`/`Load`、`Freeze`）、
  `09_device`（デバイスに依らないコード。CI では `cpu` と出す）、
  `10_jit_run`（`foo*.pt`、`Forward`、`ForwardIV`）、`11_jit_finetune`
  （`TTrainableJitModule`）、`12_errors`（`ETorchNativeError` の捕捉）。
- 落とし穴（コンパイルエラー）：`p01` 予約語の op に `&` がない（`t.div(u)`）、
  `p02` 混在したリテラル `[1, 2.5]`、`p03` Int32 の配列を `FromArray` に渡す、
  `p04` 引数を `&result` と書く、`p05` `TFuncModule` に無名関数、`p06` `&` のない
  `t.to(dev)`。p02〜p04 は `tests/compiler/xfail_*` がすでに実測している。スキルは
  その事実を使い、ソースは短いものを別に用意する。
- 罠（実行して見せる）：`t01` 裸の `NoGradGuard;` は効かない、`t02` `B := A` の後の
  インプレース演算は両方を変える、`t03` `matmul` のつもりの `*`、`t04`
  `FromArray([1, 2])` は Int64 で `mean` が例外、`t05` 勾配を要求する葉への
  インプレース演算は、ガードなしだと例外、`t06` `Train` を False のままにした
  バッチ正規化は移動統計を更新しない。
- 文書のみで、CI では実行できないもの（`SKILL.md` にその旨を書く）：ストアを解放した
  後の `TVarPath` の使用、FPU 例外のマスク解除、デバイスの不一致、`LD_LIBRARY_PATH`
  の罠、ROCm に関することすべて。

期待出力は、libtorch の CPU ビルドが変わっても安定でなければならない。例が出力するのは
形、種別、整数、真偽値、小数3桁に丸めた浮動小数点数。オプティマイザを通った値は、
プログラムの中で許容差付きで比べる。浮動小数点数の `ToString` をそのまま出す例は
置かない。

`tests/skill/check-examples.sh [名前...]`（bash。形は
`pascal-dialects/tests/check-examples.sh` と同じ）：ファイルごとに
`scripts/build-example.sh` を呼んで、`build/libtch` に対して一時ディレクトリへビルドし、
リポジトリのルートからプログラムを実行して、表の検査を当てる。ファイルごとに
`OK`/`NG` を出し、`NG` が1つでもあれば非ゼロで終わる。CI：既存の `libtorch-cpu` ジョブの
「Run Pascal tests」の後にステップを1つ。`check-index.sh` は `no-libtorch` ジョブに
入れる（libtorch が要らない）。コストの見積もり：小さなプログラム 21 本、コンパイルは
1本あたり 2〜4 秒ほど（`Tch.pas` は共有のユニットディレクトリに1度だけコンパイル
する）。未実測。**(H38)** 予定した落とし穴はどれも、FPC 3.2.2 で、安定していて grep
できるメッセージで失敗する（p02〜p04 は `tests/compiler` で実測済み。ほかは未実測）。

### 7.5 効くかどうか：受け入れの計測

コンパイルが通ることを確かめただけのスキルでは、モデルがそれを読んで良いコードを書くか
どうかは分からない。そこで **(H39)** は計測とし、スキルができてから1度行う：小さな
課題 10 個（「…するプログラムを書け」。それぞれに、答えをコンパイルして実行する検査
スクリプトを付ける）を、Hermes 経由でローカルの Qwen に、スキルあり・なしで解かせ、
両方の合格率を報告する。課題は `tests/skill/tasks/` に置き、プラグインには入れない。
同じ課題集が 8 章の準備確認の関門（条件 C4）になる。

スキルの例は検索用の資料である。ファインチューニングのデータセットには決して入れない
（8.7）。Claude が書いたものだからである。

**H39 の結果（ローカルセッション10、2026-11-17、*実測*）。** ローカルの Qwen
（`qwen3.8-27b-64k`）を Hermes のメインのモデルにし、ツールは terminal、file、skills、40 ターン、
課題とモードごとに1回：

| | スキルあり（先に読み込む） | スキルなし |
|---|---|---|
| 合格 | 10 / 10 | 10 / 10 |
| 合計時間 | 1,759 秒（29 分） | 3,305 秒（55 分） |
| 最も遅い課題 | 375 秒（06） | 717 秒（05） |

合格率では両者を区別できない（どちらも上限）。スキルは時間をおよそ半分にし、02 以外の
課題はすべてスキルありのほうが速い（02：352 秒と 173 秒）。課題は小さく、合格率の差を見るには
もっと難しい課題集が要る。ユニットへのリンクを置かずに試した最初の1回は、15 分の大半を
Pascal の検証フック（素の `fpc` が `Tch` を見つけられない）に費やした。`run-h39.sh` は今、
課題ディレクトリごとに tch-fpc のユニットへのリンクを置く。

**ほかのローカルモデルでの H39（ローカルセッション12、2026-11-22、*実測*）。** Hermes 経由では
magistral small 24B がスキルあり・なしとも 0/10、devstral-small-2 24B がスキルありで 2/10、
なしで 0/10 だった。どちらも主にツール呼び出しで失敗した。エージェントを使わないハーネス
（`tests/skill/run-direct.bb`：モデルはプログラム全体を答え、コンパイラのメッセージか出力の
違いを返す。答えは最大6回。「なし」では API の情報を一切与えない）の結果：

| モデル | スキルあり | スキルなし |
|---|---|---|
| magistral small 24B | 0/10 | 2/10 |
| devstral-small-2 24B | 2/10 | 1/10 |
| Qwen3.8 27B | 9/10 | 1/10 |

スキルがないと、どのモデルも API をでっち上げる。スキルがあっても、動くプログラムを書けるのは
Qwen だけだった。ソースを読めないとき、Qwen が tch-fpc のコードを書けるのはスキルのおかげで
ある。24B の2モデルはコーディングの課題の代替にならない（R4）。詳細は HANDOFF のローカル
セッション12。

## 8. tch-fpc による Qwen3.8 27B のファインチューニング：実現性の関門（設計セッション9）

**判定：条件付き GO。設計はこの関門で止める。** 16 GB の GPU 2枚で 27B のモデルを
学習することは、以下のどの数値からも否定されない。しかし4点が未実測か、ユーザーの
判断待ちである。そのうち1点（学習したアダプタを、稼働中のモデルにどう戻すか）は、
作るものを変える。条件と選択肢は HANDOFF の「設計セッション9」にある。モジュール構成、
LoRA のクラス、データ仕様、マイルストーンはまだ設計していない。関門を通った後の、次の
セッションで行う。**（その後に完了：関門は通過し、詳細設計は 8.9〜8.19、設計
セッション10。）**

与えられた目標：LoRA/QLoRA で、ローカルの Qwen が書く Pascal 5 方言のコードを良くする。
学習プログラムは Pascal で書いた tch-fpc のサンプルで、Qwen3.8 27B 自身が Hermes の
SDLC 工程を通して生成する。

数値の読み方：*実測* = 今日（2026-11-16）この機械から読んだ値。*計算* = 実測値からの
算術。*見積もり* = 測っていない。*記憶* = このセッションでは出典と照合していない。
今日のホストには libtorch が入っておらず、GPU も使っていない。したがって GPU 上の
libtorch については何も実測していない。

### 8.1 モデルの中身

`ollama show -v` から*実測*（テンソル 866 個）：アーキテクチャは `qwen35`、埋め込み
5120、FFN 17408、語彙 248320、トランスフォーマのブロック 64 個（`blk.0`〜`blk.63`）と
`blk.64`。`blk.64` は次トークン予測（MTP）のヘッドで、Ollama がドラフト用のモデルと
して使う。ブロック 3、7、…、63（16 個）はゲート付きの全注意、残りの 48 個は線形注意
（Gated DeltaNet）。トークン埋め込みと出力行列は別のテンソル。視覚のプロジェクタは別の
blob で、テキストの学習には要らない。

| 区分 | パラメータ数 | 詰めた大きさ（Q4_K は 4.5、Q6_K は 6.5625 ビット/重み） |
|---|---|---|
| 線形注意ブロック 48 個 | 18.40 B（1個 383.3 M） | 11.23 GB（1個 最大 252.3 MB） |
| 全注意ブロック 16 個 | 5.96 B（1個 372.3 M） | 3.55 GB（1個 最大 233.8 MB） |
| `token_embd`（Q4_K） | 1.27 B | 0.72 GB |
| `output`（Q6_K） | 1.27 B | 1.04 GB |
| `blk.64` MTP ヘッド | 0.43 B | 0.26 GB（学習では読み込まない） |
| 合計 | 27.32 B | 16.80 GB |

（テンソル一覧からの*計算*。Q4_K_M は層によって型を混ぜる：`attn_qkv`、`attn_v`、
`ffn_down` は半数のブロックで Q6_K。そのためブロック1個は 209〜252 MB。）

ブロックの構造。上流の llama.cpp の `src/models/qwen35.cpp`（master、2026-11-16 に取得し、
ツールで要約。Ollama が同梱するコミット 39febd2ad は読んでいない）から読み取った。
実測した形とも合う：

- 線形ブロック：RMS 正規化。`attn_qkv` 5120→10240 = q 2048 + k 2048 + v 6144
  （キーのヘッド 16、値のヘッド 48、どちらも 128 次元）。`attn_gate` 5120→6144
  （`z`）。`ssm_beta`、`ssm_alpha` 5120→48。β = sigmoid。減衰ゲート =
  softplus(α + `ssm_dt`) · `ssm_a`。10240 チャネル全部にカーネル 4 の因果的な
  depthwise 畳み込み、続けて SiLU。q と k を L2 正規化。値のヘッドごとに 128×128 の
  状態を持つゲート付きデルタ則。`ssm_norm` での RMS 正規化に SiLU(z) を掛ける。
  `ssm_out` 6144→5120。その後に RMS 正規化と SwiGLU の FFN。
- 全注意ブロック：`attn_q` 5120→12288 = 24 ヘッド ×（クエリ 256 + ゲート 256）。
  `attn_k`、`attn_v` 5120→1024（KV ヘッド 4、GQA）。q と k にヘッドごとの RMS 正規化。
  RoPE（64 次元、基数 1e7、マルチモーダルの位置用の区分あり）。注意。出力に
  sigmoid(ゲート) を掛ける。`attn_output` 6144→5120。
- 読んでいないもの：デルタ則の本体（`build_recurrent_attn`）、RoPE の細部、チャンクの
  大きさ。*記憶*：参照実装はチャンク 64 のチャンク形式で、デルタ則の中は float32。

### 8.2 GPU 1枚あたりのメモリ予算

配置：GPU 0 に `token_embd` とブロック 0〜31、GPU 1 にブロック 32〜63 と `output`。
重みは GGUF のバイト列のまま**詰めた状態**で GPU に置き、ブロックを走らせるときに
行列ごとに逆量子化する（8.3）。T = 2048 トークンの系列1本、活性化は bf16、LoRA は
ランク 16 で注意側の射影だけ（学習パラメータ 39.6 M、*計算*）。

`torch.utils.checkpoint` なしの逆伝播（libtorch にはない）：tch-fpc にすでにある op で、
ブロック単位に再計算する。全ブロックの順方向を `NoGradGuard` の下で走らせ、各ブロックの
入力を残す。逆方向は最後のブロックから：`x := saved.detach.set_requires_grad(True)`、
`y := Block(x)`、`(y * g).sum.Backward`、そして `g := x.grad`。生きている計算グラフは
常にブロック1個分だけで、2つのデバイスがグラフを共有することはない。`g` は分割点を
`&to` で渡る。コスト：1ステップにつき順方向2回と逆方向1回。

| 項目 | GPU 0 | GPU 1 | 根拠 |
|---|---|---|---|
| 詰めた重み | 8.10 GB | 8.43 GB | 計算 |
| 処理中のブロックの、逆量子化した重み（bf16） | 0.77 | 0.77 | 計算。グラフが保持する |
| 逆量子化の一時領域 | 0.5 | 0.5 | 見積もり |
| ブロック1個のグラフ（FFN 71 MB×6、注意スコア 24×2048² ×3、デルタ則のチャンク） | 1.0〜1.5 | 1.0〜1.5 | 見積もり |
| 保存したブロック入力（21 MB × 32） | 0.67 | 0.67 | 計算。ホストの RAM に置いてもよい |
| LoRA のパラメータ、勾配、AdamW の状態（fp32、×4） | 0.32 | 0.32 | 計算 |
| 逆量子化した出力行列（bf16）。ヘッドの段階だけ | – | 2.54 | 計算 |
| 256 トークン分のロジットと損失（fp32、×3）。ヘッドの段階だけ | – | 0.76 | 計算 |
| HIP のコンテキスト、BLAS/MIOpen のハンドル、アロケータの余り | 1.0〜1.5 | 1.0〜1.5 | 見積もり、未実測 |
| **ピーク** | **約 13.4 GB** | **約 13.7 GB（ブロック）、約 14.2 GB（ヘッド）** | 16 GB 中 |

- 損失は**系列方向に分割して**計算しなければならない。T = 2048 のロジット全体は、
  softmax とその勾配の前で fp32 の 2.03 GB になる。
- T = 4096 はこの方式では収まらない（注意スコアが4倍になる）。設計上の上限は
  T ≤ 2048、余裕があるのは 1024。コードのサンプルは 300〜1500 トークンを見込む。
- FFN の行列にも LoRA を付ける場合：108.8 M パラメータで、GPU 1枚あたり 0.32 GB の
  代わりに 0.87 GB。紙の上では収まるが、余裕は 1.5 GB を切る。
- ホストの RAM（30 GB、空き 19 GB、*実測*）は制約にならない。ファイルはテンソル
  1個ずつ読む（詰めた最大のテンソルは 1.04 GB）か、生成された `from_file` でマップする。
- 学習中は Ollama がモデルを保持できない（重みと 64k の KV キャッシュで 32 GB 中
  およそ 21 GB を使う。ログから*実測*）。学習とローカル LLM は両立しない。

### 8.3 土台の重みと逆量子化

選択肢：

| | GGUF のブロックをテンソル演算で逆量子化 | HF の safetensors（bf16）+ 自前の 4 ビット化 |
|---|---|---|
| ダウンロード | なし。16.8 GB の blob はディスクにあるが、読めるのは `ollama` ユーザーだけ | 約 54 GB |
| アダプタが配備先の重みと合うか | 完全に合う | 合わない（別の量子化の上で学習する） |
| コード | GGUF の読み込み、バイト演算による Q4_K と Q6_K の逆量子化 | safetensors の読み込み、量子化器とその逆量子化器 |
| メモリ | 詰めて 16.8 GB | 4 ビット + スケールで約 13.7 GB |
| 配備（8.4） | 3つの経路すべて | 新しい GGUF を作るのに上流の変換ツール（Python）が要る |

考え：**GGUF**。ダウンロードが要らず、実際に動く重みに対してアダプタを学習でき、8.4 の
配備の経路はどれも GGUF から始まる。ユーザーにお願いすること：blob の読み取り権限
（コピーか、グループ/ACL の変更）。逆量子化に使う op は生成 API にある（`view_dtype`、
`bitwise_and`、`bitwise_right_shift`、`&index`/`gather`、`from_file`。grep で*実測*）。
1ステップのコスト：ブロックの重み 24.3 B 個すべてを2回逆量子化する（順方向が2回）。
GPU での速さは未実測。トークン埋め込みはバッチに出てくる行だけでよい（Q4_K の
5120 要素の行は、スーパーブロックちょうど 20 個。*計算*）。

### 8.4 アダプタを稼働中のモデルに戻す

導入済みの Ollama 0.40.13 での*実測*：
- バイナリに「LoRA adapters are deprecated; the adapter layer is carried over but
  new adapters cannot be created」と「LoRA adapters are no longer supported」の
  文字列がある。現行の `docs/modelfile.mdx` には `ADAPTER` がもう載っていない
  （パーサはこの語をまだ受け付ける）。動作は試していないが、**Modelfile の
  `ADAPTER` を前提にしてはならない。**
- Ollama は GGUF のモデルを、同梱した上流の `llama-server`（0.8.0-dev、39febd2ad、
  ROCm バックエンド。ログに `ROCm0`/`ROCm1` と MTP のドラフト用コンテキストが出る）で
  動かしている。`/usr/local/lib/ollama/llama-server --help` には `--lora` と
  `--lora-scaled` がある。`llama-quantize` も同梱で、`--tensor-type name=type` と
  `--allow-requantize` を持つ。
- 上流の `qwen35.cpp` は、両種のブロックの射影をすべて `build_lora_mm`（LoRA 対応の
  積）に通す。`ssm_out`、`attn_qkv`、`attn_gate` も含む。

| 経路 | 作るもの | 得失 |
|---|---|---|
| D2：GGUF の LoRA アダプタ + Ollama の外の `llama-server --lora` | 小さな GGUF の書き出し（F32 の `*.lora_a`/`*.lora_b`） | 学習時と同じ構成になる。Hermes が2つ目のエンドポイントを指す必要があり、サーバを起動する仕組みも要る。同梱のビルドが `qwen35` に適用するかは未確認 **(H44)** |
| D3：マージ済みの GGUF。アダプタを足したテンソルは Q8_0、残りはバイト単位でそのまま写す。ファイルから `ollama create` | GGUF の書き出し、マージ、Q8_0 の量子化器（または F16 + `llama-quantize --tensor-type`） | Ollama のまま使える。注意側を対象にするとおよそ +3.3 GB（*計算*：重み 7.21 B 個、いま 4.39 GB、8.5 ビットで 7.67 GB）。Ollama が取り込んで動かせるかは未確認 **(H45)** |
| D4：元の bf16 の重みにマージし、上流のツールで変換・量子化 | 54 GB のダウンロード、Python の変換スクリプト | 教科書どおりの道。最も重い。ベンダーのツールのために「Python を使わない」習慣を破る |

選択肢にならないもの：逆量子化した重みにマージして Q4_K に量子化し直す方法。LoRA の
更新量はふつう 4 ビットの1段より小さいので、大半が丸めで消える（*見積もり*、未実測。
マージを完全精度で行う、よく知られた理由）。

どの経路でも、MTP のヘッド（`blk.64`）は本体と合わなくなる。ドラフトの採択率
（いまは 0.42〜0.89、ログから*実測*）が下がり、生成が遅くなる見込み。出力が誤る
わけではない（*見積もり*）。

トークナイザ：GGUF にトークン、マージ、種別が入っている（`gpt2`、前処理は `qwen35`）。
Ollama 0.40.13 に公開のトークン化エンドポイントはない（*実測*：`POST /api/tokenize` と
`/v1/tokenize` は 404。同梱の `llama-server` には `/tokenize` がある）。考え：GGUF の
メタデータから Pascal で BPE トークナイザを作り、同梱の `llama-server` を CPU で
起動して `/tokenize` とサンプル1件ずつ照合する **(H46)**。チャットテンプレートは
Ollama の中で描画され（`renderer qwen3.8`）、既定で思考が有効。学習用のテキストは
それを正確に再現しなければならず、描画済みのプロンプトを1つ採取する必要がある。

### 8.5 tch-fpc の op で書くアーキテクチャ

`src/TchTensorGenerated_intf.inc` の grep で*実測*：`linear`、`matmul`、`conv1d`、
`rms_norm`、`silu`、`sigmoid`、`softplus`、`scaled_dot_product_attention`、
`linalg_solve_triangular`、`einsum`、`cumsum`、`tril`、`cross_entropy_loss`、
`log_softmax`、`embedding`、`view_dtype`、ビット演算、`from_file`、`totype`、`&to`、
`detach`、`set_requires_grad`、`grad` がある。`kBFloat16` と `kHalf` もある。
バインディングは律速にならない。

足りないもの。どれも小さい：
- GPU のメモリ統計と「キャッシュを空にする」呼び出し：C ラッパーにない（フォークに
  関数を2つ足す）。それまで VRAM は
  `/sys/class/drm/card*/device/mem_info_vram_used` から読む。
- `at_run_backward`、`at_autocast_*`、`at_tensor_of_blob`、`at_data_ptr` は C ラッパーに
  あるが `TchSys` に宣言がない。どれも必須ではない。
- サンプルの中で作るもの：GGUF の読み書き、K-quant の逆量子化、トークナイザ、2種類の
  ブロック、LoRA のラッパー、ブロック単位の逆伝播。

リスク：
- **この環境に参照実装がない。** 正しさは端から端までの比較でしか示せない：Pascal の
  順方向が出す次トークンの対数確率を、稼働中のモデルのものと比べる（Ollama の
  バイナリに `top_logprobs` がある。文字列として*実測*、動作は未確認）**(H43)**。
  単体の水準では：チャンク形式のデルタ則を、先に書いた素朴な1トークンずつの漸化式と
  比べる。テンソル演算の逆量子化器を、Pascal のスカラー版と比べる。
- **ROCm での精度。** gfx1201 で bf16 の行列積がそもそも動くのか、どの速さなのかは
  分かっていない（H40）。代替は fp16 で、残差の流れでオーバーフローする恐れがある。
  fp32 は一時メモリが倍になり、T = 2048 では収まらない。デルタ則は fp32 で走らせる
  べきである。
- **ROCm の成熟度。** `linalg_solve_triangular`、cuDNN なしの `conv1d`（H34：ROCm に
  cuDNN はない）、SDPA は、このビルドでは未検証。どれにも素の op による代替がある。

### 8.6 速さ

*実測*（Ollama のログ、2026-11-16、このモデル、GPU 2枚、llama.cpp の ROCm
バックエンド）：プロンプト処理は 512 ずつのバッチで 740〜1000 トークン/秒、生成は
31〜48 トークン/秒。プロンプト処理は順方向1回なので、この GPU がこのモデルで出せる
速さの基準になる。

学習の*見積もり*：順方向2回と、順方向1〜2回分の逆方向で、順方向 3〜4 回分。
llama.cpp のカーネルの代わりに libtorch の密な半精度の積を使うことと、1ステップに
2回の逆量子化で、さらに 1〜3 倍。幅は **60〜250 トークン/秒、計画値は 100**。同時に
働く GPU は1枚だけである（層が直列）。

| データセット | 1エポックのトークン数 | 100 トークン/秒のとき | 幅 |
|---|---|---|---|
| 5 方言 × 1000 件 × 700 トークン | 3.5 M | 9.7 時間 | 3.9〜16 時間 |
| 3 エポック | 10.5 M | 29 時間 | 12〜49 時間 |

評価1回（250 課題 × 生成およそ 600 トークン、実測の 31〜48 トークン/秒）は約
1〜1.4 時間。学習の前と後に行う。

計測でしか決まらないこと（関門。Ollama を降ろした状態で GPU 時間およそ1時間。
ROCm 版 libtorch を戻す必要がある：展開して 12 GB、
`libtorch-shared-with-deps-2.13.0+rocm7.1.zip`、加えて 4.8 のシンボリックリンク8つ）：
**(H40)** gfx1201 での、2048×5120 と 5120×17408 の bf16 と fp16 の `matmul`。
TFLOP/秒で、順方向と逆方向。**(H41)** 重み 89 M 個の行列の Q4_K/Q6_K 逆量子化の速さ。
**(H42)** 合成したブロック1個（乱数の詰めた重み、T = 1024 と 2048）をブロック単位の
逆伝播に通したときの VRAM のピークと、1プロセスから2デバイスが使えるか。

### 8.7 Qwen3.8 27B が Hermes 経由でこれを書けるか

*実測*：SDLC のハーネスは小さなプロジェクトを1つ最後まで通した（2026-11-16、
`hermes-agent-setup/sdlc/README.md`）。Qwen が詳細設計、テストケース、テスト、コードを
作り、カバレッジは 100 %。未実測：Qwen による tch-fpc のコード、この規模の数値計算の
コード。

*見積もり*：一度には書けない。サンプルはおよそ 10 モジュールで、そのうち4つ
（逆量子化器、デルタ則、RoPE とゲート付き注意、ブロック単位の逆伝播）は、モデルが
見たことのない API の上で、参照と数桁まで一致しなければならない。現実的になるのは、
次がそろったときだけである：
- 7 章のスキルがあり、H39 で効果が示されている。
- 各モジュールに、ハーネスが実行できる数値の基準がある（素朴版・スカラー版・稼働中の
  モデルから作る正解ベクトル）。外部設計がそれを IT ケースに書き込む。
- 外部設計が数式とテンソルの形を載せている（上流のソースから。どちらも寛容な
  ライセンス）。Qwen は発明せず、翻訳すればよい。
- 先に、同じアーキテクチャの小さいモデルで、CPU 上の予行をする（Qwen3.5 の 4B と 9B は
  存在する。検索結果で確認。さらに小さいものは*記憶*）。コードは同じで、GPU を
  使わず、Ollama とも衝突しない。
- 27B の学習が GPU に載っている間、Qwen 自身は使えない。27B の段階はユーザーか、
  Mistral だけで進める。

データの規則。後の設計すべてを縛るので、いま記録する：
- Claude が書くのはデータ仕様だけで、サンプルは書かない（出力でモデルを学習する
  ことについての Anthropic の規約）。スキルの例（7 章）と `pascal-dialects` の例は
  Claude が書いたものなので、データセットに入れない。
- サンプルは Mistral が生成する。**Mistral の出力を学習データに使うことについての
  規約は、生成を始める前にユーザーが確認すること**（このセッションでは確認して
  いない）。土台のモデルのライセンスは Apache-2.0（GGUF のメタデータから*実測*）。
- サンプルは、その方言のコンパイラでコンパイルと実行が通ったものだけを残す。Oxygene は
  ここでは検証できない。考え：学習からも、計測する評価からも外し、検索用の資料に
  とどめる。Delphi は `pascal-dialects` と同じく FPC で近似し、正確に検証できる
  3方言とは分けて報告する。

### 8.8 判定と条件

**条件付き GO。** メモリは紙の上で、T = 2048 のとき GPU 1枚あたりおよそ 2 GB の余裕で
収まる（計算と見積もり）。速さの見積もりでは学習は1〜2日で、数週間ではない。
バインディングに本質的な不足はない。設計をここで止める理由：

- **C1（判断）：** 配備の経路。D2 か D3（または D4）。Ollama の `ADAPTER` の道が
  閉じているためである。GGUF の書き出し、マージ、2つ目のサーバが範囲に入るかどうかが
  これで決まる。
- **C2（ユーザーの作業と計測）：** ROCm 版 libtorch を戻し、Ollama を降ろして、関門
  H40〜H42 を走らせる。中止の基準：半精度の積が動かない、見込みが 30 トークン/秒未満、
  T = 1024 でピークが 15 GB 超。
- **C3（ユーザーの作業）：** モデル blob の読み取り権限。GGUF を土台にすることの確認
  （8.3）。Mistral の出力に関する規約の確認。
- **C4（計測）：** 7 章を実装し、H39 を実施する：Qwen がスキルを読んで、ユーザーが
  認める合格率で tch-fpc のコードを書ける。

C2 が通らない場合の代案は、同じ系列の小さいモデルを学習の対象にすることか、学習の
ときだけ大きな GPU を借りること。どちらもユーザーが判断することで、HANDOFF に載せた。

#### 関門の計測結果（2026-11-16、ローカル、設計セッション9の後）

ROCm 版 libtorch（2.13.0+rocm7.1）を戻し、Ollama のモデルを降ろして、
`HIP_VISIBLE_DEVICES=0,1` で実行した。デバイス 0 は RX 9070 XT（PCI 03:00.0。デスクトップの
表示も担当し、実行前から約 0.7 GiB 使用）、デバイス 1 は RX 9070（PCI 09:00.0）。VRAM は
`mem_info_vram_used` のカード全体の値で、ブロックごとに読んだ。使い捨てのプログラムは
`build/gate-2026-11-16/`（git 管理外）に残した（`h40.pas`、`h41.pas`、`h42.pas`、
`kquant.pas`、`gatecommon.pas`）。

- **（H40）成り立つ。** 2048×5120 と 5120×17408 の積を 50 回、*実測*：bf16 の順方向が
  100 TFLOP/s（XT）/ 81（9070）、逆方向（積2つ）が 103 / 86。fp16 は順方向 103 / 87、
  逆方向 99 / 82。fp32 に対する最大相対誤差は bf16 が 4.1e-3、fp16 が 5.1e-4。bf16 と fp16 の
  積を通る自動微分は動く。**このビルドでは fp32 の積が遅い（1.6 / 1.3 TFLOP/s）**ので、
  fp32 はデルタ則の小さいテンソルに限る。
- **（H41）成り立つ。** テンソル演算で書いた Q4_K と Q6_K の逆量子化（`kquant.pas`）は、
  スカラーの Pascal 参照実装と完全に一致（それぞれ乱数ブロック 512 個で最大絶対差 0）。
  8,900 万要素の行列を bf16 にする速さは、どちらのカードでも Q4_K が 3.2 ms、Q6_K が
  4.7 ms（毎秒 280 億 / 190 億要素）。モデル全体の逆量子化は順方向1回あたり約1秒。
- **チャンク化したデルタ則。** チャンク化した gated delta rule（チャンク 64、チャンク内の
  逆行列は `linalg_solve_triangular`）は、1トークンずつの素朴な漸化式と 5.4e-7 で一致
  （H = 2、T = 256、D = 16、fp32、CPU）。gfx1201 で順方向・逆方向とも動く。**実装（T09、
  ローカルセッション12）：** `DeltaRuleChunked`。27B の大きさで T = 1〜2048 について T08 の
  トークン単位の形と 7.2e-7 以内（強い減衰で 4.4e-6、勾配 2.1e-6）。RX 9070 で T = 2048 が
  13〜17 ms。G は有限でなければならない（g = −inf はチャンク形式では NaN になる）。
- **（H42）合成した層の積み重ねで学習 1 ステップ**：実際のテンソルの型と形の
  32 + 32 ブロック（4つに1つは SDPA と GQA の gated full attention、ほかは Gated-DeltaNet）、
  乱数の詰めた重み、注意側の射影に LoRA ランク 16（3,900 万パラメータと fp32 の Adam の
  モーメント2つ）、NoGrad の順方向でブロック入力を保存、256 トークンずつの出力層の損失、
  ブロック単位の再計算による逆方向、1プロセスから2デバイス。RoPE、MTP、画像部、実データは
  含まない。重み + LoRA + モーメントで 8.99 / 9.28 GiB。

  | T | 1ステップ（2回目） | トークン/秒 | ピーク（カード全体、XT / 9070、15.92 GiB 中） |
  |---|---|---|---|
  | 1024 | 6.17 秒（順 2.06、出力層 0.16、逆 3.95） | **166** | 12.79 / **14.89** |
  | 2048 | 14.08 秒（1回目） | 145 | 14.29 / 14.61、その後2回目の出力層で **9070 がメモリ不足** |

  T = 2048 では、2回目のステップの出力層の段階で 9070 のメモリが尽きた。既定の確保方式
  （確保済みで未使用 1.1 GiB、つまり断片化）でも、
  `PYTORCH_HIP_ALLOC_CONF=expandable_segments:True`（2.37 GiB の割り当てで失敗）でも同じ。
  出力層の段階だけで約 3.5 GiB 増える（bf16 の出力行列 2.54 GB と区切りごとの logits）。
  最初の試行のように一度に逆量子化すると一時テンソルで約 10 GiB 増えたので、
  8192 行ずつ逆量子化する。
- **新しいリスク（実測）：デスクトップ。** T = 2048 の2回目の実行中に、カーネルが
  0000:03:00.0 で labwc のコマンド投入について `ring gfx_0.0.0 timeout` を記録し、
  リングをリセットして（"device wedged, but recovered through reset"）Wayland の
  セッションが再起動した。表示を担当するカードで長い計算を回すと、デスクトップが落ちうる。

**中止基準との照合。** 半精度は動く（H40）。見込みの速さは合成した積み重ねで毎秒
145〜166 トークンで、30 を大きく上回り、8.6 の 60〜250 の上の方（実データ、RoPE、
オプティマイザの更新で多少減る）。メモリの基準「T = 1024 でピークが 15 GB 超」は
ぎりぎりで満たす：出力層を持つ 9070 で 14.89 GiB。**32/32 の振り分けでは T = 2048 は
収まらない。** よって関門は T = 1024 で通過とし、新しい条件を3つ付ける：

1. デスクトップを2枚の RX 9070 から外す（モニターを Raphael の iGPU につなぐか、学習中は
   セッションを使わない）。ハングの危険と、XT が表示に使う 0.7 GiB の両方がなくなる。
2. 振り分けをメモリで調整する：出力層を持つ 9070 のブロックを減らす（例 36/28）。
   XT は約 2 割速い（H40）。
3. 学習サンプルは T ≤ 1024 にする。または保存するブロック入力をホストのメモリに移し、
   1 と 2 の後で T = 2048 を測り直す。

#### 関門の再実行（2026-11-17、表示を iGPU に移した後）

モニターを Raphael の iGPU に移し、BIOS の主表示を iGPU にした：`boot_vga` は 10:00.0 に
なり、RX 9070 は2枚とも待機時 0.08 GiB。DRM のカード番号が変わった（XT = `card0`、
9070 = `card1`、iGPU = `card2`。HIP の順番は変わらない）。`h42` は振り分けとホストへの退避を
引数で受け取る（`h42 step <T> <GPU 0 のブロック数> <GPU 1 のブロック数> [host]`）。

| T | 振り分け | 保存する入力 | 1ステップ（2回目） | トークン/秒 | ピーク（カード全体、XT / 9070、15.92 GiB 中） |
|---|---|---|---|---|---|
| 1024 | 36/28 | GPU | 6.12 秒 | **167** | 13.06 / 13.88 |
| 2048 | 36/28 | ホスト | 11.90 秒 | **172** | 14.03 / 14.74 |

カーネルのログに GPU リングのタイムアウトはない。**36/28 の振り分けと、保存するブロック
入力をホストのメモリに置くことで、H42 は T = 2048 でも成り立つ**（GPU ごとに 0.67 GiB を
外に出す。コピーの時間はステップに比べて小さい）。出力層を持つ 9070 の余裕は約 1.2 GiB。
関門の条件 1〜3 は満たした。テーマ B に残る条件は C1、C3、C4。

#### 決定（2026-11-17）

- **C1：D3。** 配備の経路はマージ済みの GGUF とする。アダプタを足したテンソルは
  Q8_0、残りはバイト単位でそのまま写し、`ollama create` で取り込む。したがって
  サンプルには GGUF の書き出し、マージ、Q8_0 の量子化器が要る。H45（Ollama が取り込んで
  動かせる）はマイルストーンの確認項目になる。D2 は成果物にしない。D2 の書き出しは
  D3 の一部なので、途中の確認として `llama-server --lora`（H44）を走らせる価値が
  あるかは、次の設計セッションが決める。D4 はやめる。
- **C3、Mistral の規約：ユーザーが決着。** Mistral Large 3 のライセンスは Apache-2.0
  なので、その出力を学習データに使ってよい。（ユーザーの回答として記録。このセッション
  では確かめ直していない。）
- **C3、GGUF の土台：最初の実行はこれで確定。** Q4_K_M の GGUF で学習し、D3 で配備する
  ところまで走りきる。54 GB の原本は、その実行が終わってから検討する（2回目の実行か、
  D4 のようなマージのため）。
- **C3、Oxygene：範囲に入れる。** ユーザーが RemObjects に Oxygene のライセンスを打診中。
  Oxygene は学習データにも評価にも残す。ここでコンパイラが使えるまでは、そのサンプルは
  「コンパイルと実行が通る」規則を満たせないので、その間 Oxygene のサンプルをどう通し、
  どう報告するか（保留にするか、未検証の別区分にするか）を次の設計セッションが決める。
  Delphi の FPC による近似は、引き続き別枠で報告する。*（2026-11-22：データセットの
  凍結より前にコンパイラが届いた。Oxygene もほかの方言と同じくコンパイルして実行し、
  最初の実行に入れる — 8.16、8.17。）*
- **C3、blob の読み取り権限：完了**（ユーザーが読み取りだけの ACL を設定：Ollama の
  ディレクトリは通り抜け、`blobs/` は一覧、`qwen3.8:27b` の blob 2つは読み取り）。どちらも
  `GGUF` で始まる：テキストのモデル（16,810,714,464 バイト、Q4_K_M）と、画像の
  プロジェクタ（931,146,016 バイト、`general.type` が `mmproj`）。学習に使うのはテキストの
  モデルだけ。D3 の Modelfile は、今のモデルと同じく、プロジェクタを2つ目の `FROM` 行に
  残すこと。

### 8.9 詳細設計：範囲と約束事（設計セッション10、2026-11-17）

8.9〜8.19 は、通過した関門と 2026-11-17 の決定（C1 = D3、C3）の続きである。
マイルストーン、サンプルのユニット、LoRA の層、ブロック単位の逆伝播、D3 の書き出し、
データのパイプライン、評価、Hermes のタスクへの切り分け、中止の基準を決める。
ここに書いたものは、どれも未実装である。

印は 8.1〜8.8 と同じ：*実測* = このセッションでこの機械から読んだ値（2つの blob の
GGUF ヘッダ、テンソル一覧、いくつかの値。`ollama show --modelfile`。同梱の
`llama-server --version`）。*ソースで確認* = 上流の llama.cpp のコミット `39febd2ad`
で読んだ。これは同梱の `llama-server` が名乗るコミットである（*実測*）。*計算* =
それらからの算術。*見積もり*。*記憶* = このセッションでは照合していない。この
セッションの使い捨ての道具は、Git 管理外の `build/design10/` にある（`ggufdump.pas`、
取得した上流のファイル）。

役割。以下のすべてを拘束する：

| 誰が | すること | しないこと |
|---|---|---|
| 設計セッション（Claude） | この設計、レビュー | コミットするコード、学習サンプル |
| Opus / Sonnet | データ仕様（指示書、8.16）、評価用に取り分けた課題（8.17） | 学習サンプル |
| Mistral Large 3 | 学習サンプルの生成（リポジトリの外）。T06、T01、T02 では Hermes の SDLC 工程のメインエージェントだったが、虚偽の報告のため交代した（`samples/qwen-lora/docs/mistral-large-3-issues_jp.md`） | この節の式と決定の変更 |
| GLM 5（`zai.glm-5`、Bedrock。T03 からの Hermes のメインエージェント） | 8.18 の各タスクの外部設計と IT ケース | この節の式と決定の変更 |
| Hermes のサブエージェント：T02 まで、および T14 からはローカルの Qwen3.8 27B（128k）。T05b3〜T13 は Bedrock の GLM 5、その間はほかのモデル | サンプルの詳細設計、単体テスト、コード | — |
| ユーザー | ダウンロード、GPU を使う実行のすべて、`ollama create`、判断 | — |

このセッションで加えた仮説：

- **(H47)** リハーサル用モデルのマージ済み D3 GGUF を、同梱の `llama-server` に CPU で
  読ませると、アダプタを付けた Pascal の順方向の対数確率を再現する（8.15）。
- **(H48)** Mistral のサンプルの 40 % 以上がコンパイル・実行のフィルタを通り、通った
  ものの中の近似重複は 20 % 未満である（8.16）。
- **(H49)** アダプタをマージした後も、MTP のドラフトを使った生成の速さが、今の 70 %
  以上を保つ（8.17）。
- **(H50)** カバレッジの道具が、FPC のテスト実行ファイルについて、SDLC のゲートが
  受け取れる lcov のレポートを出せる（8.18）。道具は kcov（2026-11-17 に決定）。
  2026-11-17 に*実測*：kcov 43 で、`-gl -gw -O-` でビルドした2ユニットの FPC
  プログラムを測ると、行ごとの実行回数は正しい（通らない `else` の1行だけが 0 回）。
  kcov は Cobertura、SonarQube、JSON を書くが lcov は書かない。15行の Babashka の
  変換器（Cobertura から `SF`/`DA`/`LF`/`LH`）で lcov にできる。分岐の回数は取れない
  （`:coverage-kind :c0`）。M0 に残るのは、変換したレポートを SDLC のゲートそのものに
  通すこと。

H44（`llama-server --lora`）は**計画から外す**。マージに必要なのは、アダプタの約束が
サンプルの中で一貫していることだけである（サンプル自身の並びで W' = W + s·B·A）。
上流の LoRA ローダが動いても、マージが頼るものは何も確かめられない。意味のある途中の
確認は H47、つまり上流の llama.cpp がマージ済みのファイルを読めることである。H44 は、
H45 が失敗して、ユーザーが D2 を代替にしたい場合の診断として残す。

### 8.10 アーキテクチャの事実：ソースと照合したもの

`39febd2ad` で読んだ上流のファイル：`src/models/qwen35.cpp`、
`src/models/delta-net-base.cpp`、`src/models/models.h`（`build_gdn_l2_norm`）、
`src/llama-graph.cpp` の一部（`build_lora_mm`、`build_norm`、`build_qkv`、
`build_attn_mha`、`build_ffn`、`llm_graph_input_pos::set_input`）、
`src/llama-model.cpp`（RoPE の種類、`n_rot`）、`ggml/src/ggml-cpu/ops.cpp`（RoPE、RMS
正規化、`ssm_conv`、`repeat`、flash attention でのヘッドの対応）、
`ggml/src/ggml-cpu/ggml-cpu.c`（`mul_mat` のブロードキャスト）、
`ggml/src/ggml-quants.c`（`quantize_row_q8_0_ref`）、`ggml/src/gguf.cpp`（アライメント）、
`src/llama-vocab.cpp`（前処理のトークナイザ）。`master` と `39febd2ad` の `qwen35.cpp`
の違いは、任意の結合テンソル（`attn_qkv_gate`、beta と alpha を連結したもの）だけで、
このファイルにはどちらも無い。設計は `39febd2ad` に固定する。

**ファイル**（*実測*）：GGUF バージョン 3、メタデータのキー 42 個、テンソル 866 個、
`general.alignment` は無い（したがって 32）、データ部は 10,995,040 バイト目から。最後の
テンソルの終わりはファイルの大きさに等しい（*計算* = `stat`）。ファイルの中のテンソルの
順：`output.weight`、`output_norm.weight`、`token_embd.weight`、続いて `blk.0` …
`blk.64`。型：F32（型 0）360 個、Q4_K（12）439 個、Q6_K（14）67 個。
866 = 3 + 48 × 14 + 16 × 11 + 15（*計算*）。テンソルごとのスケール用テンソルも、
アダマール変換のテンソルも無いので、`build_lora_mm` のその分岐は働かない。
`general.file_type` は 15。

ハイパーパラメータ（メタデータから*実測*）：`block_count` 65、
`nextn_predict_layers` 1（幹のブロック 64 個 + MTP のブロック 1 個）、
`embedding_length` 5120、`feed_forward_length` 17408、`head_count` 24、
`head_count_kv` 4、`key_length` = `value_length` 256、`layer_norm_rms_epsilon` 1e-6、
`rope.dimension_count` 64、`rope.freq_base` 1e7、`rope.dimension_sections`
[11, 11, 10, 0]、`full_attention_interval` 4、`ssm.conv_kernel` 4、`ssm.state_size`
128、`ssm.group_count` 16、`ssm.time_step_rank` 48、`ssm.inner_size` 6144、
`context_length` 262144。

以下の形は libtorch の順 `[出力, 入力]` で書く。GGUF の次元の並びはその逆である
（`attn_qkv.weight` は `5120 10240` と載っている）。K 量子化のブロックは、行優先に
平たくしたデータに沿って並ぶので、5120 要素の1行はちょうどスーパーブロック 20 個になる。

**ブロックの骨組み**（*ソースで確認*）。幹のブロック `i`、隠れ状態 `h`：

```
a  = Attn_i(rms(h, attn_norm))          (i+1) mod 4 <> 0 なら線形、そうでなければ全注意
h1 = h + a
h2 = h1 + Wdown · (silu(Wgate · n) ⊙ (Wup · n)),   n = rms(h1, post_attention_norm)
logits = Woutput · rms(h_64, output_norm)
rms(x, w) = x / sqrt(mean(x²) + 1e-6) ⊙ w          （平均は最後の次元で取る）
```

バイアスはどこにも無い。上流の活性は最初から最後まで F32 である。

**線形ブロック（Gated DeltaNet）**（*ソースで確認*）。`x = rms(h)`、トークン T 個、
系列1本：

1. `qkv = Wqkv·x` [T, 10240]。`z = Wgate·x` [T, 6144]。
   `β = sigmoid(Wbeta·x)` [T, 48]。
   `g = softplus(Walpha·x + ssm_dt.bias) ⊙ ssm_a` [T, 48]。`ssm_a` は負なので
   （*実測*：ブロック 0 の先頭は −0.0406、−0.0095、…）、`g ≤ 0` で、`exp(g)` は減衰に
   なる。
2. 時間方向の因果的な depthwise 畳み込み。バイアスは無く、先頭にゼロを3つ置く：
   `u[t, c] = Σ_{i=0..3} w[c, i] · qkv[t − 3 + i, c]`。その後に SiLU。
   `ssm_conv1d.weight` は libtorch の順で `[10240, 4]`。添字 3 が現在のトークンに掛かる
   （*実測*：ブロック 0 ではこの係数が支配的）。`groups = 10240`、左のパディング 3 の
   `conv1d` と同じである。
3. `u` を分ける：`q = u[:, 0:2048]` を [T, 16, 128]、`k = u[:, 2048:4096]` を
   [T, 16, 128]、`v = u[:, 4096:10240]` を [T, 48, 128] として見る。
4. `q` と `k`：ヘッドごとの L2 正規化 `x / sqrt(Σx² + 1e-6)`
   （`build_gdn_l2_norm` は、ε/n の RMS 正規化に 1/√n を掛けたもの）。
5. **キーのヘッドは、値の 48 ヘッドに合わせてタイル状に繰り返す：値のヘッド `j` は
   キーのヘッド `j mod 16` を使う**（`ggml_repeat_4d`。その実装は、元のブロックを丸ごと
   順に写す）。下の全注意ブロックとは対応の付け方が違う。
6. `q := q / sqrt(128)`。
7. 値のヘッドごとのゲート付きデルタ則。状態 `M` は 128 × 128（値 × キー）で、系列の
   先頭ではゼロ。トークンごとに（`build_delta_net_autoregressive` の逐次形式。これを
   正解の基準にする）：
   ```
   M := exp(g_t) · M
   d := β_t · (v_t − M · k_t)
   M := M + d · k_tᵀ
   o_t := M · q_t
   ```
   複数トークンの形式はチャンク式で、チャンクの大きさは 64。系列を 64 の倍数に
   パディングし、チャンクの中では単位下三角の連立方程式を解き、状態はチャンクごとに
   1回更新する。ゲートの累積和に上限は掛けていない。（8.1 の「チャンク 64」は
   *ソースで確認*になった。「デルタ則の中は float32」は、上流の活性が F32 だという
   だけのことである。）
8. `o` [T, 48, 128] → 128 の次元で `rms(o, ssm_norm)`（重みは 128 個で、ヘッド間で
   共有）`⊙ silu(z を [T, 48, 128] として)` → [T, 6144] → `Wssm_out` → [T, 5120]。

**全注意ブロック（ゲート付き注意）**（*ソースで確認*）：

1. `qg = Wq·x` を [T, 24, 512] として見る。ヘッドごとに前の 256 がクエリ、後ろの 256 が
   出力のゲート。`k = Wk·x`、`v = Wv·x` は [T, 4, 256]。
2. 256 の次元で `q := rms(q, attn_q_norm)`、`k := rms(k, attn_k_norm)`（重みは 256 個で、
   ヘッド間で共有）。`v` は正規化しない。
3. `q` と `k` に RoPE。種類は IMROPE（インターリーブ式のマルチモーダル）。テキストの
   トークンでは位置が `[p, p, p, 0]` で、区分が [11, 11, 10, 0] なので、回転する 32 組は
   すべて `p` を取る（読んだ実装からの*計算*）。したがってテキストでは次のとおり：
   **ヘッドの 256 次元のうち、回転するのは先頭の 64 次元だけ**。`i = 0..31` について
   組 `(i, i + 32)`、角度 `p · 1e7^(−i/32)`。`x0' = x0·cos − x1·sin`、
   `x1' = x0·sin + x1·cos`。次元 64〜255 はそのまま通す。位置は 0 から始まる。
4. 因果的な注意。スケールは `1/sqrt(256)`、softmax は F32。GQA：**クエリのヘッド `h` は
   キー・値のヘッド `h div 6` を使う**（実装では `iq2 / rk2`）。
5. 出力 [T, 6144] `⊙ sigmoid(ゲートを [T, 6144] として)` → `Wattn_output`。

**MTP のブロック `blk.64`**（*ソースで確認*）：入力は
`eh_proj · concat(rms(emb(token), enorm), rms(h, hnorm))`。ここで `h` は、幹の隠れ状態に
`output_norm` を掛けた**後**のもの。その後に全注意ブロックが1つ、`shared_head_norm`、
そして幹の `output.weight`。このファイルには `nextn.embed_tokens` も
`nextn.shared_head_head` も無い（*実測*）ので、MTP のブロックは `token_embd` と
`output` を共有している。D3 への帰結：`blk.64` の 15 個のテンソルはすべてそのまま写す。
`token_embd` と `output` にはアダプタを足さないので、変わるのはその下の `h` の分布だけ
である。

**トークナイザ**（*実測*）：`tokenizer.ggml.model` は `gpt2`、`pre` は `qwen35`、
トークン 248,320 個（通常 248,043、制御 27、ユーザー定義 6、未使用 243）、マージ
247,587 個、`add_bos_token` は false、EOS は 248046 `<|im_end|>`、BOS とパディングは
248044 `<|endoftext|>`。248045 `<|im_start|>`、248068 `<think>`、248069 `</think>`、
248058/248059 `<tool_call>`/`</tool_call>`。前処理の正規表現（*ソースで確認*）：

```
(?:'[sS]|'[tT]|'[rR][eE]|'[vV][eE]|'[mM]|'[lL][lL]|'[dD])|[^\r\n\p{L}\p{N}]?[\p{L}\p{M}]+|\p{N}| ?[^\s\p{L}\p{M}\p{N}]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+
```

Unicode のカテゴリ L、M、N と空白の判定が要る。サンプルでは正規表現エンジンを使わず、
手書きのスキャナとして実装する。

**チャットのテンプレート**（*実測*。`tokenizer.chat_template` の Jinja、8,952 バイト）。
サンプルに必要な部分：

```
[<|im_start|>system\n{R}<|im_end|>\n]            思考が有効で、system メッセージが無いときだけ
<|im_start|>user\n{prompt}<|im_end|>\n
<|im_start|>assistant\n<think>\n{reasoning}\n</think>\n\n{answer}<|im_end|>\n
生成の開始部： <|im_start|>assistant\n<think>\n          （思考あり）
               <|im_start|>assistant\n<think>\n\n</think>\n\n   （enable_thinking = false）
```

`R` は `reasoning_effort` で決まる固定の文である（既定の `xhigh` は "Reasoning effort is
set to xhigh. …"。`low` には別の文がある。`medium` は何も足さない）。system メッセージが
あるときは、その前に空行を挟んで置かれる。内容は前後の空白を落とす。**ただし Ollama は
このテンプレートを使わない**：このモデルの Modelfile は `TEMPLATE {{ .Prompt }}`、
`RENDERER qwen3.8`、`PARSER qwen3.5` である（`ollama show --modelfile` で*実測*）。
配備したモデルが実際に見る文字列は、Ollama に組み込まれたレンダラが作る。それが Jinja
の結果と同じかどうかは**確かめていない**。レンダリング済みのプロンプトを1つ採取する
必要がある（8.11、M3）。

**実装（T07、ローカルセッション12）：** `QwenChat` はテキストのターンを、27B のテンプレートを使う
`llama-server` の `/apply-template` とバイト単位で同じに描画する（14 会話）。リハーサル用 0.8B の GGUF
は別のテンプレート（推論の度合いの一文がない）を持つので、オラクルは `--chat-template-file` で 27B の
テンプレートを読み込む。前後の空白の除去は ASCII の空白だけ。損失の範囲（`EncodeTraining`）は最後の
回答とその終端トークン。Ollama のレンダラーとの一致は、下の表の未決の行のまま。

**8.1 への訂正と追加：** キーのヘッドのタイル状の繰り返し（`j mod 16`）と GQA の
`h div 6` の違い。L2 正規化の ε。`q / sqrt(128)`。状態の向き。畳み込みの添字の順と、
バイアスが無いこと。RoPE が 256 次元のうち 64 次元にだけ掛かり、テキストでは普通の
回転位置埋め込みになること。MTP の入力が `output_norm` の後であること。8.1 のそれ以外は
そのまま成り立つ。

**まだ記憶に頼るもの、読んでいないもの。** それぞれ、名前を挙げた確認で決着する：

| 主張 | 状態 | 決着させるもの |
|---|---|---|
| トークン埋め込みにスケールを掛けない（`build_inp_embd` は読んでいない） | 記憶 | H43 |
| BPE のマージの手順、バイト単位の対応、BPE の前に特殊トークンを切り出す方法（読んだのは正規表現とトークンの種類だけ） | 記憶 | H46 |
| BPE の前に Unicode の正規化をしない | 記憶 | 非 ASCII の文での H46 |
| Ollama の `qwen3.8` レンダラは、system / user / assistant のターンについて Jinja のテンプレートと同じ結果になる | 未確認 | 採取したプロンプト（M3） |
| transformers の参照モデル（まったく読んでいない）。上の事実は GGUF の並びについてだけのもの | 未読 | 不要：土台は GGUF |
| `llama-server` のエンドポイント `/tokenize`、`n_probs` 付きの `/completion`、`/apply-template` と、その JSON の項目 | **実測**（ローカルセッション10、0.8B を CPU で）：`with_pieces` 付きの `/tokenize` は `tokens[].id`/`piece`、`/completion` は `completion_probabilities[].top_logprobs[]` に `id`、`token`、`bytes`、`logprob`、`/apply-template` は `prompt` を返す | — |
| GGUF の型番号 F16 = 1、Q8_0 = 7（12 と 14 は*実測*） | 記憶 | H47 |
| FPC 3.2.2 の `fpjson`、`fphttpclient`、Unicode のカテゴリのデータが道具に足りる | 記憶 | タスク T05、T06 |

### 8.11 マイルストーン

27B の実行は GPU を2枚とも1日ふさぐ。その間、ローカルの Qwen は止まり、Hermes の
サブエージェントも止まる。そこで、**最初の 27B の実行より前に、コードをすべて書き終え、
動かしておく**。同じアーキテクチャの小さなモデルを CPU で使えば、GPU は Ollama に
残したままでよい。

リハーサル用モデル：Q4_K_M の `qwen35` の GGUF のうち、いちばん小さいもの。上流が
知っている大きさは 0.8B と 2B（24 ブロック。0.8B は埋め込み 1024）、4B と 9B
（32 ブロック）、27B である（*ソースで確認*）。このホストにはどれも無い（*実測*：
ほかのローカルのモデルは `qwen3moe`、`gpt-oss`、`mistral3`）。ユーザーが一度
ダウンロードする必要がある（約 0.5〜1.6 GB、*見積もり*）。条件：
`general.architecture` が `qwen35`、Q4_K と Q6_K のテンソルが両方ある、できれば
`nextn_predict_layers` が 1。これに最初に触れるタスクがメタデータを表示して、条件を
確かめる。ダウンロードしない場合の代替：サンプル自身の書き出しで作る、乱数の小さな
`qwen35` の GGUF。コードの経路は試せるが、学習については何も分からない。

**リハーサル用モデルを選び、ダウンロードした（2026-11-17）。** ユーザーは 0.8B を
選んだ。Ollama のライブラリには 0.8B の Q4_K_M が無い（Q8_0 以上のみ）ので、Hugging
Face の `unsloth/Qwen3.5-0.8B-GGUF` のリビジョン `6ab461498e2023f6e3c1baea90a8f0fe38ab64d0`
（ライセンス Apache-2.0、元は `Qwen/Qwen3.5-0.8B`）から取った：`Qwen3.5-0.8B-Q4_K_M.gguf`
（532,517,120 バイト、sha256 `bd258782…dc517`）と `mmproj-BF16.gguf`（207,346,528 バイト、
sha256 `d312c4d0…35d6`）。どちらも公開されている sha256 と一致し、git 管理外の
`build/models/` に置いた。ファイルから*実測*：GGUF v3、キー 46、テンソル 320、`qwen35`、
24 ブロック、埋め込み 1024、`file_type` 15。型：F32 133、Q4_K 98、Q5_K 36、Q8_0 36、
Q6_K 17。27B との違いが3つあり、タスクで吸収する：
- **Q5_K と Q8_0 のテンソルがある。** リハーサルには両方の逆量子化が要る（Q8_0 は D3 の
  書き出しの往復でどのみち要る。Q5_K は 27B には不要な追加の作業）。
- **`output.weight` が無い。** 出力層は `token_embd`（Q6_K）と共有。順方向と D3 の書き出しは、
  出力層のテンソルが無い場合を扱うこと。
- **MTP のブロックが無い**（`nextn_predict_layers` が無い）。「`blk.64` に触れない」経路と
  H49 はリハーサルできず、27B で初めて試される。

| | マイルストーン | 場所 | 完了の条件 |
|---|---|---|---|
| M0 | 前提：C4（テーマ A、H39）。リハーサル用モデルがある。SDLC のプロジェクトの骨組み。カバレッジの道具 **(H50)**。同梱の `llama-server` が、GPU を隠した状態でリハーサル用モデルを CPU で動かせる | CPU | 4つとも成り立つ |
| M1 | 読んで再現する：GGUF の読み込み、逆量子化、トークナイザ、チャットのレンダリング、順方向 | CPU、リハーサル用モデル | リハーサル用モデルで **H46** と **H43** が成り立つ |
| M2 | 小さく学習して配備する：LoRA、ブロック単位の逆伝播、オプティマイザ、チェックポイント、ローダ、D3 の書き出し、評価のハーネス | CPU、リハーサル用モデル | 固定の 32 サンプルの損失が最初の 10 % 未満に下がる。再開が厳密に一致する。**H47**。マージした小さなモデルを Ollama に取り込める |
| M2g | 同じコードの GPU での試運転：リハーサル用モデルを2枚に振り分け、bf16 で 20 ステップ | GPU、ユーザーが実行、数分 | 損失の曲線が CPU の fp32 の曲線に沿う。2デバイスの経路が動く |
| M3 | データ：仕様、生成、フィルタ、凍結したデータセット v1。評価の課題。手を入れていない 27B の**基準の評価**。Ollama がレンダリングしたプロンプト1つの採取 | 外部 + Ollama | データセットのカードを書いた。「前」の数値を記録した |
| M4 | 27B：参照の対数確率、GPU での **H43**、20 ステップの試運転、本番の実行 | GPU、ユーザーが実行、1〜2日。Qwen は停止 | 実行が終わり、検証損失で最良のチェックポイントを選んだ |
| M5 | 配備と評価：マージ、新しい名前での `ollama create`、**H45**、「後」の評価、**H49** | マージは CPU、その後 Ollama | 8.17 の採用の規則を判定した |
| M6 | その後：2回目の実行（bf16 の原本、FFN を対象に加える、推論の文、ツール呼び出しの形式） | — | 別途の判断 |

M3 は M1、M2 と並行して進む（担当が違う）。ただし早い時期にタスク T06（検証器）が
要る。M2g は M4 より前に GPU を使う唯一の場面である。これを置く理由：CPU の
リハーサルにはデバイスが1つしかない。2つのデバイスの間で活性と勾配を受け渡すこと、
bf16、ホストへの退避は、M2g が無ければ M4 で初めて動くことになる。そのときには、
何かを直せる Qwen はもういない。

**M2g は 2 段階で行う（ユーザーの決定、2026-11-25）。** コードは全体が fp32 で
（`TPackedLinear` はほかの型を受け付けない）、M2g はまず fp32 で行い（M2g-a）、
GPU での bf16 の計算（8.13 の計算の型）を足すタスク T21 のあとで bf16 で行う（M2g-b）。
**M2g-a の測定（2026-11-25**、ハーネス担当、`samples/qwen-lora/work/m2g/`、git 管理外）：
M2 の終了条件の実行（32 レコード、16 更新、lr 1e-3）を `--split 12` で 2 枚のカードに
分けて 221 秒（CPU：22 分）。自分の初期値から始めると最初の損失の 2.6% まで下がるが、
CPU の曲線から最大 6% ずれる。`lora_a` をデバイス自身の乱数生成器で引くため
（各デバイスのストアの `Uniform`：GPU の実行は別の A から始まり、更新 1 の勾配のノルムは
3.44 対 3.77）。CPU の更新 1 のあとのチェックポイントから始めると、2 枚のカードの実行は
更新 2〜16 で CPU の fp32 の曲線に相対 **1.2e-3** 以内で沿う（CPU のチェックポイントは
分割したモデルで再開できる）。カード上での再開は厳密（8 + 8 更新と 16 更新：0）。
VRAM のピークは cuda:0 で 1.96 GiB、cuda:1 で 6.19 GiB（ヘッド）。
bf16 のほかに T21 で提案すること：アダプタの初期値を CPU で引いてコピーし、実行が
デバイスの割り当てに左右されないようにする。

**M2g-b の測定（2026-11-25**、ハーネス担当、T21 のあと、コミット済みのコード）：同じ実行を
`--split 12 --compute bf16` で、自分の出発点から（アダプタは CPU で引くようになった：更新 1 の
勾配のノルムは 3.7718、CPU は 3.7687）。**更新 9 までは CPU の fp32 の曲線に相対 2.2e-3
以内**、その後は最大 6.3%（損失が出発点の 12% を下回り、差が積み重なる）。最後は最初の損失の
**2.9%**（CPU は 2.7%）。カード上の fp32 の 218 秒に対して 159 秒。ピーク 2.18 / 6.28 GiB。
カード上の fp32 は自分の出発点から CPU の曲線に 5.5e-3 以内。カード上の再開：fp32 は厳密。
bf16 は再開直後の更新は厳密だが、**GPU の bf16 は実行ごとにビット単位では再現しない**
（今回は更新 10 から勾配が違い、損失で最大 2.75e-4。同じコードの以前の実行では一致した）。
厳密な再開は fp32 で成り立ち、bf16 ではその程度まで。**M2g の終了条件は成り立つ**：bf16 の
曲線は CPU の fp32 の曲線に沿い（測る前に許容値は決めていない。上の曲線で判断）、bf16 を含めて
2 デバイスの経路が動く。

**M4 の測定（2026-12-06〜12-08**、ハーネス担当、`samples/qwen-lora/work/m4/`、git 管理外。
27B の blob `sha256-f5f1dd89…`、データセット v1）。**M4 の終了条件は成り立つ**：学習が
終わり、検証損失で選んだ最良のチェックポイントは最後の `ckpt-00002396`。
- **参照と H43。** GPU 上の Q4 ファイルの `llama-server` で、27 プロンプト（「H43 の詳細」の
  24 とチャットのテキスト 3 つ）の上位 20 を取った。精度の基準は自前の CPU の fp32 の順伝播
  （1,676 秒。ユーザーの決定、2026-12-05。27B の F32 の写しは RAM にも VRAM にも載らない）。
  カード上の自前の bf16（136 秒）との比較：
  - top-1 は 27/27 で一致し、1 位と 2 位の差が 0.5 を超える 19 プロンプトでも 19/19 で一致。
  - 上位 10 の差の平均は最大 0.080。
  - **上限 0.15 を超えたプロンプトが 1 つある**：chat-005 で、fp32 のヘッドで 0.195、fp16 の
    ヘッド（8.13）で 0.160。このプロンプトは 3〜10 位の対数確率が −6〜−7 と低い。
  - ユーザーはこれを許容して先へ進んだ（R2）。
  - Q4 のサーバーとの粗い照合：top-1 は 27/27、最大の差は 1.12（text-chat）。
- **スモーク**（20 更新、分割 36、既定のデバイス順）：
  - 損失は更新 1 の 0.326 から 0.20〜0.29 へ下がった。1 バッチ 1 サンプルなので揺れが大きい。
  - ピークはカード全体で 14.55 / 14.37 GiB。
  - 1 更新 86.7 秒、37 位置/秒で、**R6 の 60 を下回るため 2 エポックにした**（ユーザーの決定）。
    停止の線の 30 は上回っている。
- **速度の調査**（各 3 更新。数値は更新 2〜3 の 1 更新あたりの秒数）：
  - このカードでは fp32 の GEMM が fp16/bf16 の約 30 倍遅い。
  - 2 番目の HIP デバイスに置いたブロックは余計に時間がかかる。原因は確定していない
    （9060 XT はチップセット経由の PCIe 4.0 x4 につながっている）。
  - 既定の順で 36/28 は 74.6。既定の順で 40/24、fp16 のヘッドは 68.9。
  - **順を入れ替えて（`HIP_VISIBLE_DEVICES=1,0`、9060 XT が先）44/20 は 57.5。**
    入れ替えて 36 は 59.7、30 は 61.8。
  - 入れ替えた順で出る hipBLASLt の拒否のログは、`TORCH_BLAS_PREFER_HIPBLASLT=0` で止まる。
  - fp16 のヘッドにしても、1 更新の時間は変わらなかった。
- **本番：** `--compute bf16 --epochs 2 --valid valid.jsonl`、ほかは既定値（rank 16、alpha 32、
  lr 1e-4、warm-up 50、budget 2048、1 更新に 2 バッチ）。
  - 2,396 更新（1 エポックに 1,197、1 更新に約 4.3 サンプル）。48 位置/秒、1 更新 65 秒。
  - 2026-12-06 03:31 に始まり、12-08 09:36 に終わった（終了コード 0）。再開 3 回を含めて約 54 時間。
  - **検証はエポックの終わりだけでなく、チェックポイントごとに行われる。** 検証データ 272 件の
    1 回に約 24 分かかり、50 更新ごとでは 1 エポックで約 9 時間になる。そこで更新 100 から
    `--ckpt-every 250` で再開した（この値は設定のハッシュに入っていない）。
  - **更新 921 で 9060 XT が OOM になった**（2026-12-06 22:00、分割 44）。このとき PyTorch の
    確保が 14.04 GiB、確保済みで未使用の領域が 1.03 GiB あった（断片化の兆候）。
    更新 750 から自動で再開し、約 3 時間を失った。そのあと手で分割 40 に変えて再開した。
  - 分割 40 でも、同じサンプルで 9060 XT が 2 回上限に当たった（03:21、07:50）。どちらも
    アロケータが立て直した。エポック 1 の終わり近くでは 9070 XT も 15.2 GiB に達したため、
    分割 36 は取りやめた。
  - エポック 1 のチェックポイント（更新 1197）からは `PYTORCH_HIP_ALLOC_CONF=expandable_segments:True`
    で続けた。速度は同じ（47.5 → 47.8 位置/秒）。エポック 2 のピークは 14.35 / 12.58 GiB
    （以前は 15.3〜15.7 / 15.2）で、確保の失敗はなかった。
  - カード全体のピークが R5 の 15.5 GiB を超えたのは初日の 05:08 に見えていたが、手を打たなかった。
    打つべきだった。スモークの 20 更新では長いサンプルに当たらなかった。
- **検証損失**（更新：損失）：50: 0.158、100: 0.144、250: 0.132、500: 0.125、750: 0.122、
  1000: 0.120、1197（エポック 1 の終わり）: 0.1175、1250: 0.1182、1500: 0.1181、1750: 0.1168、
  2000: 0.1164、2250: 0.1156、**2396: 0.11556**。
  - 訓練損失はエポック 2 で約 0.09 まで下がった。
  - 検証損失は 300 更新ほど横ばいのあと、学習率が下がるにつれて再び下がった。R7 の言う上昇には
    当たらず、ユーザーは最後まで流すことを選んだ。
  - `TCheckpoints` は最新の 3 つのほかに、検証損失が最も低いものを残す。ディスクにあるのは
    2000、2250、2396。

**M5 の実測（2026-12-08〜12-09**、ハーネスの所有者、`samples/qwen-lora/work/m5/`、git の対象外）。
**思考オンで 8.17 の採用規則を満たし、ユーザーは `ckpt-00002396` を採用した（2026-12-09）。**
配置は `qwen3.8-27b-80k-pascal`。Q8_0 の結合で、`num_ctx` は 81920。
- **結合と 8.15 の確認。** 2396 を Q4 の blob に `qlora_merge` で結合すると、20.1 GB のファイルになる。
  確認はカード上で `m5check --gpu 40` を使い、検証セットで行った。
  - 利得：損失はベース 0.2501、アダプタ付き 0.11556、結合後 0.11559。利得の 0.9998 が残る（下限 0.90）。
  - **忠実度でキューが止まった。** 下限の基準（ゼロのアダプタを結合した Z と、ベースとの平均 |差| の最大）は
    0.0742。|A − M| の平均の最大は 0.520 で、比は 7.0（上限 1.5）。最も悪いのは text-ja で、
    数字の続きを当てる、ロジットが拮抗したプロンプト。
  - 原因は Q8_0 による W0 + D の丸めで、結合のコードではない。
    - 結合した 208 個のテンソルは、`m5tensors` で計算し直した Q8_0(W0 + D) とバイト単位ですべて一致する。
    - 丸めの雑音は |D| の約 30 %（フロベニウスノルム）。|D| は |W0| の 1.5〜2 %。
    - 208 個を F16 にした試験の結合（`m5merge16`、26.8 GB）では比が 0.66 になる。このとき text-ja は
      アダプタによるずれの 0.98 を保つ（Q8_0 では 0.66〜0.72）。
  - ユーザーは Q8_0 の結合を受け入れた（2026-12-09）。F16 のファイルは、実用になる文脈の長さではカードに載らない。
- **H45 は 80k で成り立つ。** Ollama 0.40.13 は Q8_0 の結合を取り込み、テキスト、画像、ツール呼び出しが通る。
  文脈 128k では GPU に載るのは 66 層中 58 層だけで（元のモデルは 66 層すべて載る）、H45 の GPU の項目で
  キューが止まった。96k では 5 % が CPU で動く。**80k（81920）ではすべて GPU で動き、24 GB。**
  ユーザーの決定：80k で配置する。
- **Ollama での実行時 LoRA は閉じた。** Ollama 0.40.13 は LoRA アダプタ付きのモデルを新たに作れない。
  同梱の `llama-server` は今も `--lora` を受け付ける。宿題（ユーザー、2026-12-09）：`lora.ot` を
  llama.cpp の LoRA 用 GGUF に書き出すツール（HANDOFF）。
- **学習後の評価。** 基準の評価と同じ設定（920 件の回答）で、`qlora_eval --speed-ratio 0.875`。
  方言ごとの合格数は 80 件中、検証済みの合計は 320 件中：

  | 列 | オン・前 | オン・後 | オフ・前 | オフ・後 |
  |---|---|---|---|---|
  | objfpc | 34 | 38 | 24 | 29 |
  | FPC `delphi` | 35 | 37 | 20 | 34 |
  | Unleashed | 22 | 46 | 16 | 41 |
  | Oxygene | 3 | 39 | 0 | 39 |
  | **検証済みの合計** | **94（29 %）** | **160（50 %）** | 60（19 %） | 143（45 %） |
  | Delphi（近似） | 27 | 42 | 23 | 41 |
  | tool-call / 20 | 20 | 20 | 20 | 19 |

  - 思考オン：合計が上がり、反転は上り 93、下り 27（p < 0.0001）。下がった方言はなく、tool-call の
    確認も落ちず、H49 も成り立つ。**採用。**
  - 思考オフも同じくらい良くなった（0.188 → 0.447）。ただし tool-call の確認で 1 件落ちた。
    tool-09 の種 1 で、「Web 検索のツールがない」と答えた。規則の判定は「否」だが、思考オフは報告するだけ。
- **H49 は成り立つ。** HumanEval の回答で、中央値は 41.5 → 37.4 トークン/秒（全体 40.2 → 35.1）。
  比は 0.875 で、基準は 0.70。MTP のドラフトの採択率は 0.795 から 0.689 に下がった（ジャーナル、
  ドラフトのトークン数で重み付け）。ドラフトのヘッド `blk.64` は適応させていないため（R10）。
- **Python（ユーザーの要求）。** HumanEval の 164 問を種 1 と 2 で、思考オン、podman の中で判定した。
  - 前 326/328、後 322/328。反転は上り 0、下り 4。正確な符号検定で p = 0.125。
  - 4 件はどれも本物の誤り。HumanEval/4 の種 2 は存在しない `math.fmean` を呼んだ。/93 は 2 つの種とも
    論理の誤り。/118 の種 2 は添字が範囲外。
  - 有意ではない。ユーザーはこれを承知で 2396 を採用した（2026-12-09）。チェックポイント 2000 はディスクに残す。
- **ハーネスの所有者の道具を 2 つ直した。**
  - `m5check --gpu` は、`index_select` の前に対数確率を CPU に移す。
  - HumanEval の判定（`work/m5/humaneval/judge.bb`）は、学習後に落ちた問題を対比較から外していた。
    真偽値のマップそのもので絞り込んでいたため。直して判定し直した。最初の報告では下りが 0 件と出ていた。
- **`llama-server` での実行時 LoRA（T23、2026-12-09）。** `qlora_export` はアダプタを llama.cpp の
  LoRA アダプタ GGUF に書き出す（A と B は fp32、`adapter.lora.alpha` = スケール × ランク）。2396 では
  アダプタ 208 個、テンソル 416 個、158 MB で、6 秒。リハーサル用モデルでの T23 の ITa は 6/6 OK で、
  アダプタ付きの Pascal の順伝播との差は 0.0017（上限 0.02）。27B の確認（`work/m5/lora/`）は、
  同梱の `llama-server` を Ollama と同じ引数（MTP のドラフト、mmproj、flash attention auto）で動かした。
  - **Q4 の blob に `--lora` を付けると 128k で載る。** 66 層すべてがカードに載り（16 GB のうち約 12.5 / 13.3 GB）、
    MTP のドラフトと mmproj も一緒に載る。
  - アダプタ付きの Pascal の順伝播（A、bf16）との上位 10 個の平均 |差|：アダプタ 0.081（最大 0.357、text-ja）、
    Q8_0 の結合 0.101（最大 1.017、text-ja）。枠組み自体の誤差（ベースのサーバーと Pascal のベース）は
    0.075（最大 0.327）。アダプタのファイルは枠組みの誤差の水準で、text-ja の外れはほぼ消えた。
  - 生成速度（貪欲、400 トークン、3 プロンプト）：アダプタ 32〜37 トークン/秒、結合 32〜37、ベース 32〜43。
    ドラフトの採択率は結合とほぼ同じ。
  - Ollama の外で動かすには環境の設定が 3 つ要る。同梱の `llama-server` は ROCm のバックエンドを自分では読み込まず、
    同梱の rocBLAS / hipBLASLt にはアダプタの F32 の積に使う gfx1201 のカーネルがないため
    （`MUL_MAT failed`、`no kernel image`）。
    `GGML_BACKEND_PATH=/usr/local/lib/ollama/rocm_v7_2/libggml-hip.so`、`LD_LIBRARY_PATH` は
    `libtorch-rocm/lib` を先頭に、次に同梱の `rocm_v7_2` とその親。iGPU を外すために `--device ROCm0,ROCm1`。
    Ollama 自体はアダプタを扱えない（0.40.13）。

H43 の詳細。基準：同じ GGUF に対して手で起動した同梱の `llama-server`（`/completion`、
`n_predict` 1、`n_probs` 20）。プロンプトは 24 個で、長さは 1、2、5、63、64、65、130、
約 600 トークン（1 トークン：注意が効かず、デルタ則は1ステップ。64 ± 1：チャンクの
境界）。JSONL のファイルに保存して、取るのは一度で済ませる。合格（リハーサル用モデル、
CPU の fp32）：すべてのプロンプトで第1候補のトークンが同じで、基準の上位 10 個での
差が絶対値で 0.02 以下。合格（27B、GPU の bf16）：0.15 以下。かつ、基準の第1候補と
第2候補の差が 0.5 を超えるところでは第1候補が同じ。しきい値は、測る前に決めた
*見積もり*である。リハーサル用モデルが合格して 27B だけが外れた場合は、精度の問題
なので、ユーザーに相談する（8.19）。

### 8.12 サンプルの場所とユニット

サンプルは、リポジトリの中の独立した SDLC のプロジェクトにする：

```
samples/qwen-lora/
  AGENTS.md  .sdlc/config.edn        SDLC の規約とゲート（ハーネスの雛形から）
  docs/external-design/ system-flow/ detailed-design/ program-flow/ defects.md
  src/                               下記のユニットとプログラム
  tests/ut/ ita/ itb/ st/            ケースとテスト
  test-results/
  data-spec/                         データ仕様（8.16）。Opus/Sonnet が書く
  eval/tasks/<方言>/NNN/             取り分けた評価の課題（8.17）
  eval/regress/                      Pascal 以外の課題と、ツール呼び出しの確認
  README.md  README_jp.md            各段階の実行のしかた
  work/                              Git 管理外：データセット、トークンのキャッシュ、チェックポイント、GGUF、結果
```

すべて Pascal で書く（`{$mode objfpc}{$H+}`、FPC 3.2.2）。HTTP のエンドポイントや
コンパイラを呼ぶ道具も同じである（`fphttpclient`、`fpjson`、`process`）。bash は1行の
ラッパーだけに使う。ツールチェーンを1つにすれば、カバレッジの計測も、Qwen に読ませる
スキルも1組で済む。ユニットは、テストに何が要るかで3つに分かれる：

| ユニット | 役割 | 必要なもの |
|---|---|---|
| `GgufFile` | ヘッダ、メタデータ、テンソル一覧を読む。テンソルのバイト列を読む。GGUF を書く（メタデータ部はバイト列のまま写し、一覧とオフセットは作り直す。アライメント 32） | Pascal のみ |
| `GgufQuant` | スカラーの基準実装：Q4_K、Q6_K、Q8_0、F16 の逆量子化。Q8_0 の量子化（`roundf`、つまり 0.5 はゼロから遠い側に丸める。スケールは fp16 で持つ） | Pascal のみ |
| `QwenTokenizer` | メタデータから作るバイト単位の BPE。`qwen35` の前処理のスキャナ。特殊トークン。エンコードとデコード | Pascal のみ |
| `QwenChat` | system / user / assistant のターンを、思考あり・なしでレンダリングする。損失を掛けるトークンの範囲を返す | Pascal のみ |
| `DialectVerify` | ソースの方言を判定する。その方言のコンパイラでコンパイルして実行する。結果を分類する（8.16） | Pascal のみ + コンパイラ |
| `GgufQuantT` | 同じ逆量子化と Q8_0 の量子化を、テンソル演算で。どのデバイスでも動く | Tch |
| `QwenConfig` | メタデータからのハイパーパラメータ。ブロックの種類。デバイスの割り当て | Tch |
| `PackedLinear` | 詰めたままデバイスに置く行列。呼び出しのたびに計算用の dtype に逆量子化する。LoRA の組を付けられる | Tch |
| `Lora` | `TLoraPair`、`TLoraSet`：パラメータ、初期化、名前付け、保存と読み込み、マージ用の取り出し（8.13） | TchNN |
| `DeltaRule` | ゲート付きデルタ則：トークンごとの基準実装と、チャンク形式 | Tch |
| `QwenBlocks` | RMS 正規化、RoPE、線形ブロック、全注意ブロック、FFN | Tch |
| `QwenModel` | 埋め込みの行、ステージの並び、ヘッド。トークン列に対するロジット | Tch |
| `Recompute` | ブロック単位の逆伝播。Qwen に依存しない（8.14） | Tch |
| `LoraOptim` | 状態を `TVarStore` に持つ AdamW、スケジュール、複数のストアにまたがる全体ノルムのクリップ（8.14） | TchNN |
| `TrainData` | JSONL のレコード → レンダリングした文 → トークン（キャッシュする）。長さ別のバケット。損失のマスク付きのバッチ | Pascal + Tch |
| `Checkpoint` | アダプタ、オプティマイザの状態、実行の状態を、アトミックに保存・復元する | TchNN |
| `GgufMerge` | D3：マージ、量子化、書き出し（8.15） | Tch |
| `LoraExport` | アダプタを llama.cpp の LoRA アダプタ GGUF に書き出す（T23、M5 の後） | Tch |

プログラム（どれもユニットの上の薄い `program`）：`qlora_inspect`（メタデータと
テンソル一覧の表示）、`qlora_tokenize`、`qlora_logprobs`（H43）、`qlora_verify`
（コンパイル・実行のフィルタ）、`qlora_dataset`（フィルタ、重複の除去、分割、カード）、
`qlora_train`、`qlora_merge`、`qlora_eval`、`qlora_export`（M5 の後）。

モデルのファイルが要るテストは、そのパスを環境変数から読み、無ければスキップする。CI は、
Pascal だけの組を `no-libtorch` のジョブで、テンソルの組を乱数の小さなモデルを使って
`libtorch-cpu` のジョブで動かす。モデルのデータも、生成した学習データもコミットしない。

`Recompute` と `PackedLinear` は Qwen を参照せずに書く。後でライブラリに移せるように
するためである。移すこと自体は、この作業に含めない。

### 8.13 LoRA の層

対象（決定）：注意側の射影7種類。幹の 64 ブロックすべて。`blk.64` には触れない。

| ブロックの種類 | テンソル | 入力 → 出力 |
|---|---|---|
| 線形（48 個） | `attn_qkv`、`attn_gate`、`ssm_out` | 5120 → 10240、5120 → 6144、6144 → 5120 |
| 全注意（16 個） | `attn_q`、`attn_k`、`attn_v`、`attn_output` | 5120 → 12288、5120 → 1024（2つ）、6144 → 5120 |

テンソル 208 個、重み 7.214 B。ランク 16 で学習するパラメータは 39.58 M、そのうち
36/28 の振り分けで GPU 0 に載るのは 22.27 M である（テンソル一覧からの*計算*。関門の
H42 もこの組で測った）。最初の実行でアダプタを足さないもの：FFN の行列（足せば
パラメータがさらに 69 M 増え、マージ済みのファイルが 8 GB 大きくなる）、
`ssm_alpha` と `ssm_beta`（ごく小さい）、正規化、畳み込み、`token_embd`、`output`。

| 設定 | 値 | 備考 |
|---|---|---|
| ランク `r` | 16 | 関門で測ったとおり |
| スケール `s = alpha / r` | 2（alpha 32） | 出発点の値。よくある設定の*記憶*。M2 で調整する |
| 初期化 | `A` は Kaiming の一様分布、`B` はゼロ | アダプタを付けた直後のモデルが、土台と同じになるように |
| パラメータの dtype | fp32 | 勾配とオプティマイザの状態も fp32 |
| 計算の dtype | GPU では bf16（H40）、CPU では fp32 | `A` と `B` は呼び出しのたびに型を変える。その変換は autograd が追う |
| ドロップアウト | なし | 8.14 の2回の順方向が、同じ関数を計算しなければならない |

アダプタを付けた射影の順方向。`x` は計算の dtype：
`y = x·Wᵀ + s · ((x·Aᵀ)·Bᵀ)`。`A` は [r, 入力]、`B` は [出力, r]。`W` は呼び出しの
たびに逆量子化するもので、計算グラフの葉には入らない。

`TchNN` の言葉では：`TVarStore` はデバイスを1つしか持たないので、**デバイスごとに
ストアを1つ**置く。どのストアに入るかは、ブロックとデバイスの対応で決まる。名前は
GGUF に合わせる：パスは `blk` / `<n>` / `<テンソル>`、変数は `lora_a` と `lora_b`
（完全な名前は `blk.12.attn_qkv.lora_a`）。

```pascal
type
  TLoraPair = class
    constructor Create(const P: TVarPath; InDim, OutDim, Rank: Int64; Scale: Double);
    function Delta(const X: TTensor; ComputeKind: TKind): TTensor;  // s·((x·Aᵀ)·Bᵀ)
    function MergedDelta: TTensor;                                  // s·B·A, fp32, for 8.15
  end;
  TPackedLinear = class
    constructor Create(const Packed: TTensor; QuantType: TGgufType;
      OutDim, InDim: Int64; Lora: TLoraPair = nil);
    function Forward(const X: TTensor; ComputeKind: TKind): TTensor;
  end;
```

MTP のヘッドは学習しない。学習のときには読み込みもしない。

**T12 で書いた形（ローカルセッション14、2026-11-23。
`samples/qwen-lora/tasks/T12-facts.md`）。** 上の素描は次のようになった。
`TLoraPair.Create(P, Name, InDim, OutDim, Rank, Scale)` は `lora_a` を ±1/√in の一様分布
（PyTorch の `kaiming_uniform_`、a = √5。よくある LoRA の実装と同じ）、`lora_b` をゼロで登録する。
`Delta(X)` は A と B を X の型に変換するので `ComputeKind` の引数は要らない（M2g の bf16 では
bf16 の活性を渡す）。`TPackedLinear` は T10 のコンストラクタのままで、プロパティ `Lora`
（所有しないペア。次元を確かめる）を持ち、`Forward(X)` が `Delta(X)` を足す。
`TLoraSet.Create(Rank, Scale)` はペアとデバイスごとの `TVarStore` を所有する。
`Add(Name, In, Out, Device)`、`Find`、`Pair`、`Stores`、`ParameterCount`。`Save` / `Load` は
CPU の一時ストアを通して tch のアーカイブ 1 つに書くので、ファイルはデバイスの割り当てに
よらない（ランクとスケールはチェックポイント T16 が持つ）。`TQwenBlock` に `Target(Name)`
（GGUF の名前で行列を返す）と `LoraTargets`（ブロックの種類ごとの上の名前）が加わり、
`TQwenModel.AttachLora(Set)` が幹の全ブロックの対象ごとにペアを 1 つ足して付ける。
リハーサル用 0.8B でランク 16：ペア 78、パラメータ 4 915 200（*測定*）。試作はリハーサル用
モデルで 8.18 の受け入れ条件を満たす。B = 0 では対数確率がアダプタなしとビット単位で同じ。
B が乱数のとき、アダプタ付きの順方向は W + s·B·A を入れた GGUF での素の順方向と 4.8e-5 以内。
ブロック単位の勾配はグラフ全体の勾配と一致する。

**T21 での実装（ローカルセッション 15、2026-11-25。
`samples/qwen-lora/tasks/T21-facts.md`）。** 上の計算の型：`TPackedLinear.Compute`
（既定は `kFloat`、または `kBFloat16`）は行列積だけを bf16 で行う — X と展開した重みを
bf16 にし、LoRA の差分は bf16 の X で計算し、和を fp32 に戻す。ほかはすべて R2 のとおり
fp32 のまま：残差、ノルム、RoPE、畳み込み、デルタ則、射影の外側の注意。**ヘッドは fp32 の
まま**：bf16 の logits は有効数字 3 桁しかなく（リハーサル用モデルで 0.0625 刻み、測定）、
ヘッドは `HeadChunk` 行ずつ展開するので fp32 の積でもメモリはほとんど増えない。
**M4 で変更（2026-12-06、ユーザー）：`kBFloat16` のときヘッドの積は fp16 で行う**（N と展開した
各チャンクを fp16 にし、logits は fp32 に戻す）。RX 9070 XT と 9060 XT では、ヘッドのチャンクの形の
fp32 の積が fp16 の約 30 倍遅い（6.7 ms と 0.22 ms、*測定*）。fp16 は仮数が 10 ビットあり、
リハーサル用モデルで logits の差は fp32 に対し 0.017（bf16 は 0.10）、27B の H43 は 0.160
（fp32 のヘッドでは 0.195）、ヘッドを持つカードは 2.2 GiB 軽くなる。学習の 1 ステップは速くならなかった
（どちらも 1 更新 57.5 秒）：ヘッドは律速ではなかった。fp32 の計算は変わらない。
`TQwenModel.Compute` はすべての幹の行列に設定する。`qlora_train` と `qlora_logprobs` は
`--compute fp32|bf16` を取る。`--split` と同じく実行の設定で、設定のハッシュには入らない
（チェックポイントはもう一方の型で再開できる）。fp32 の経路はビット単位で変わらない。
**`lora_a` は CPU で引いて**そのデバイスにコピーする（CPU では T12 と同じ値）。実行が
デバイスの割り当てに左右されない（M2g-a で GPU 自身の乱数生成器が別の出発点を与えると
わかった）。試作の CPU での測定、bf16 対 fp32：H43 の 27 プロンプトの logprobs は上位 10 で
0.19 以内（中央値 0.04）、top-1 は 27/27。学習 4 更新で相対 5.3e-3 以内。リハーサル用
モデルでも、bf16 の差は 1 つのプロンプト（130 トークンの Pascal）で 27B 向けの H43 の 0.15 を
すでに超える（0.188、自分の fp32 に対して）。この閾値は見積もりで、27B で外れたらユーザーに
諮る（8.11）。射影の間の活性は fp32 なので、27B のブロックのグラフは 8.3 の bf16 の
見積もりより大きい（未測定。M4 の煙試験で R5 を適用）。

### 8.14 ブロック単位の逆伝播、オプティマイザ、チェックポイント、1ステップ

**`Recompute`** — 再利用できる手続き。ステージとは、デバイスと順方向を持つものの
ことで、幹のブロック1個が1ステージになる。

```pascal
type
  TStage = class abstract
    function Device: TDevice; virtual; abstract;
    function Forward(const X: TTensor): TTensor; virtual; abstract;
  end;
  TStageArray = array of TStage;
  TSavedInputs = class            // one tensor per stage, on the host or on the stage's device
    constructor Create(OnHost: Boolean);
  end;

// Runs all stages under NoGrad, keeps every stage's input, returns the last output.
function RecomputeForward(const Stages: TStageArray; const X0: TTensor;
  Saved: TSavedInputs): TTensor;
// From dL/d(last output): per stage, last to first:
//   x := saved.detach + requires_grad;  y := Stage.Forward(x);
//   (y * g).sum.Backward;  g := x.grad;  free the graph.
// Parameter gradients accumulate in the stages' own leaves.
procedure RecomputeBackward(const Stages: TStageArray; Saved: TSavedInputs;
  const GradOut: TTensor);
```

テンソルがデバイスをまたぐのは、この2つのループの中の `&to` だけである。合格の条件：
小さなステージを8個積んだものについて、パラメータの勾配が、全体を通す普通の逆伝播
1回の勾配と一致する（CPU、fp64、1e-10）。

**実装（T13、ローカルセッション12）：** 入力の勾配も確かめられるよう、`RecomputeBackward` は dL/dX0 を
返す関数にした。8 段と 64 段（fp64、CPU）でグラフ全体の逆伝播とビット単位で一致し、fp32 のステージを
GPU 2枚に分けても fp64 との差は 3.8e-5 以内（実測）。

**ヘッド。** `h`（最後のステージの出力を、ヘッドのデバイスに移したもの）を葉にする。
出力行列は1ステップに一度、8192 行ずつ逆量子化する（関門で分かったこと）。損失は
256 位置ずつの区間で取る：`logits = rms(h の区間)·Woutᵀ` を計算の dtype で求めて
fp32 に変え、マスクが選ぶ位置の交差エントロピーを合計して、バッチのマスクの数で割る。
区間ごとの逆伝播が `h.grad` に足される。結果は損失と `dL/dh` である。

**バッチ。** 逆量子化には、長さに関係なく順方向1回あたり約 1 秒かかる（*実測*、8.8）。
そこで短いサンプルはまとめる：サンプルを長さ別のバケットに分け、1つのバッチには
2048 位置に収まるだけ入れて（`B · T_max ≤ 2048`）、右側をパディングする。モデルの
どの部分も因果的なので、末尾のパディングに注意のマスクは要らず、損失のマスクだけで
足りる。オプティマイザの更新1回には、バッチ2つ分（約 4096 位置）を累積する。

**損失のマスク。** assistant の回答と、それを閉じる `<|im_end|>` だけ。system や
user のターンにも、テンプレートの文にも掛けない。

**T15 で書いた形（ローカルセッション14、2026-11-24。
`samples/qwen-lora/tasks/T15-facts.md`）。** ユニット `TrainData`。データセットのファイルは
JSONL で、文字列のキー `id`、`dialect`、`prompt`、`answer`、`class` を持つ（検証の区分は T19 が
各レコードに書く。生の UTF-8 で書く。fpjson は非 ASCII の文字の `\u` エスケープを `?` に
変えるため。*測定済み*）。`TTrainSet.Create(Tok, File, Classes, MaxLen)` は指定した区分を
受け入れ、user + assistant を思考なしでレンダリングし（`EncodeTraining`。損失の範囲
`[LossFrom, LossTo)` は前後の空白を除いた回答とその `<|im_end|>`）、最大長を超えるサンプルを
除く。**トークンのキャッシュは作らない**：2000 トークンのサンプルの `EncodeTraining` は 4 ms
（*測定済み*）で、データセット v1 は数秒でトークン化できる。`EpochOrder` は (シード, エポック)
から SplitMix64 で作る Fisher–Yates の置換。`EpochBatches` はそれをプールに切り、各プールを
長さ順に並べ、件数 × 最長 ≤ 予算 まで貪欲にバッチを詰め、プールの中でバッチの順を混ぜる。
`SkipBatches` は T16 の位置から再開する。`BatchTensors` は `Ids`、1 つずらした `Targets`、
`Mask` を [B, T] で返す。リハーサル用のトークナイザで 42 レコードを使うと、予算 2048 で
1 バッチ平均 3.4 サンプル、パディングを含む位置の 96% が実際のトークン。**T17 への未決事項：**
`QwenModel` は 1 本の系列 `[T, H]` しか扱わない。バッチには B 回の順伝播（それぞれが
逆量子化の費用を払う。バッチはそれを分け合うためのものだった）か、バッチ対応のモデルが要る。
**ユーザーが決定（2026-11-24）：** T17 はバッチのサンプルを 1 件ずつ流す（勾配はバッチの中で
足し合わせ、損失はバッチのマスクの数で割る）。27B の速度が問題になれば、M4 の前にブロックに
バッチ次元を足す。

**思考の形式（最初の実行についての決定）。** 学習の文は思考なしの形式にする（回答の
前に `<think>\n\n</think>\n\n`）。Mistral のサンプルには Qwen の流儀の推論が無く、
作って入れれば、Qwen に生成器と同じ考え方を教えることになるからである。代償は、
Hermes がこのモデルを動かすやり方（思考あり）との食い違いである。評価では両方の
モードを測る（8.17）。推論の文を入れるのは、2回目の実行の候補とする。
2026-11-17 にユーザーが確認した。

**推論の文：懸念点**（最初の実行に入れない理由）：
- **文体が合わない。** Mistral Large 3 は Qwen の意味での推論モデルではない。それが書く
  推論は、別のモデルの口調の説明になる。それで Qwen の `<think>` の部分を学習すると、
  Pascal に限らず、Qwen が今している推論を損なうおそれがある。
- **検証できない。** コンパイルと実行のふるいはコードを確かめるが、推論は確かめない。
  正しいコードの上の誤った理由づけが、正しいものとして学習される。
- **長さ。** 推論はサンプルあたりのトークン数を何倍にもし、T ≤ 2048 の枠と学習時間（8.6）
  を圧迫する。
- **テンプレートの罠。** Ollama は GGUF のテンプレートではなく、自前の `qwen3.8`
  レンダラで描画する（8.10）。複数ターンで過去の `<think>` をどう落とすかを正確に
  再現してからでないと、推論は学習できない。
- **2回目の実行のためのよりよい出どころ：** Qwen 自身の推論のうち、最終的なコードが
  ふるいを通ったものだけを残す（棄却サンプリング）。文体が保たれ、結果も検証される。**2026-11-17 にユーザーが決定：** 2回目の
  実行の推論の文は、この方法でだけ入れる。

**`LoraOptim`。** `TOptimizer` は状態を保存できない。1日かかる実行は、中断に
耐えなければならない。そこでサンプルは自前の AdamW を持つ：2つのモーメントは、
デバイスごとの2つ目の `TVarStore` に、学習しない変数として置く（`Save` で保存できる）。
更新は NoGrad の下のテンソル式3つである。出発点の値（よくある設定の*記憶*。M2 で
調整する）：学習率 1e-4、ベータ 0.9 / 0.999、重み減衰 0.01、ウォームアップは更新
50 回、コサインで 10 % まで下げる、全体ノルムのクリップは 1.0 で、2つのストアを通して
計算する。合格の条件：小さな問題での 20 ステップが、`TOptimizer.AdamW` と 1e-6 の
範囲で一致する。

**実装（T14、ローカルセッション12）：** `TLoraAdamW.Step(LR)` は、その更新の学習率を受け取る
（`ScheduleLR` で、最適化器の外で求める）。モーメントは、パラメータのストアごとに1つの `TVarStore`
の `m.<j>` / `v.<j>`。実測：20 回の更新が `TOptimizer.AdamW` と fp32 で 1.2e-7、fp64 で 1e-15 以内で
一致し、クリップとスケジュールを使っても同じ。保存・読み込み・再開は、中断しない場合と完全に一致する。

**`Checkpoint`。** 更新 50 回ごとと、各エポックの終わりに保存する：デバイスごとの
アダプタとモーメント（`.ot`）、それに `state.json`（更新の回数、エポック、
シャッフルした順の中の位置、シード、スケジュールの位置、設定のハッシュ、土台の GGUF の
sha256 の名前、検証損失）。一時的な名前で書いてから名前を変える。直近の3つと、検証損失が
最良のものを残す。合格の条件：CPU で、更新 10 回を続けて行った結果と、5 回 + 再開 +
5 回の結果が、パラメータまで完全に同じになる。

**T16 で書いた形（ローカルセッション14、2026-11-23。
`samples/qwen-lora/tasks/T16-facts.md`）。** `TCheckpoints.Create(Root, Keep)`。
`Save(State, Set, Optim)` は `<root>/ckpt-<更新回数 8 桁>/`（`state.json`、`lora.ot`、
`moments.ot`）を `tmp-ckpt-<更新回数>/` に書いてから名前を変え、直近の `Keep` 個と検証損失が
最良のものを残す。`Load(Dir, Set, Optim)` はアダプタ、モーメント、`StepCount` を戻し、
`TRunState` を返す。ほかに `List`、`Latest`、`Best`、`qlora_merge` 用の `ReadRunState(Dir)`。
モーメントはアダプタと同じく CPU 上のストアを通して**変数名で**保存する（`<変数>.adam_m`、
`.adam_v`）ので、チェックポイントはデバイスの割り当てに依存しない。T14 のモーメントの
ストアはデバイスのストア内の位置で番号が付いており、ストアごとのファイルを別の分割で
再開すると別の行列のモーメントを読み込み、形が同じところでは黙って誤る。`state.json` は
更新回数、エポック、位置、シード、ランク、スケール、設定のハッシュ、土台の sha256
（どちらも表示可能な ASCII で、T17 が計算する）と検証損失（有限でなければ `null`）を持つ。
`Load` はランクやスケールが違えば拒否する。スケジュールの位置は更新回数そのもの。
試作はリハーサル用モデルで、更新 10 回を続けた結果と、5 回 + 保存 + 新しいプロセスでの
再開 + 5 回の結果が、アダプタ、モーメント、損失までビット単位で一致した。

**1ステップ**（UML 10 にも図がある）：

1. バッチ → トークン ID とマスク。埋め込みは、その ID の行だけを逆量子化する。
2. 64 ステージに `RecomputeForward`（GPU 0 に 36、GPU 1 に 28）。入力はホストの
   メモリに保存する。
3. ヘッド：GPU 1 で損失と `dL/dh`。
4. `RecomputeBackward`。GPU 1、次に GPU 0。
5. バッチ2つごとに：クリップ、両方のストアで AdamW の更新、勾配をゼロにする。損失、
   毎秒のトークン数、VRAM のピーク（`/sys/class/drm/card*/device/mem_info_vram_used`
   から）を記録する。時期が来ていればチェックポイント。損失が有限でなければ止まる。

計画の数値（関門の毎秒 167〜172 トークンからの*計算*。実データ、RoPE、更新の分だけ
遅くなる）：5 方言 × 1000 サンプル × 約 850 位置 = 1エポック 4.25 M 位置で、約 7 時間。
3エポックで 21〜25 時間。（Oxygene を学習から外す予定だった間は 4 方言、3.4 M 位置、
17〜20 時間だった。2026-11-22 から Oxygene も入る。8.16。T17 の「1 回の順伝播で
1 サンプル」は、27B ではサンプルごとに逆量子化の時間が加わる。まだ測っていない。）

**T17 で書いた形（ローカルセッション14、2026-11-24。
`samples/qwen-lora/tasks/T17-facts.md`）。** ユニット `TrainStep`（`SampleLossBackward`：幹は
ブロック単位、ヘッドは損失の行だけを 256 行ずつ。各スライスは更新全体の損失トークン数で割る。
`SampleLoss` と `ValidationLoss` は勾配なし）と `TrainCli`（`qlora_train [options] MODEL TRAIN
OUTDIR`：決定どおり 1 回の順伝播で 1 サンプル。`--batches-per-update` は 2。スケジュールの総数は
エポックごとの合計。チェックポイントは `--ckpt-every` 回ごとと各エポックの終わりに検証損失つきで
保存し、エポックの終わりでは状態を次のエポックの始まりにする。`--resume` は設定（データファイルと
設定の MD5）や土台が違えば拒否。有限でない損失では終了コード 3 で止まる。ログ `train-log.tsv` は
更新ごとに追記）。土台の sha256 は計算しない（標準の FPC 3.2.2 に sha256 がない）：
`--base-sha256` か Ollama の blob の名前から取る。リハーサル用モデルの CPU で*測定*：1 サンプルは
約 2 秒 + 1 トークンあたり 6.4 ms（2 秒は逆量子化で、順伝播と再計算で 2 回払う）。短い 8 サンプルを
学習率 1e-3 で、8 回の更新で 3.40 から 0.30 へ。最良の検証損失は土台の 0.745 倍。1 プロセスでの
更新 4 回と、2 回 + 新しいプロセスでの再開 + 2 回がビット単位で一致。

### 8.15 D3 の書き出し

`qlora_merge <base.gguf> <checkpoint> <out.gguf>`：

1. 土台のヘッダを読む。メタデータ部は**バイト列のまま**写す（最初の試みでは、どの
   キーも変えない。`general.file_type` は 15 のまま）。
2. テンソル一覧を、土台と同じ順で作り直す：アダプタを足すテンソルは型を Q8_0 にして
   新しい大きさにし、オフセットをアライメント 32 で計算し直す。
3. テンソルを順に処理する：変えないテンソルは1バイトずつそのまま写す。アダプタを足す
   テンソルは fp32 に逆量子化し、fp32 で `s·B·A` を足し、その和を Q8_0 に量子化する：
   32 要素のブロックごとに `d = max|x| / 127`、fp32 の `d` を使って
   `q = roundf(x / d)`、fp16 の `d` と int8 が 32 個の形で格納する（34 バイト。
   *ソースで確認*）。`roundf` は 0.5 をゼロから遠い側に丸める。Pascal の `Round` も
   `torch.round` も、そうは丸めない。

大きさ（*計算*）：208 個のテンソルは 4.39 GB から 7.67 GB に、ファイルは 16.81 GB から
**20.08 GB** になる。Ollama では、64k のコンテキストで今の 21 GB に対して、31.8 GB の
うち約 24.3 GB を使う。ディスクの空きは十分ある（*実測*）。fp32 にしたときの最大の
テンソルは 252 MB なので、マージは CPU で数分で終わる。

確認。この順に行う：
- **恒等：** アダプタの組を空にし、型も変えなければ、出力は土台とバイト単位で同じに
  なる（sha256 が同じ）。数値の話より前に、書き出しそのものを確かめる。
- **往復：** マージ済みのファイルを `GgufFile` で読み戻し、Q8_0 のテンソルを逆量子化
  すると、fp32 のマージ結果と Q8_0 の1段以内で一致する。
- **忠実さ（リハーサル用モデル）：** マージ済みのファイルに対する Pascal の順方向と、
  アダプタを付けた Pascal の順方向を比べる：H43 のプロンプトで、上位 10 個の対数確率の
  差の絶対値の平均が 0.05 以下。かつ、検証損失の改善の 90 % 以上が残る。
- **(H47)：** 同梱の `llama-server` が CPU でリハーサル用のマージ済みファイルを
  読み込み、同じしきい値で、アダプタを付けた Pascal の順方向と一致する。
- **(H45)、ユーザーが実行：** Modelfile から**新しい名前**で `ollama create` する。
  Modelfile には、今のモデルについて `ollama show --modelfile` が表示する内容を
  そのまま書く（*実測*：`FROM` が2行、`TEMPLATE {{ .Prompt }}`、`RENDERER qwen3.8`、
  `PARSER qwen3.5`、サンプリングのパラメータ、`draft_num_predict 4`、
  `num_ctx 65536`）。1行目の `FROM` はマージ済みのファイルを、2行目は
  `/usr/share/ollama/.ollama/models/blobs/` の下のプロジェクタの blob
  `sha256-ac3714bf…` を指す。成立の条件：64k のコンテキストでモデルが全部 GPU に載り、
  テキストのプロンプトと画像のプロンプトに答え、正しい形のツール呼び出しを出し、MTP の
  ヘッドでドラフトする。元のモデルは入れたままにする。それがロールバック先であり、
  以後のすべての比較の「前」になる。

**T18 のプロトタイプでの実測（ローカルセッション 15、2026-11-25。
`samples/qwen-lora/work/proto/T18/`）。リハーサル用モデルと M2 出口のチェックポイント
（32 サンプル、更新 16）を使った：** 78 テンソルをマージし、532 MB が 629 MB になった。
CPU で数秒。恒等：sha256 が同じ。往復：最大でブロックの Q8_0 の 1 段の 0.63 倍。
32 サンプルでの損失の改善：土台 3.6152、アダプタ 0.0878、マージ後 0.0882 で、
**99.99 % が残る**。上のしきい値での忠実さ：H43 の 27 プロンプトで、上位 10 個の
|Δ 対数確率| の平均の最悪値が **0.318**（最大 0.494、top-1 が 1 件違う）で、外れた。
原因はマージではなく型の置き直しそのもの：B = 0 でマージしたファイル（Q4_K/Q5_K/Q6_K を
Q8_0 に量子化し直しただけで、アダプタの変化なし）がすでに土台から 0.243 離れている。
0.8B はそれだけ 8 ビットの雑音に敏感である（H43：`llama-server` の Q8_K の活性だけで
最大 1.8 動く）。**(H47) は成立：** 同梱の `llama-server` にマージ済みファイルの
全 F32 コピーを読ませたもの（`-ctk f32 -ctv f32 -fa off`）と、マージ済みファイルに対する
Pascal の順方向の差は最大 **1.3e-3**、top-1 は 27/27（H43 と同じ水準）。つまり upstream は
マージ済みの並びと Q8_0 のテンソルをサンプルと同じに読む。マージ済みファイルそのものでは
最大 1.74（平均 0.94）ずれるが、土台の Q4_K_M ファイルでも同じ（1.85、平均 0.85）で、
粗い確認にしかならない。

**決定（ユーザー、2026-11-25）：床を基準にする。** 忠実さの確認はこうする：アダプタを
付けた順方向に対するマージ済みファイルの |Δ| の平均の最悪値が、B = 0 でマージした
ファイルの土台に対する同じ値（型の置き直しの床。実測 0.318 / 0.243 = 1.31）の
**1.5 倍**以下で、かつ損失の改善の 90 % 以上が残る。**(H47)** は、マージ済みファイルの
F32 コピーに対する `llama-server` と、マージ済みファイルに対する Pascal の順方向の差が
0.02 以下で top-1 が同じこと（H43 のしきい値）で判定する。上の 0.05 は置き換える。
27B が型の置き直しにもっと鈍いかは M4 で測る。マージしたテンソルを F16 にする案
（アダプタにより近い）は採らなかった：27B のファイルが約 26.9 GB になり、64k の
コンテキストでの Ollama の 31.8 GB に近すぎる。

**M2 の Ollama への取り込みは成立（ユーザー、2026-11-25。Ollama 0.40.13）。**
コミット済みの `qlora_merge` で M2 終了条件のチェックポイントをマージしたもの（sha256
5f2f7cd2…、試作と同じバイト）と、土台の Q4_K_M ファイルを、1 行目の `FROM` だけが違う
同じ Modelfile から新しい名前（`qlora-m2`、`qlora-m2-base`）で `ollama create` した。
2 行目の `FROM` はリハーサル用のプロジェクタ、`RENDERER` と `PARSER` は `qwen3.5`、
temperature 0。どちらも GPU に全部載って答える。M2 終了条件の学習プロンプト 4 つ
（思考なし。各プロンプトに学習した答えが 8 つある）を渡すと、マージ済みのモデルはそのうち
1 つの先頭を再現する — Lora 271/271、Checkpoint 245/304、Recompute 140/274、
TrainData 22/304（8 つが混ざる）— が、土台はまったく再現しない（どれも 0）。つまり
Ollama は `general.file_type` を 15 のままにした Q8_0 の置き直しを受け入れる（小さな
モデルでは R9 は起きなかった）。プロジェクタの blob、ツール呼び出し、MTP のドラフトを
含む 27B の取り込み（H45 そのもの、H49）は M5 のまま。

### 8.16 データのパイプラインとデータ仕様

```
data-spec/（Opus/Sonnet、リポジトリ内）  ──►  Mistral Large 3（外部）
                                               生成、コンパイル、修復
        生の JSONL（リポジトリの外）  ◄────────┘
              │ qlora_verify   方言ごとにコンパイルして実行し、分類する
              │ qlora_dataset  重複の除去、漏れの検査、割り当て、分割、カード
              ▼
   work/dataset-v1/{train,valid}.jsonl + manifest.jsonl     （コミットしない）
   samples/qwen-lora/data-spec/dataset-v1.card.md           （コミットする：件数、ハッシュ、来歴）
```

**境界。** リポジトリの中に置くもの：この設計、仕様、道具、評価の課題、レコードの
スキーマ、データセットのカード。外に置くもの：生成したサンプル、トークンのキャッシュ、
チェックポイント、GGUF。Mistral の担当：仕様どおりのレコードを生成すること、納める前に
各サンプルを自分でコンパイルして実行すること、コンパイラのメッセージを使って修復する
こと、生成器の項目を埋めること。そのうえで、何を受け入れるかはリポジトリの道具が
独立に決める。「コンパイルが通る」という Mistral 自身の申告は、決して信用しない。

**本番 1 回目の生成器（2026-11-26 にユーザーが変更）。** 本番 1 回目は Mistral Large 3 ではなく、ローカルの
Qwen3.8 27B（128k、Ollama、思考なし）で生成する。上の図と段落は、設計の元の選択として Mistral のまま残す。
根拠は、同じ 100 ジョブでの試験生成（ローカルセッション16、例の元のジョブを除いた 89 ジョブ）:

| 生成器 | 受け入れ（89 ジョブ） | objfpc | fpc-delphi | unleashed | delphi | oxygene |
|---|---|---|---|---|---|---|
| Mistral Large 3、spec-v3 | 57 % | 61 % | 83 % | 24 % | 56 % | 61 % |
| Qwen3.8 27B、spec-v3 | 40 % | 44 % | 78 % | 0 % | 72 % | 6 % |
| Qwen3.8 27B、spec-v4（few-shot） | 53 % | 72 % | 61 % | 35 % | 56 % | 39 % |

- **few-shot（spec-v4）。** ドライバは各ジョブの前に、同じ方言のやり取りを 2〜3 件
  `data-spec/fewshot.jsonl` から置く。中身は、Mistral Large 3 が試験生成 2 と 3 で書き、検査器が受け入れた回答。
  ハーネス担当が、タグがコードと合っていて説明に修正の跡がないものを選び、編集はしていない。
  Claude が書いた例は渡さない（データ規則、8.7）。例の元のジョブは試験生成の比較から外した。
  近似コピーの検査（4 行の窓の共有）では、それ以外に写しは見つからなかった。
- **影響。** Bedrock の費用はかからない。その代わり GPU が数日ふさがり（ワーカー 2 で 1 ジョブ約 46 秒）、
  その間 Hermes は Qwen を使えない。本番 1 回目は、自分で生成し検査器で選別したデータになる
  （思考テキストなしの rejection sampling）。これは 8.7 で 2 回目の予定だったもの。
  思考の形式は思考なしのまま（Qwen の回答は思考オフで作った）。
  データカードには、レコードごとの生成器（`generator.model`、`version` = Ollama の digest、`fewshot`）と、
  few-shot の例が Mistral の出力であることを記す。
- **計画。** `plan objfpc=1600,fpc-delphi=1800,unleashed=3000,delphi=2100,oxygene=3000 work/gen/v1 3`、
  `run work/gen/v1 VERIFY "" 2 900`（fix 以外の採用が 900 件に達した方言は止まる。
  `work/gen/v1/run.sh` で再開できる）。2026-11-26 06:56 に開始。
- **枠（2026-11-27 にユーザーが決定）。** 1,218 ジョブの時点で、採用されたレコードは偏っていた。fix が採用の 31 %
  （仕様は 15 %）、unit が 6 %、convert が 7 %（仕様はどちらも 10 %）。Oxygene の話題は 0 件（games、13 ジョブ）から
  12 件（dates）まで開いていた。ユーザーは、偏りをなくした上で各方言 900 件にすることを求めた。それ以降、TARGET を
  付けた `run` は、ジョブの方言で次の 2 つの枠がどちらも空いているときだけ、そのジョブを渡す。
  - タスク種別：TARGET を write、extend、convert、unit に 50/15/10/10 で配分する（900 なら 532/158/105/105。
    fix のレコードはこれとは別に加わり、`qlora_dataset` で 15 % に削る）。
  - 話題：1 話題あたりの採用は `GEN_TOPIC_SLACK`（1.2）× TARGET / 18 = 60 件まで。余裕を持たせるのは、
    生成器がめったに正解しない話題が足りなくても、方言全体を止めないため。得意な話題は上限で止まり、
    残りのジョブは苦手な話題に回る。

  渡さなかったジョブは実行しない。`gen.bb quota OUT TARGET` で、枠、合格率、足りなくなる見込みを表示する。
  `gen.bb plan-more COUNTS OUT SEED [TYPES]` でジョブを追加する。1,220 ジョブを追加した（objfpc は unit と
  extend を 120 件と混合を 300 件、Oxygene は混合を 800 件。seed は 11 と 12。元のリストは
  `jobs.edn.bak-20261127` に残した）。追加後、話題の上限の下での見込みは 963 件（Oxygene）〜 1,080 件（delphi）。
  Oxygene の games と matrices は 20 件未満にとどまる見込みで、データカードに話題ごとの件数を記す。
- **修正のヒント（2026-11-27 にユーザーが決定）。** Oxygene の games と matrices の失敗の多くは、生成器が修正を重ねても
  繰り返した少数の誤りだった。その大半は dialects.md にも書いてある。`interface` のない `implementation` 節
  （Oxygene の 259 ジョブ中 72 ジョブ、131 回の試行）、`result` という名前の変数、数値への `+=`、`base`、
  プロパティの `set` ブロック、ジェネリックな `T` の演算。これらのコンパイルエラーには、修正依頼に原因を説明する
  1 文を加えるようにした（`gen.bb` の `repair-hints`。単独の構文を含む説明文で、どれもコンパイラで確かめた。
  本番 1 回目の Oxygene のコンパイルエラーの 38 % がどれかに当たる）。失敗した games と matrices の 20 ジョブで
  試した（`work/gen/oxyhint`）。同じ誤りが戻ったのは、ヒントを付けた修正 18 回中 2 回で、ヒントなしでは 226 回中
  70 回だった。ただし合格ははっきりとは増えなかった。合格は 20 件中 5 件で、そのうち 4 件はヒントなしで通った
  （引き直すだけで約 5 分の 1 が通る）。プログラムに誤りがいくつも重なっていて、1 つ直すと次が出てくる。
  本番 1 回目では 2026-11-27 14:31 から有効にした。ログはヒントを付けた修正に印を付け（`hint`）、
  レコードはその回数を持つ（`generator.repair_hints`）ので、データカードで件数を分けて示せる。
- **Mistral と話題の例は、試したが使わない（2026-11-27 にユーザーが決定）。** 前回失敗した同じ 20 ジョブで、どれもヒントあり:

  | 生成器 | 合格 | games | matrices | ファイル構成の誤り（試行中） |
  |---|---|---|---|---|
  | Qwen | 5 / 20 | 3 | 2 | 10 / 72 |
  | Qwen、話題の例 2 件（Mistral が合格した games と matrices の回答） | 6 / 20 | 4 | 2 | 16 / 72 |
  | Mistral Large 3（Bedrock、$0.50） | 7 / 20 | 3 | 4 | 16 / 74 |

  20 ジョブでは差は偶然の範囲。Mistral も Oxygene の同じ誤りを繰り返すので、約 30 % の頭打ちは生成器ではなく、
  Oxygene でこれらの話題を書く難しさによる。話題の例があると、3 件の回答が例と 4 行の窓を 10〜15 個共有した
  （例なしでは 4〜5 個で、`Program` の決まった部分）。本番 1 回目は Qwen とヒントだけで続ける。残りの games と
  matrices のジョブ（約 380 件）で、各話題は 40〜50 件近くまで進む見込み。最後に足りなければ、Mistral で埋める
  （95 件で約 $7、ユーザーの承認が要る）か、データカードに記す。`gen.bb` には話題の例の仕組み
  （`fewshot OUT:ID@T1+T2`、`GEN_TOPIC_FEWSHOT=1` のときだけ使う）を残す。コミットした `fewshot.jsonl` には含めない。
  試験の出力（`work/gen/oxyhint`、`oxymistral`、`oxytopic`）は本番 1 回目のジョブ ID を使っており、データではない。

**公開（2026-11-17 にユーザーが決定）。** 受け入れたデータセットは、このリポジトリで
公開する。`qlora_dataset` は `train.jsonl`、`valid.jsonl`、`manifest.jsonl` を `work/` では
なく `samples/qwen-lora/data/dataset-v1/` に書く（コミットする。JSONL で数 MB）。生成器の
生の出力、捨てたレコード、トークンのキャッシュはリポジトリの外に置く。取り分けた評価の
課題と、Opus/Sonnet が書くその参照解もコミットする。これらは決して学習データにせず、
漏れの検査がデータセットから締め出す。コミットの前に、カードのハッシュを計算し直し、
追加するレコードに個人のパス、ホスト名、メールアドレスが無いかを走査する。

**仕様に書くこと**（指示と一覧である。**プログラムの例は載せない**。Claude が書いた
スキルの例を生成器に渡すこともしない）：

1. 目的。それと、サンプルは自己完結したコンソールプログラム1本（またはユニット1つと
   そのテストプログラム）で、出力が決定的であるという規則：入力なし、ネットワークなし、
   作業ディレクトリの外のファイルなし、GUI なし、時刻や時間に頼らない、5 秒以内。
2. レコードのスキーマ：`id`、`dialect`、`task_type`、`topic`、`features[]`、
   `language`（プロンプトの言語）、`prompt`、`answer`（ファイルごとに囲みのコード
   ブロックがちょうど1つある文）、`expected_stdout`、`generator`（モデル、バージョン、
   日付、プロンプトの ID、温度、修復の回数）。修復から作ったレコードでは、壊れた
   ソースとコンパイラのメッセージも持つ。
3. 方言ごとに：ソースが方言をどう宣言するか（検証器が見分けられるように）、使ってよい
   ライブラリ、ほかの方言と区別する**機能の一覧**。これは文章で書く。各レコードは、
   使った機能にタグを付ける。機能ごとに最低の件数を決める。
4. 課題の種類と、方言ごとの割り当て：説明から書く 50 %、与えたコードを拡張・変更する
   15 %、コンパイルエラーを直す 15 %、ほかの方言から変換する 10 %、ユニットとテスト
   プログラム 10 %。「コンパイルエラーを直す」のレコードは、Mistral 自身が失敗した
   試みから作る：壊れたソース、本物のコンパイラのメッセージ、修復したソース。
   メッセージは写さず、`qlora_verify` が再現する。
5. 題材の一覧（アルゴリズム、コンテナ、文字列、日付、構文解析、オブジェクトのモデル、
   ジェネリクス、数値計算、エラー処理、小さなシミュレーション、…）と、長さの分布：
   回答は 150〜1500 トークン、中央値は約 600。
6. プロンプトの言語：英語 90 %、日本語 10 %（パラメータ。2026-11-17 にユーザーが決定）。
   コメントと識別子は英語。
7. 禁止事項：既存のコードをそのまま再現しない、個人情報を入れない、方言を混ぜない、
   その方言の機能の一覧に無いものを使わない。
8. 生成の手順：バッチの大きさ、シード、修復は3回まで、納めるもの。

**データセット v1 の割り当て：** 方言ごとに、受け入れたレコード 1000 件。方言 ×
課題の種類の各マスの 5 % を `valid` に回す（損失の曲線にだけ使う）。

**フィルタ**（`qlora_verify`）。方言ごとに：

| 方言 | コンパイラとフラグ | 記録する区分 |
|---|---|---|
| `{$mode objfpc}` | 標準の FPC 3.2.2 | `compiled-run` |
| FPC の `{$mode delphi}` | 標準の FPC 3.2.2 | `compiled-run` |
| Unleashed Pascal | Unleashed の `fpc` | `compiled-run` |
| Delphi | Unleashed の `fpc` に `-Mdelphiunicode` と、無名関数・関数参照・インライン変数の modeswitch を足す。ドット付きのユニット名を FPC の名前に置き換えた写しをコンパイルする（`pascal-dialects` のスキルの方法） | `fpc-approx` |
| Oxygene | RemObjects Elements 14.0.0.3157。Earth の flatpak の中の EBuild で、`Echoes` を参照しない .NET Core（Echoes）の `.elements` プロジェクトをビルドし、`dotnet Bin/X.dll` で実行する（2026-11-22 に `pascal-oxygene` スキルの例で確認。フィルタの行は M3 で書く） | `compiled-run` |

レコードを受け入れる条件：ソースがエラーなしでコンパイルでき、制限時間の中で終了
コード 0 で終わり、`expected_stdout` とまったく同じものを出力する。検証器自身の
コンパイルログのハッシュ、コンパイラのバージョン、フラグを、マニフェストに書く。
コンパイルと実行は、新しい一時ディレクトリの中で、時間とメモリの制限を付けて行う。

**重複と漏れ**（`qlora_dataset`）：完全な重複は、正規化したソースのハッシュで見つける。
近似重複は、トークンの 5-gram の Jaccard 類似度が 0.5 以上のもの。比べる相手は、
データセットの中、**評価の課題すべてのプロンプトと参照解**、それに `pascal-dialects`
のスキルとこのリポジトリのスキルの例のファイルすべてである。その後、受け入れた
レコードをすべて `QwenTokenizer` **と** `llama-server` の両方でトークン化し、結果が
違えば落とす。これで、実際に学習に使うデータについては H46 が厳密に成り立つ。

**来歴。** マニフェストは、受け入れたレコード1件につき1行：ID、レコードの sha256、
生成器の項目、検証の区分とコンパイラ、仕様のバージョン。カードには、方言 × 課題の
種類 × 区分ごとの件数、落とした理由とその件数、歩留まり **(H48)**、ユーザーが述べた
生成器のライセンス（Mistral Large 3、Apache-2.0）、Claude が書いたレコードが1件も
無いことを書く。

**Oxygene：コンパイルして実行し、最初の実行に入れる（決定、2026-11-22）。**
データセットの凍結より前（M3 は未着手）にコンパイラが届いた。そのため 2026-11-17 に
決めた規則どおり、Oxygene もほかの方言と同じく検証し（上の表：EBuild でビルドし、
.NET Core で実行する）、そのレコードは `compiled-run` とする。最初の実行は 5 方言で
学習する。`static-only` のレコードは要らない。M3 でやること：Oxygene のフィルタの行を
書く。それで Oxygene の評価の課題の参照解を検証する。基準の評価に Oxygene を含める。
*（置き換えた規則。理由のために残す：Oxygene のレコードは静的にだけ検査し、
`static-only` として保管し、コンパイラが届くまで学習から外す予定だった。コンパイラ
なしでは間違ったサンプルを見つけられず、それで学習したモデルは生成器の誤りを写すから
である。学習の設定にある受け入れる区分の一覧（既定は `compiled-run` と `fpc-approx`）
はそのまま。）*

**リーク検査（T24、ローカルセッション 17、2026-12-10）。** `--leak-check` を付けると、フィルタは FPC 系の方言（objfpc、fpc-delphi、Unleashed、Unleashed のコンパイラで通す Delphi）を `-gh` でビルドし、`HEAPTRC=log=<out>/heaptrc.log` を付けて実行する。実行結果が `accepted` になるはずのとき、`N unfreed memory blocks` の N が 0 より大きければ新しい判定 `leak`（詳細は N）、レポートが無ければ `leak`（`no heap report`）。Oxygene は検査しない。レポートは必ずファイルに出す：`log=` が無いと heaptrc は標準エラーに書き、フィルタはそれを期待出力と比べてしまう。利用者の決定：リークしたレコードは不合格。検査はオプションで既定は無効なので、`qlora_eval`、`qlora_dataset` と M5 の数字は変わらない。`gen/gen.bb` は T24 から付けて渡し（`GEN_LEAK_CHECK=0` で無効）、`leak` には修復依頼を返す。fix レコードはこれまでどおりコンパイルエラーの修正だけ。実測：UT 821/821、行 100 %。ITa 8/8（オプションなしでは以前のフィルタと同一、T19 と T20 の ITa も変わらず）。devstral と Qwen の比較に使った objfpc 12 件では、`leak` は devstral の 00001（2 ブロック）だけ。

**flatpak の .NET での Oxygene の実行（T25、ローカルセッション 19、2026-12-13）。** 2026-12-12 にホストの dotnet が 10.0.15 → 10.0.16 に上がった。Elements の flatpak の EBuild はホストの参照パックでビルドし、`Bin/Ex.runtimeconfig.json` に 10.0.16 と書く。flatpak の実行環境は 10.0.15 で、.NET は低い版へは戻らないので、Oxygene のプログラムはすべて `run-error` 150 になった（M5 の数字は更新の前に判定したもの）。T25：実行の前に、フィルタがこのファイルのフレームワークの版 `A.B.C` をすべて `A.B.0` にする。すると .NET は flatpak にある `A.B` の最も新しいパッチ版へ繰り上げて起動する。プログラムはこれまでどおり flatpak の中で動かす（ホストの dotnet は使わない）。実測：UT 833/833、行 100 %。ITa 7/7（M5 の Oxygene の回答 159 件が M5 と同じ判定、FPC の結果行は `--leak-check` の有無とも同一、T19・T20・T22 の ITa）。T25 の `qlora_eval` で v1.2 のアダプタの回答を判定すると、Oxygene は一回限りの再判定と同じ（115/115）で、ベースも 3/80 に戻る。

**データセット v1.1（ローカルセッション 17、2026-12-10、利用者の決定）。** データセット v1（`data/dataset-v1`、5 419 件）を T24 のフィルタに `--leak-check` 付きでかけた。Oxygene 以外の 4 319 件のうち 444 件がリーク（objfpc 67、fpc-delphi 96、delphi 96、Unleashed 185）、5 件は heaptrc の下でだけ失敗（不正なポインタ操作 2、解放済みメモリの読み出し 2、終了コード 1 が 1）。いずれも繰り返し実行で安定。機能別の最高は Unleashed の `class`（56 %）と `match`（46 %）、objfpc の `fgl`（31 %）。読んだサンプルは本物のリーク（`Free` が一つもない）。v1.1（`data/dataset-v1.1`）は v1 からこの 449 件を除いたもの：4 970 件（train 4 723、valid 247）。v1 の分割をそのまま保つ（valid は v1 の valid の部分集合）。除いた id と判定は `excluded.tsv`。v1 は変えない：M4 はこれで学習した。Hugging Face で v1 と同じリポジトリに公開（利用者、2026-12-10）：`datasets/Tankoha/pascal-dialects-sft-v1` の既定の config が v1.1（`data/v1.1/`）、v1 は config `v1`（`data/v1/`）と git タグ `v1`。

**データセット v1.2（ローカルセッション 17、2026-12-11、利用者の依頼）。** v1.1 に、リーク検査で減った `unleashed.class` と `unleashed.match` を補う Unleashed のレコード 85 件（fix 以外 71、fix 14）を足したもの。ローカルの Qwen、Unleashed の修復ヒント、T24 のフィルタ（`--leak-check`）で生成。few-shot は v1 の match 用 few-shot のリークする例（unleashed-00221）を、リークしない生成レコード 2 件に差し替えたもの。例はすべてリーク検査を通る（Claude は例を書き換えていない）。class・match を指定した 90 ジョブ（パイロット 20、本番 70）で fix 以外 71 件が accepted。リークの修復は効いた（15 ジョブでリークを指摘し、12 件が次の回答で直った）。fix は v1 と同じく削る（Unleashed の fix を 15 % に：新しい 35 件のうち 14 件、MD5("v1fix:"id) の順）。新しいレコードは v1 の入力と一緒に `qlora_dataset` にかけた（同じバイナリ・評価ファイル・leak dir・seed、トークナイザの参照は追加分を足した）：85 件すべて受け入れ、旧レコードは v1 とちょうど同じ。v1.2（`data/dataset-v1.2`）：5 055 件（train 4 800、valid 255）。v1.1 のレコードと分割は変えず、新しいレコードはその実行の分割。Unleashed の fix 以外で `class` 50 → 111、`match` 49 → 91（v1 は 104 と 85）。Hugging Face で既定の config（`data/v1.2/`）として公開（利用者、2026-12-11）。v1.1 は config `v1.1` と git タグ `v1.1` になった。

**T22 での形（ローカルセッション 15、2026-11-25。
`samples/qwen-lora/tasks/T22-facts.md`）。** フィルタの表の Oxygene の行を
`DialectVerify`（T06）に入れた：ソースを `Program.pas` として .NET Core（Echoes）の
プロジェクト `Ex.elements`（`pascal-oxygene` スキルのもの）の隣にコピーし、
`flatpak run --command=/app/dotnet/dotnet com.remobjects.earth /app/earth/EBuild.dll Ex.elements`
でビルドし、同じ `dotnet` で `Bin/Ex.dll` を実行する。EBuild が 0 で終わり `.dll` が
あれば良し。クラスは `compiled-run`。作業ディレクトリはホームの下
（`~/.cache/qlora-verify/<n>`。flatpak の `/tmp` は別物）で、終わったら消す。
EBuild のエラー行（`E: …`）を詳細にし、作業ディレクトリのパスはそこから除く。
Oxygene のレコードは 1 ファイル（隣のユニットはコンパイルしない）：Oxygene のクラスと
そのテストプログラムは 1 つの namespace ファイルに入れる。測定：1 ファイルあたり約 0.9 秒
（ビルドと実行）。スキルの例 6 つは受け入れ。UT 108 行、行 100%、変異体 10 個が捕まる。
ITa 6/6。T19 の ITa も再実行し、その `x-oxygene` レコードは今はコンパイル・実行され、
仕込んだ出力違いで落ちる。

**T19 での形（ローカルセッション15、2026-11-25。
`samples/qwen-lora/tasks/T19-facts.md`）。** 2 つのユニットと薄いプログラム：
`DatasetFilter`（純粋：スキーマ、fenced block、正規化したソース、トークン、shingle、
Jaccard、振り分け）と `DatasetCli`（コマンドラインと実行）。`qlora_dataset [options]
RAW OUTDIR`。上で決めていなかったこと：
- 項目 2 のスキーマを決まった順に確かめる（文字列 `id`、5 つの名前の `dialect`、
  `write`・`extend`・`fix`・`convert`・`unit` の `task_type`、`topic`、`language`、
  `prompt`、`answer`、`expected_stdout`。配列 `features`。オブジェクト `generator`。
  fenced block が 1 つ以上）。プログラムのブロックはユニットでない最初のもの。ユニットは
  その横に自分の名前で書く。
- レコードごとに、最初に失敗した確認が理由になる。順番：スキーマ、プログラムのブロック、
  一意の id、ソースから検出した方言がレコードのものと同じ、評価タスクとのリーク（ソースと
  参照解、プロンプトとプロンプト）、例のファイルとのリーク、完全重複、近似重複（どちらも
  先に受け入れたレコードに対して）、トークナイザ、検証（いちばん遅いので最後）。
- ソースのハッシュは正規化したソース（コメントなし、文字列の外は小文字、空白はまとめる）の
  **MD5**：標準の FPC 3.2.2 に sha256 はない（T17 と同じ）。manifest に MD5 と書く。
- 近似重複とリーク：字句トークン（単語、数、1 文字）の 5-gram の FNV-1a 64 ハッシュの
  Jaccard が 0.5 以上。
- トークナイザの確認は、Pascal から呼ぶ代わりに `llama-server` の `/tokenize` で作った
  参照ファイルを読む（Babashka のスクリプト `tests/ita/T19/make-ref.bb`）。M3 では
  同じスクリプトで本物のデータセットの参照を作る。
- 受け入れは、検証器の `accepted` で区分が `compiled-run` か `fpc-approx`、かつ
  `expect-error:` の印がないこと（検証器は落とし穴のファイルを実行せずに受け入れるため）。
- valid の振り分け：方言 × タスク種別ごとに `<seed>:<id>` の MD5 の順に並べ、先頭の
  (n · percent + 50) div 100 件。
- **Oxygene のフィルタ行は T19 に含めない**：`DialectVerify`（T06）の変更として M3 で
  行う。それまで Oxygene のレコードは `static-only` で落ちる（`verify: static-ok`）。
試作での測定：UT 19 行、行カバレッジ 100%（191 + 356 行）、変異体 11 個が捕まる。
33 レコードの合成 raw セット（4 方言の正しい 16 件、仕込んだ欠陥 17 件）での ITa：
仕込んだものだけがちょうど落ち、振り分け・レコード・manifest・card はドライバの再計算と
一致し、2 回の実行はバイト単位で同じ、1 回 3 秒。

**fix レコードと重複（ユーザーの決定、2026-12-05）。** データセット v1 を最初に組んだとき、
fix レコード 809 件がすべて `duplicate: <元のレコード>` で落ちた。fix レコードの答えは
直したプログラムで、それは元のレコードのプログラムと同じだからである。完全な重複と
近い重複は、同じ組の中だけで探すことにした：fix レコードは先に合格した fix レコードと、
ほかのタスク種別はほかのタスク種別と比べる（UT-DatasetCli-110）。leak の検査は
これまでどおりすべてと比べる。

### 8.17 評価

**課題。** 取り分けた課題 200 個。方言ごとに 40 個（説明から書く 30、コンパイル
エラーを直す 5、変換 5）。それぞれが、プロンプト、期待する標準出力、その方言の
検証器が受け入れる参照解から成る。書くのは Opus/Sonnet で、学習データではなく、
生成器には決して見せず、8.16 の漏れの検査で守る。Oxygene の参照解も、ほかと同じく
そのコンパイラで検証する（8.16）。

**実行。** Ollama のチャットのエンドポイントを通す。つまり、配備したモデルが実際に
使うレンダラとパーサを通す。サンプリングのパラメータは配備時のもの。課題ごとに固定の
シード2つ。思考あり（Hermes がこのモデルを使うやり方）で1回、思考なし（学習した
形式）で1回。元のモデル（「前」）とマージ済みのモデル（「後」）で同じことをする。
回答の最初の囲みのコードブロックをソースとし、`DialectVerify` が判定する。
*見積もり*：モードごとに 400 回の生成で、思考ありではモデル1つにつき 2〜5 時間。

**報告。** モデルと思考のモードごとに：

| 列 | 内容 |
|---|---|
| `objfpc`、FPC の `delphi`、Unleashed、Oxygene | コンパイルの通過率と、実行の合格率（コンパイルが通り、動き、出力が完全に一致）。それぞれ 80 件中 |
| **検証済みの合計** | 上の4つを合わせたもの。320 件中。これを見出しの数値にする |
| Delphi（FPC による近似） | 同じ2つの率。別枠で報告し、近似であると明記する。合計には入れない |
| 対の入れ替わり | 列ごとに、不合格 → 合格になった課題と、合格 → 不合格になった課題 |
| 退行 | Pascal 以外の課題 20 個（シェル、ほかの言語、普通の質問）と、ツール呼び出しのプロンプト 10 個（返答がツール呼び出しとして解析できること） |
| 速さ | 同じプロンプトでの、毎秒のトークン数と、サーバのログにある MTP のドラフトの採用率 **(H49)** |

80 回の生成では、1つの方言の率の 95 % 区間は約 ±11 ポイント、320 件の合計では
約 ±5.5 ポイントである（*計算*）。方言ごとの数値は参考として示し、判断には合計と
入れ替わりを使う。

**採用の規則。** 思考ありで次のすべてが成り立てば、Pascal の作業では、マージ済みの
モデルを元のモデルの代わりに使う：検証済みの合計が上がる。入れ替わりが、5 % の正確な
符号検定で有意である。検証済みの方言のどれも 5 ポイントを超えて下がらない。
ツール呼び出しの確認で何も失わない。H49 が成り立つ。良くなるのが思考なしの系列だけの
場合は、その結果を報告し、どうするか（Pascal の課題では思考なしで使うか、推論の文を
入れて2回目の実行をするか）はユーザーが決める。（Oxygene は、「前」を測るより前の
2026-11-22 にコンパイラが届いたので、はじめから合計に入る。）

**T20 での実装（ローカルセッション 15、2026-11-25。
`samples/qwen-lora/tasks/T20-facts.md`）。** 2 つのユニットと薄いプログラム：
`EvalReport`（純粋な部分：列ごとの数、対の入れ替わり、正確な符号検定、採用の規則、
最初の囲みのブロック）と `EvalCli`（コマンドライン、課題、返答の判定、報告）。
`qlora_eval [options] TASKS BEFORE [AFTER] OUTDIR` が `results.tsv` と `report.md` を
書く。上で決めていなかったこと：
- **返答はプログラムの外で記録する**：Babashka のスクリプト（`tests/ita/T20/ask.bb`：
  Ollama の `/api/chat`、モデル自身のレンダラとパーサ、シード 1 と 2、思考ありと
  なし、ツール呼び出しの課題にはツール `get_weather`）が 1 行に 1 つの返答を書く。
  `qlora_eval` は記録したファイルを判定するので、生成をやり直さずに判定を繰り返せる。
  M3 と M5 ではユーザーが同じスクリプトを使う。
- 課題は 1 行に 1 つ：`id`、`dialect`（Pascal の方言か `regression`）、`prompt`、
  そして `expected_stdout`、または `check` が `tool-call` で `tool`、`contains` で `text`。
- Pascal の返答は、最初の閉じた囲みのブロックを課題の方言として検証する。ブロックが
  ないか、結果が `compile-error`、`static-ok`、`static-reject`、`skipped` のとき以外は
  コンパイルが通ったとする。`accepted` で、ブロックに `expect-error:` の印がなければ
  合格。退行の返答は、課題のツール名のツール呼び出しがあるか、内容がその文字列を
  そのまま含めば合格。
- 列：現れた方言ごと、`verified`（objfpc、fpc-delphi、unleashed、oxygene）、
  `tool-call`、`contains`。入れ替わりは、思考のモードごとに、2 つのモデルの返答を
  課題とシードで対にする。符号検定は正確な両側検定。
- 採用の規則は思考のモードごとに、条件ごとに 1 行、判定は `yes`、`no`、`undecided`
  （H49 を測っていない）。H49 の速さの比は入力（`--speed-ratio`）で、プログラムは
  測らない。空の系列は上がりも下がりもしない。
試作での測定：UT 16 行、行カバレッジ 100%（123 + 238 行）、変異体 13 個が捕まる。
4 方言の Pascal の課題 11 個と退行の課題 3 個に、`qlora-m2-base` と `qlora-m2`
（M2 のマージ済みリハーサル用モデル）の返答をそれぞれ 56 個記録した ITa：判定・表の行・
採用の行がすべてドライバの再計算と一致し、2 回の実行はバイト単位で同じ、1 回 5 秒。
0.8B のリハーサル用モデルは Pascal の課題に 1 つも合格せず、合格 14 個はすべて退行の確認。

### 8.18 Hermes の工程への引き渡し

タスクごとに：メインエージェント（T03 から GLM 5。T06、T01、T02 は Mistral Large 3）が、この設計の指定した節から外部設計と
IT ケースを書く。サブエージェント（T02 まで、および T14 からはローカルの Qwen3.8 27B。T05b3〜T13 は GLM 5）が、詳細設計、単体テスト、コードを書く。
ゲートは SDLC のハーネスのものである（単体のカバレッジ、全ケースの実施）。タスク
1つは、ユニット1つかプログラム1つで、64k のコンテキストに収まる大きさにする。
数値を扱うタスクには必ず基準がある。基準は、**先に、独立したタスクとして**書くか、
試験の対象のコードの外から持ってくる。

| | タスク | 依存 | 合格の条件（基準） |
|---|---|---|---|
| T01 | `GgufFile` の読み込み、`qlora_inspect` | — | リハーサル用モデルで：件数、データのオフセット、どのテンソルの終わりもファイルの中にあり、最後の終わりがファイルの大きさに等しい。型ごとのテンソルの数が、`llama-server` の読み込み時のログと同じ |
| T02 | `GgufQuant` のスカラーの逆量子化と Q8_0 の量子化 | — | 形式の定義から手で計算したブロック。Q8_0 の量子化 → 逆量子化が半段以内。0.5 はゼロから遠い側に丸まる |
| T03 | `GgufQuantT` | T02 | 型ごとに乱数の 512 ブロックで、T02 と完全に一致 |
| T04 | `GgufFile` の書き出し | T01 | リハーサル用モデルを恒等に写したものの sha256 が同じ |
| T05 | `QwenTokenizer`、`qlora_tokenize` | T01 | **H46**：5 方言すべての Pascal のソース、英語と日本語の文章、特殊トークンから成るコーパスで、`/tokenize` と行の 100 % が一致 |
| T06 | `DialectVerify`、`qlora_verify` | — | `pascal-dialects` の例と落とし穴のファイルを、そのスキル自身の検査スクリプトと同じに分類する |
| T07 | `QwenChat` | T05 | 12 個の会話で `/apply-template` と一致。後で、採取した Ollama のプロンプトとも |
| T08 | `DeltaRule`、トークンごと | — | 手で計算した2ステップの例。β = 0 なら状態はゼロのまま |
| T09 | `DeltaRule`、チャンク形式 | T08 | 長さ 1、63、64、65、200 で、T08 と 1e-5 の範囲で一致（fp32） |
| T10 | `PackedLinear`、`QwenBlocks`（正規化、RoPE、FFN、2種類のブロック） | T03、T09 | RoPE はスカラーのループと比べる。各ブロックは、小さな構成で、わざと遅く書いたスカラー版と比べる |
| T11 | `QwenModel`、`qlora_logprobs` | T05、T10 | リハーサル用モデルで **H43** |
| T12 | `Lora` | T10 | `B` がゼロなら出力は変わらない。`MergedDelta` が、積2つの形式と一致 |
| T13 | `Recompute` | — | 全体を通す逆伝播と勾配が一致 |
| T14 | `LoraOptim` | — | `TOptimizer.AdamW` と一致 |
| T15 | `TrainData` | T05、T07 | マスクが回答をちょうど覆う。バケットが位置の上限を守る |
| T16 | `Checkpoint` | T12、T14 | 再開が厳密に一致 |
| T17 | `qlora_train` | T11〜T16 | リハーサル用モデルで：32 サンプルに過学習できる。小さな実データで検証損失が下がる |
| T18 | `GgufMerge`、`qlora_merge` | T04、T12 | 8.15 の往復と忠実さの確認。**H47** |
| T19 | `qlora_dataset` | T05、T06 | 重複、漏れ、失敗を仕込んだ合成の生データで、仕込んだものだけを落とす |
| T20 | `qlora_eval` | T06 | リハーサル用モデルに対して：固定した返答の記録から、8.17 の報告を作る |
| T21 | bf16 の計算（`--compute`）、アダプタの初期値を CPU で引く（M2g で追加、2026-11-25） | T10、T12、T11、T17 | 既定の fp32 の出力が以前とバイト単位で同じ。CPU で bf16 の logprobs と学習が fp32 に近い。続いて 2 枚のカードで M2g-b |
| T22 | `DialectVerify` の Oxygene のフィルタ行（M3、2026-11-25） | T06 | ITa の Oxygene のファイルが仕込みどおり。T19 の ITa も Oxygene のレコードをコンパイル・実行して再実行 |
| T23 | `LoraExport`、`qlora_export`：アダプタを llama.cpp の LoRA アダプタ GGUF に書き出す（M5 の後、2026-12-09。外部設計とシステムフローはハーネスの所有者、残りは Sonnet のサブエージェント） | T01、T12、T16、T18 | 同梱の `llama-server` が読み込む。全 F32 のリハーサル用コピーに `--lora` を付けると、アダプタ付きの Pascal の順伝播と 0.02 以内で一致する |
| T24 | `DialectVerify` / `qlora_verify` のリーク検査 `--leak-check`（M5 の後、2026-12-10。外部設計、システムフロー、ITa はハーネスの所有者、残りは Sonnet のサブエージェント） | T06、T22 | オプションなしでは結果行が T24 前のフィルタと同一。付けると ITa のファイルの判定が仕込みどおり（FPC 系 4 方言で `leak` N）。T19 と T20 の ITa は変わらない |
| T25 | ホストのパッチ版に関係なく Oxygene を flatpak の .NET で実行する：実行の前に `Bin/Ex.runtimeconfig.json` のフレームワークの版を `A.B.0` にする（ローカルセッション19、2026-12-13。ホストの dotnet 10.0.16 で Oxygene のプログラムがすべて `run-error` になったため。外部設計、システムフロー、ITa はハーネスの所有者、残りは Sonnet のサブエージェント） | T22、T24 | T22 の ITa が仕込みどおり。M5 の Oxygene の回答 159 件が M5 と同じ判定。FPC の結果行がオプションの有無とも T25 前と同一。T20 の ITa |
| T28 | 学習側のトークナイザ検査：`qlora_tokenize --check REF MODEL DATA...` が各レコードのプロンプトと回答を `QwenTokenizer` で符号化し、`/tokenize` の参照と比べる（分割で `qlora_dataset` から移したもの、DESIGN 8.21。ローカルセッション 20、2026-12-14。外部設計、システムフロー、ITa はハーネスの所有者、残りは Sonnet のサブエージェント） | T05、T19 | T19 の ITa のレコードと参照で、仕込んだ不一致と重複 id の 2 件目だけを報告。id が参照に無ければ `no reference`。T05 の ITa は変わらない。データセット v1.2 を 27B の参照と比べて 5 055 件すべて一致 |
| T30 | `DialectVerify` / `qlora_verify` / `qlora_dataset` で並行プログラムを繰り返し実行する（`pascal-dialects-sft` で。2026-12-15。v1.2 の 12 件（train 11、valid 1）が実行ごとに違う出力を出したため、8.21）：ソースに `for parallel`、`async`、`await`、`lock(`、`TThread`、`BeginThread` のどれかを含み、1 回目で受理されたプログラムを、さらに最大 N − 1 回実行する（`--repeat N`、既定 100）。出力が違えば判定 `flaky-output`（詳細 `k/N`、拒否理由 `verify: flaky-output`） | T06、T19、T24 | 仕込んだファイル：2 回目の実行で出力を変える並行プログラム（作業ディレクトリのカウンタファイル）は `flaky-output`。安定した並行プログラムは `accepted` のまま。目印の無いプログラムは 1 回だけ実行（カウンタ 1）。`--repeat 1` なら結果行は T30 の前と同じ。12 件を既定値で実行した件数は報告するが、判定の基準にはしない（競合は決定的でない） |

順序：T01〜T06 と T08、T13、T14 は、数値の面で先行するものが無いので最初に行う
（T06 は早めに。M3 が必要とする）。次に T07、T09、T10、T11（M1 の終わり）。その後に
T12、T15〜T20（M2）。

**ユーザーが手で実行するもの：** リハーサル用モデルのダウンロード。基準を取るための
同梱の `llama-server` の起動。M2g。Ollama からのレンダリング済みプロンプト1つの採取。
基準の評価。M4 のすべての手順（モデルをアンロードする、参照の対数確率、H43、試運転、
ターミナルマルチプレクサの中でログをファイルに取りながらの本番の実行、再読み込み）。
`ollama create` と H45。「後」の評価。M4 の間は、何も Qwen に委任できない。その間に
見つかった不具合は実行を止め、モデルを読み込み直してから Hermes に戻す。

### 8.19 リスクと中止の基準

| | リスク | 見つける手段 | そのとき |
|---|---|---|---|
| R1 | リハーサル用モデルで順方向が合わない（H43） | T11 | 1 トークンと 64 ± 1 のプロンプトで切り分ける。Hermes で3巡しても進まなければ**中止**し、設計セッションが外れている部分のソースを読み直す |
| R2 | H43 が CPU の fp32 では通るが、27B の bf16 では通らない | M4 | 正規化、softmax、デルタ則を fp32 に保つ（すでにそうしている）。fp16 を試す。だめなら**中止して相談** |
| R3 | 一部の非 ASCII の文でトークナイザが合わない | T05 | 学習に使うレコードがすべて一致していれば受け入れる（8.16 のレコードごとの検査）。違いが出る種類を一覧にする |
| R4 | Qwen が数値のユニットを書けない（C4 が低い、またはゲートの失敗が続く） | H39、T08〜T11 | この順に代わる：ローカルの `devstral-small-2:24b-instruct-2512-q4_K_M`、GPT-OSS-120B（Bedrock）、Mistral Large 3（Bedrock）。どれも同じ SDLC のゲートを通す（2026-11-17 にユーザーが決定）。3つとも書けなければ**中止して相談** |
| R5 | 実データでのメモリのピークが、関門の 14.74 GiB を超える | M2g、M4 の試運転 | 位置の上限を 1536 か 1024 にする。振り分けを 37/27 にする。15.5 GiB を超えたら**中止** |
| R6 | 試運転で毎秒 60 位置を下回る | M4 | 2エポックにするか、データを減らす。30 を下回ったら**中止**（関門の基準） |
| R7 | 損失が有限でなくなる、または検証損失が上がる | 毎ステップ、チェックポイントごと | 最後の良いチェックポイントから、学習率を半分にする。最良のチェックポイントを残す。2度目が起きたら**中止** |
| R8 | Q8_0 で適応が失われる | M2 の忠実さの確認 | 対象を減らしてランクを上げる。メモリが許せば一部を F16 にする。**相談** |
| R9 | H45 が失敗する | M5 | マージ済みのファイルを同梱の `llama-server` で動かし、「ファイルが悪い」と「取り込みが悪い」を分ける。`general.file_type` を試す。D2 を代替にするかはユーザーが決める |
| R10 | ドラフトの採用率が崩れる（H49 が不成立） | M5 | ドラフトを切った場合と比べる。`blk.64` を適応後の幹に合わせ直すのは、後のタスクとする。速さと質のどちらを取るかは、ユーザーが決める |
| R11 | アダプタがほかの能力やツール呼び出しを損なう | 退行の列 | 既定のモデルにしない。Pascal の課題専用の、別の名前のモデルとして残す |
| R12 | 推論の文なしの学習が、思考ありでは効かない | 評価の2つの系列 | 報告する。推論の文を入れて2回目の実行をするか、Pascal の課題では思考なしで使う |
| R13 | 生成器の歩留まりや多様性が低い（H48 が不成立） | データセットのカード | さらに生成する前に仕様を直す。フィルタは決して緩めない |
| R14 | 生成器が既存のコードを再現する | 完全には見つけられない | 仕様での禁止と、既知のスキルの例との近似重複の検査。カードに限界として書く |
| R15 | ~~検証できない Oxygene~~ 2026-11-22 に解消：コンパイラが届き、Oxygene もコンパイルして実行する（8.16） | — | — |
| R16 | FPC のカバレッジの道具が無い（H50 が不成立。選んだ道具は kcov、行のみ、`:coverage-kind :c0`） | M0 | T01 の前に、ユーザーがこのプロジェクトのゲートの基準を変える |
| R17 | Ollama の更新で、同梱の `llama-server` や取り込みが変わる | M0 と M5 でのバージョンの確認 | 作業の間は Ollama を 0.40.13 に固定する |
| R18 | 長い実行が中断される | — | 更新 50 回ごとのチェックポイントと、厳密な再開（T16） |

中止についての一般の規則は、関門のときと変わらない：上の基準が「中止」と言ったら
作業を止め、問いを HANDOFF に書く。先へ進むために、しきい値を下げることはしない。

### 8.20 Qwen の出力を含まないデータセット：`pascal-dialects-sft-mistral-v1`（クラウドの設計セッション、2026-12-13）

**理由。** データセット v1〜v1.2 の 99 % は Qwen3.8 27B の出力である（v1.2 の manifest：
`qwen3.8-27b-128k` が 4 991 件、Mistral Large 3 が 64 件）。利用者によると、安全保障上の
理由で Qwen に由来するものを使えない人がいる。新しいデータセットは同じ仕様で、すべての
レコードを Mistral のモデルが書く。方言ごとに作り、**Unleashed から始める**（利用者の
選択：データのバリエーションになる）。Hugging Face での名前：
`datasets/Tankoha/pascal-dialects-sft-mistral-v1`。v1〜v1.2 はそのまま残す。

**「Qwen なし」の範囲。** レコードのすべての文章（ジョブのプロンプト。課題は生成器が
自分で書く）、回答、fix レコードの壊れたソースと、生成器に例として見せるすべての文章
（few-shot のやりとりと検索プール）。範囲外で、カードに記すもの：仕様と修復ヒント
（指示。下記）、検証器とリンタ（プログラム）、評価の課題（学習データにしない）。

**役割。**

| 誰 | すること | しないこと |
|---|---|---|
| devstral-small-2（`devstral-small-2:24b-instruct-2512-q4_K_M`、ローカルの Ollama） | `gen/gen.bb` を `GEN_MODEL=ollama:...` で動かしてレコードを書く（対応済み）。計画の「サブエージェント」はこれ：生成ドライバのワーカーなので、どのレコードにも `generator.*` が付く | — |
| Mistral Large 3（Bedrock） | **種のプール**を書く：devstral の few-shot の検索プールになる合格レコード。それ自体もデータセットのレコード | — |
| `qlora_verify --leak-check`（T25 のビルド） | 合否：コンパイル、実行、出力の完全一致、heaptrc | — |
| rawpaco | 静的な第二の検査（下記） | 単独で合格を保証する |
| Claude（設計とローカルのセッション） | 仕様、ドライバとフィルタのコード、誤りの統計、文章の修復ヒント | レコード、プロンプト、few-shot の例、プールの要素を書く・直す（8.7 のデータの規則のまま） |
| ハーネス担当 | プールの網羅の目標を決める。試行で rawpaco の指摘を読む | — |

「サブエージェント」が Hermes の `delegation` の枠（今は Qwen のアダプタ）の意味なら：
それでもレコードは `gen/gen.bb` を通す。生成器、few-shot の ID、検証の結果を記録するのは
ドライバだけだから。Claude のサブエージェントがドライバを動かすのはよいが、レコードには
触れない。

**ライセンス（C3 と同じく利用者が確認する）。** Mistral Large 3：Apache-2.0（利用者の回答、
8.8）。devstral-small-2：Apache-2.0（*記憶。このセッションでは確かめていない*）。大きい方の
Devstral 2 はライセンスが違うので、カードには正確なモデル名と、利用者が確認したライセンスを書く。

**検索による few-shot（spec-v5）。** 今は方言のどのジョブにも同じ 2〜3 件の固定の例を
置く（`data-spec/fewshot.jsonl`。Unleashed は 3 件で、すべて Mistral Large 3）。代わりに：
- プール：Mistral Large 3 が書き、リーク検査付きで合格し、**rawpaco の指摘がない**
  Unleashed のレコード。網羅の目標：Unleashed の 8 つの機能（`data-spec/dialects.md`）が
  それぞれ 5 件以上、各話題が 2 件以上、課題の種類 write/extend/convert/unit がそろう。
  約 60〜80 件。今は 4 件（例 3 件、v1.2 のレコード 1 件）なので、最初にプールを作る（段階 0）。
- ジョブごとの選択：ジョブの方言のプールから、`features` の重なり（Jaccard）が最大の
  k = 2 件、次に同じ話題、同点は MD5(ジョブ ID ‖ レコード ID) で決める（やり直しても同じものを
  選ぶ）。同じジョブ由来のレコードは選ばない。今と同じく `generator.fewshot` に記録する。
- 写し：プールのレコードはデータセットに入るので、例を写した回答は `qlora_dataset` の
  近似重複の検査（5-gram の Jaccard ≥ 0.5、fix 以外同士）で落ちる。試行でその件数を報告し、
  多ければ k か選び方を変える。
- ドライバ：`GEN_FEWSHOT_POOL=<jsonl>` と `GEN_FEWSHOT_K`（既定 2）。既定は固定のファイルのまま。

**修復ヒント。** `gen/gen.bb` の Unleashed のヒント 4 つ（2026-12-09：`generic`/`specialize`、
`SysUtils` なしの `Exception`、引数リストの中の手続き型、名前としての `end`）は、構文を
1 つずつ含む文章で、Unleashed のコンパイラで確かめてあり、dialects.md の「Common mistakes」と
同じく仕様であってサンプルではない（8.7）。そのまま使う。試行で繰り返された誤りから、同じ
規則でヒントを足してよい。レコードには今と同じく `generator.repair_hints` が残り、カードには
ヒントをハーネス担当が書いたことを記す。

**rawpaco を第二の検査に。** heaptrc はプログラムが実行した経路しか見ない。rawpaco はソースを
見る。評価の回答での実測（rawpaco `7524a15`、組み込みのルール MEM-001/003/004/005）：heaptrc が
確認したリーク 16 件中 14 件（Unleashed の 9 件はすべて）、合格した 786 件で指摘 0。Unleashed で
効く限界：Unleashed の評価の回答の 67 %（209 件中 141 件）に tree-sitter の ERROR ノードがあり、
`autofree`、`defer`、`for var ... in` は読み違えるか ERROR に入るので、そのスコープで rawpaco は
黙る（rawpaco DESIGN 2.8「スコープ単位」）。だから：
- 検証器が合格させた後で、プログラムのソースに対して実行する：
  `rawpaco --format=json --fail-on=warning`、ルールは MEM-001/002/003/004/005、DEFENSE-001
  （空の except）、SEC-001/002、HALLUC-001。
- 試行（段階 1）：報告だけ。合格レコードへの指摘はハーネス担当がすべて読む。試行で誤検知が
  なかった場合に限り、MEM-001/003/004/005 と DEFENSE-001 を不合格にして修復を依頼する（新しい
  判定 `lint`、詳細はルール ID と行。`leak` と同じ扱い）。誤検知があれば報告だけのまま。
  MEM-002（`finally` の外での解放）とほかのルールは報告だけ。
- どのレコードにも `lint` を残す：rawpaco のコミット、ルール、指摘（きれいなら空のリスト）。
  後の rawpaco と比べられるように。
- rawpaco がきれいでも、それだけでは合格にしない。ERROR のない構文解析も求めない。判定するのは
  コンパイラである。

**Unleashed の段階。**
0. Mistral Large 3 で種のプール：目標（上記）を網羅するように組んだジョブ、spec-v4 の固定の
   few-shot、ヒント、リーク検査。見積もり：few-shot なし（spec-v3）で Large 3 が合格させた
   Unleashed のジョブは 24 %。few-shot とヒントがあればおそらく上がるが未実測。ジョブあたり約
   4 呼び出し、1 呼び出し約 $0.0065（HANDOFF ローカルセッション16）：200〜330 ジョブで **約 $5〜9**。
1. 試行：`pilot-devstral-hint` の Unleashed の 20 ジョブを、プール（k = 2）で生成し、あの実行
   （20 件中 9 件合格、固定の few-shot とヒント）と比べる。測るもの：合格数、合格 1 件あたりの
   呼び出し回数、例の近似重複、rawpaco の指摘とその読み。9/20 より悪くなければ検索を使う。
   悪ければプールから選んだ固定の few-shot にする。
2. 本番：その方言の v1 の枠（fix 以外 900 件、8.16 の課題の種類と話題の枠、fix レコードは 15 % に
   削る）。見積もり：objfpc の試行の合格 1 件あたり 7.3 呼び出し、2 ワーカーで 1 呼び出しあたり
   実時間 33 秒から、**約 60〜70 時間**。実行中は `qwen-pascal-lora.service` を止める（利用者の作業）。
3. `qlora_dataset` で `samples/qwen-lora/data/dataset-mistral-v1/` へ（方言 × 課題の種類ごとに
   5 % を `valid`）。評価の課題とスキルの例に対する近似重複の検査は残す。v1.2 のレコードとは
   比べない（新しいセットはそれを置き換えるもので、違っている必要はない）。config `unleashed`
   として公開し、全方言がそろったら既定の config `all` を作る。

**ほかの方言は後で。利用者が変えなければこの順：** Oxygene（HANDOFF ですでに Mistral Large 3 で
作り直す予定、約 $45）、fpc-delphi、Delphi、objfpc。objfpc では devstral は Qwen より悪かった
（20 件中 9 件と 15 件、HANDOFF ローカルセッション17）。「Qwen なし」では、方言ごとに 20 ジョブの
試行をして、合格 1 件あたりの費用で devstral と Large 3 を比べる。

**カード。** レコードごと・方言ごとの生成器、プールの生成器、「Qwen と Claude が書いた
レコード、プロンプト、例は 1 件もない」こと、ヒントとその書き手、検証器と rawpaco の版、
方言ごとの件数、確認したライセンス。

**このセットでの学習**はこの設計に含まない。学習のサンプルは `qwen35` 専用である（8.10）。
Mistral 系を学習の対象にするなら、新しいアーキテクチャの節になる。利用者への質問として
HANDOFF に載せた。

**実装のタスク（ローカル）。** T26：`gen/gen.bb` に検索による few-shot（`GEN_FEWSHOT_POOL`、
`GEN_FEWSHOT_K`、決定的な選択、レコードの欄）と、合格した実行からプールのファイルを書く
`pool` コマンド。T27：`gen/gen.bb` に rawpaco（`GEN_RAWPACO=<バイナリ>`、`GEN_RAWPACO_REJECT=0/1`、
`lint` の欄と判定）。`qlora_verify` と `qlora_dataset` は変えない（カードの生成が生成器を
決まった集合から並べているなら、そこだけ）。data-spec は spec-v5 にする（README と spec.md の
8 節：検索、`lint`）。

**決定（利用者、2026-12-13）。** Unleashed の修復ヒント 4 つはそのまま使う。段階 0 の予算（約 $5〜9）を
承認。この作業の引き継ぎと進み具合はこのリポジトリの外、`~/claude-work/pascal-dialects-sft-mistral/`
（`HANDOFF.md`、`progress.md`、`_jp`）に置き、この節は設計として残す。未決：ほかの方言の順番と学習の対象。

**決定（利用者、2026-12-13、その後）。** devstral-small-2 は Apache-2.0（利用者が確認）。カードには
Mistral Large 3 と並べて記す。**rawpaco は不合格の門にする**（上の「試行までは報告だけ」を置き換える）：
段階 0 から `GEN_RAWPACO_REJECT=1`。合格したレコードに MEM-001、MEM-003、MEM-004、MEM-005、DEFENSE-001 の
指摘があれば判定 `lint` にして修復を依頼する。MEM-002、SEC-001/002、HALLUC-001 は報告だけ（`lint` に残す）。
試行では今までどおり指摘をすべて読む。誤検知と分かった指摘は利用者に報告し、そのルールを門から外すかは
利用者が決める。合格を判定するのは引き続き検証器である。

### 8.21 データの作業を tch-fpc から分ける：`pascal-dialects-sft`（クラウドの設計セッション、2026-12-13）

**理由。** データセットは tch-fpc のサンプル `samples/qwen-lora` の一部として始まった。2 つ目の生成器の
系統（8.20）ができて、データの作業はそれ自体で動くようになった。道具は共通で、データは系統ごとに違う。
利用者の提案：データの作業のためのリポジトリを 1 つ作り、道具は共通、データは系統ごとのディレクトリにする。
この節はその分割計画で、利用者が **T26 の前に**確認する。T26 と T27 は新しいリポジトリで行う。

**構成。**

```
pascal-dialects-sft/                 新しいリポジトリ、MIT OR Apache-2.0
  README.md                          系統のディレクトリの意味（下記）
  HANDOFF.md, progress.md (+ _jp)    ~/claude-work/pascal-dialects-sft-mistral/ を取り込む
  gen/gen.bb                         共通のドライバ
  data-spec/                         共通：README、spec.md、dialects.md、topics.md、
                                     repair-hints.edn（gen.bb のコードから出す）
  verify/                            共通：DialectVerify、qlora_verify（+ UT、ITa T22/T24/T25）
  dataset/                           共通：DatasetFilter、DatasetCli、qlora_dataset（+ UT、ITa T19）
  eval/                              共通：tasks.jsonl、refs/、ask.bb、EvalCli、EvalReport、
                                     qlora_eval（+ UT、ITa T20）。学習データにはしない
  .sdlc/, AGENTS.md                  移したユニットのゲート（UT、行 100 %、kcov）
  data/
    qwen/      family.edn、dataset-v1、-v1.1、-v1.2（公開したカードと manifest のまま）
    mistral/   family.edn、pools/、jobs/、runs/（git の対象外）、dataset-v1/
    <次>/      新しい系統はディレクトリを 1 つ足すだけ
```

**系統のディレクトリの意味**（README に 1 行）：*`data/<系統>/` のデータセットは、その `family.edn` が
許すモデルの出力だけでできている*。名前は 1 つのモデルではなく系統を表す。`mistral/` には Mistral Large 3
（プール）と devstral-small-2（レコード）が入る。`data/qwen/` は**過去のもので混在している**：Qwen の
レコード 4 991 件、Mistral Large 3 のレコード 64 件、Mistral Large 3 の few-shot の例。その `family.edn` に
そう書いて両方を許す。下の検査は新しい系統にだけ効く。

**`family.edn`**：`:allow`（`generator.model` に当てる正規表現。例：`#"^mistral\."` と `#"^devstral"`）、
既定の `GEN_MODEL`、プールのファイル、ヒントの上書きや追加、カード用のメモ。

**系統の混入を `gen/gen.bb` で止める**（ディレクトリの分け方がそのまま保証になる）：
- どのコマンドも系統を取り（`GEN_FAMILY=mistral` か、`data/<系統>/runs/` の下の `OUT`）、無ければ始めない。
- 生成器のモデル、few-shot のファイル、プールが系統の外なら始めない：`data/<系統>/` の下にないパス、
  または系統が許さない `generator.model` を持つ例が 1 件でもあるとき。
- 新しいコマンド `check-family DIR`：生のレコード、その `generator.fewshot`、プールを走査し、系統が許さない
  モデルを探す。データセットを組む手順は最初にこれを実行し、1 件でもあれば止まる。
- `data-spec/fewshot.jsonl`（11 件、すべて Mistral Large 3）は `data/mistral/pools/fewshot-spec-v4.jsonl` に
  移す。共通の例のファイルはなくなる。

**トークナイザの照合。** `qlora_dataset` の任意の照合（`QwenTokenizer` と `llama-server`、`--model`、
`--ref-tokens`）は、データではなく Qwen を学習することに属する。共通の組み立てからは外し（`GgufFile` と
`QwenTokenizer` は tch-fpc に残る）、tch-fpc では学習の前の手順にする（`qlora_tokenize` の CLI か、小さな
新しい CLI）。データセットのカードには「トークナイザの照合：学習側で行う」と書く。コードと UT が変わるので、
独立したタスクにする（T28）。

**tch-fpc に残るもの。** 学習のサンプル：`Lora`、`Qwen*`、`Gguf*`、`Train*`、`Checkpoint`、`Recompute`、
`DeltaRule`、`PackedLinear`、プログラム `qlora_train`、`qlora_merge`、`qlora_export`、`qlora_logprobs`、
`qlora_inspect`、`qlora_tokenize`、`tasks/`、`work/`（M4、M5、v12）。データセットはパスか Hugging Face から
読む。`samples/qwen-lora/README` から新しいリポジトリを指す。

**履歴。** 新しいリポジトリとして始め、最初のコミットに写し元の tch-fpc のコミットを書く。移したファイルの
履歴は tch-fpc にすべて残る（`git filter-repo` は Python で、得るものも小さいので使わない）。

**手順。**
- S1：リポジトリを作り、共通の部分、ライセンスのファイル、`.sdlc` と `AGENTS.md` を写してビルドする。
- S2：移した UT が行 100 % で通ること。移した ITa が tch-fpc と同じ結果になること：検証器は T22、T24、T25、
  組み立ては T19、評価は T20。確かめ方は、M5 の回答が M5 と同じ判定になること、v1.2 を入力から組み直して
  同じレコードになること。
- S3：データを移す（新しいリポジトリの中で `git mv`。約 60 MB）。Hugging Face の
  `datasets/Tankoha/pascal-dialects-sft-v1` は変えない。
- S4：`gen/gen.bb` に系統の層（`family.edn`、検査、`check-family`、ヒントを `repair-hints.edn` へ）と、
  そのテスト（T29）。
- S5：tch-fpc から移したファイルを消す。`docs/` に案内を置き、`qlora_verify` や `qlora_eval` を呼ぶ学習側の
  台本は新しいリポジトリのバイナリを使う。T28（トークナイザの照合）はこの手順で行う。
- その後、新しいリポジトリで T26 と T27。

**利用者への質問。**
1. GitHub の名前と公開範囲（`tankoha/pascal-dialects-sft`、tch-fpc と同じく public か）。
2. `~/claude-work/pascal-dialects-sft-mistral/` を新しいリポジトリに取り込むか（提案：取り込む。ルートの
   `HANDOFF.md`/`progress.md` にし、古いディレクトリは消す）。
3. `eval/` も移すか（提案：移す。方言についてどのモデルでも測れ、必要なのは検証器だけ。データの組み立ても
   リーク検査に使う）。
4. トークナイザの照合を学習側に移すこと（T28）を提案どおりにするか。

**決定（利用者、2026-12-13）。** 質問 1：リポジトリは提案どおり `tankoha/pascal-dialects-sft`、**public**。
作るのは利用者（このセッションの GitHub の権限ではリポジトリを作れない）。S1 は空のリポジトリから始める。
質問 2〜4 も提案どおり（利用者、2026-12-13）：`~/claude-work/pascal-dialects-sft-mistral/` は新しいリポジトリの
ルートの `HANDOFF.md`/`progress.md`（と `_jp`）として取り込み、古いディレクトリは消す。`eval/` は移す。
トークナイザの照合は tch-fpc の学習側に移す（T28）。8.21 はすべて決まった。

**S5 と T28 は済み（ローカルセッション 20、2026-12-14）。** 先に T28（コミット `8d566db`）：
`qlora_tokenize --check REF MODEL DATA...`（8.18）。次に S5：移したファイルを消す前に
`pascal-dialects-sft` と照合した（548 件がバイト単位で同一。違う 6 件は S1〜S4 で意図して変えたもの。
`data-spec/fewshot.jsonl` は中身を変えずに移動。データは同一）。`samples/qwen-lora` から消した
（1 631 ファイル。利用者の判断で `eval/work/` も）。それらの結果行は `test-results/` から外してあちらへ。
`docs/defects.md` の行は残す。`samples/qwen-lora/pdsft.sh`（source する）がサンプルのスクリプトに
`PDSFT`、`QLORA_VERIFY`、`QLORA_EVAL`、`QLORA_DATASET`、`EVAL_DIR`、`EVAL_TASKS` を与える。
再利用する work のスクリプト（M4 と v1.2 の学習、M5 と v1.2 の評価、漏れと smoke の検査）は
データセット、`eval/`、バイナリをあちらから読む。`samples/qwen-lora/README.md` がリポジトリを指す。
削除後の UT ゲートは 693/693、行 100 %。残る 6 つのプログラムはビルドできる。
`pascal-dialects-sft` の構築器からは検査と `GgufFile`、`GgufQuant`、`QwenTokenizer` を別のコミットで外す。

**並行プログラムのレコードの出力が変わる。T30（2026-12-15）。** v1.2 を作り直すと
`unleashed-00345` が 1 回拒否された（`verify: wrong-output`）。単独では受理される。このプログラムは
`for parallel` で 0..9 をロック付きのスタックに積み、整列せずに取り出し順で出力する。そこで v1.2 の
`unleashed.parallel`（185 件）と `unleashed.async`（198 件）の全件を、検証器と同じビルドで、出力をパイプにして
各 1000 回実行した：12 件（11 件は train、`unleashed-01203-fix` は valid）が 3〜69 回 `expected_stdout` と違う出力を出した（順序、合計、件数、
状態名。`unleashed-00261` は反復の間で大域変数も共有する）。データ仕様はすでに出力の順序を固定するよう求めて
いるが、検証器はプログラムを 1 回しか動かさないので、こうしたレコードは偶然通る。T30（8.18、利用者の判断）は
並行プログラムを最大 N 回実行する（既定 100。1 回約 7 ms、v1.2 の大きさで約 4.5 分増える）。N = 100 なら、
1 回あたり 4 % の不具合を 98 %、1 % の不具合を 63 % の確率で見つける。次のデータセット（spec-v5）から適用し、
v1〜v1.2 は変えない。`for parallel` の本体での共有変数への書き込みを静的に調べる規則（rawpaco）は、T27 と一緒に
足せる候補。
