# Sun — Task Tracker

> Ralph Loop 用タスク管理ファイル  
> Tsuki（MoonBit 版 µCC）との A/B 比較実験  
> 各タスクの `[ ]` を `[x]` に変更して進捗を記録する
>
> **計測ルール**: 各フェーズの完了時に以下を記録する
> - 完了日時
> - type switch の default パニック発生回数（AST 拡張漏れの検出）
> - 人間の介入があった場合、その内容
> - 特記事項（Tsuki との体感差）

---

## Phase 1: プロジェクト基盤 + Lexer + AST 基盤設計 — 🔄 IN_PROGRESS

### セットアップ
- [ ] `go mod init github.com/ponpoko/sun` でプロジェクト初期化、`git init`
- [ ] ディレクトリ構成を作成（cmd/sun, internal/ast, internal/lexer, internal/parser, internal/sema, internal/codegen, internal/wasm, testdata/fixtures）
- [ ] CLAUDE.md をプロジェクトルートに配置
- [ ] Tsuki の testdata/fixtures/*.c を全てコピー

### AST 基盤設計（⚠️ 教訓 1+2: 位置情報と型表現を最初から正しく設計する）
- [ ] `Pos` 構造体の定義（Line, Column, File）
- [ ] `CType` インターフェースと具象型の定義（IntType, CharType, VoidType, PtrType, ArrayType, StructType）
- [ ] `CType` の `String()` メソッド実装（デバッグ・テスト用）
- [ ] `CType` の等値比較関数 `TypeEqual(a, b CType) bool`
- [ ] `ExprKind` インターフェースと基本的な具象型（IntLit, CharLit, StringLit, Ident, BinaryOp, UnaryOp, Call, Assign）
- [ ] `Expr` 構造体の定義: `type Expr struct { Kind ExprKind; Pos Pos }`（⚠️ Pos を最初から含める）
- [ ] `StmtKind` インターフェースと具象型（ReturnStmt, VarDecl, ExprStmt, Block, IfStmt, WhileStmt, ForStmt）
- [ ] `Stmt` 構造体の定義: `type Stmt struct { Kind StmtKind; Pos Pos }`
- [ ] `VarDecl` の型フィールドを `CType` にする（⚠️ 教訓 2: String ではなく CType を直接使う）
- [ ] `TopLevel` インターフェース（FuncDef, GlobalVarDecl, StructDef）
- [ ] `Program` 型: `type Program struct { TopLevels []TopLevel }`
- [ ] AST の `String()` メソッド実装（スナップショットテスト用の再帰的テキスト表現）

### Token 定義
- [ ] `TokenKind` の定数定義（iota）: キーワード（int, char, void, struct, if, else, while, for, return, sizeof）
- [ ] 演算子の TokenKind（+, -, *, /, %, ==, !=, <, >, <=, >=, &&, ||, &, |, ^, <<, >>, !, ~, ++, --）
- [ ] 区切り記号の TokenKind（(, ), {, }, [, ], ;, ,, ., ->）
- [ ] リテラル・識別子の TokenKind（IntLit, CharLit, StringLit, Ident, EOF）
- [ ] `Token` 構造体: `type Token struct { Kind TokenKind; Value string; Pos Pos }`（⚠️ Pos を最初から含める）
- [ ] `Token` の `String()` メソッド

### Lexer 実装
- [ ] Lexer の基本構造（入力文字列、位置管理、peek/advance）
- [ ] 整数リテラルのスキャン
- [ ] 文字列リテラル・文字リテラルのスキャン（エスケープ: \n, \t, \\, \0）
- [ ] 識別子とキーワードのスキャン
- [ ] 演算子・区切り記号のスキャン（1文字/2文字の区別: = vs ==, & vs &&）
- [ ] ホワイトスペースとコメント（// と /* */）のスキップ
- [ ] Lexer テスト: `"int main() { return 42; }"` → Token 列の String 表現を比較
- [ ] Lexer テスト: `"int add(int a, int b) { return a + b; }"` → Token 列
- [ ] Lexer テスト: エッジケース（文字列エスケープ、連続演算子、コメント）

### Phase 1 完了条件
- [ ] `go vet ./...` エラーなし
- [ ] `go test ./...` 全テスト通過

**完了日時**:  
**default パニック発生回数**: 0（Phase 1 では type switch なし）  
**人間の介入**:  
**特記事項（Tsuki との比較）**:  

---

## Phase 2: Parser + 基本 Codegen + WAT ダンプ — ⏳ WAITING

### Parser 実装
- [ ] Parser の基本構造（Token スライス、位置管理、expect/peek/advance）
- [ ] 型のパース: `parseType()` → `CType` を直接返す（⚠️ 教訓 2: String 経由にしない）
- [ ] 式のパース: Pratt パーサーで優先順位を処理
- [ ] 一次式: 整数リテラル、識別子、括弧式、関数呼び出し、sizeof
- [ ] 単項演算: -, !, ~, *, &, ++, --
- [ ] 二項演算: 算術 → 比較 → 論理 → ビット演算の優先順位チェイン
- [ ] 代入式: `=` の右結合パース
- [ ] 文のパース: return, 変数宣言（CType + 名前 + 初期化式）, 代入, 式文, ブロック
- [ ] 関数定義のパース: 戻り値型 + 名前 + パラメータリスト + ブロック
- [ ] 構造体定義のパース: `struct Name { fields... };`
- [ ] プログラム全体のパース
- [ ] Parser テスト: `"int main() { return 42; }"` → AST の String 表現を比較
- [ ] Parser テスト: `"int add(int a, int b) { return a + b; }"` → AST

### Wasm バイナリエンコーダ
- [ ] LEB128（unsigned / signed）エンコーディング + テスト
- [ ] Wasm モジュールヘッダ（magic number + version）
- [ ] Section エンコーディング汎用関数
- [ ] Type Section
- [ ] Function Section
- [ ] Memory Section（initial 1 page）
- [ ] Export Section（main 関数と memory のエクスポート）
- [ ] Code Section（locals + 命令列）

### WAT ダンプ（⚠️ 教訓 5: デバッグ用テキスト出力を早期実装）
- [ ] WAT テキスト出力の基本構造（module → func → instructions のインデント付きテキスト）
- [ ] 命令のニーモニック変換（0x41 → "i32.const"、0x6A → "i32.add" 等）
- [ ] WAT 出力テスト: `return 42` → 可読テキストで検証

### Codegen 実装
- [ ] 式の Codegen: IntLit → `i32.const`, BinaryOp → 対応する `i32.xxx`
- [ ] ローカル変数: Wasm locals へのマッピング（変数名 → local index）
- [ ] 関数呼び出し: `call` 命令
- [ ] return 文 + end
- [ ] 変数宣言と代入: `local.set` / `local.get`
- [ ] 複数関数のコンパイル

### ファイル I/O
- [ ] .wasm バイナリファイルへの書き出し（`os.WriteFile`）
- [ ] CLI: `sun input.c -o output.wasm` および `sun input.c --wat`

### Phase 2 統合テスト
- [ ] `return42.c` → wasmtime → exit 42
- [ ] `arith_expr.c`（`3 + 4 * 5`）→ 23
- [ ] `add_call.c`（関数呼び出し）→ 7
- [ ] `local_vars.c`（`int x = 10; int y = 20; return x + y;`）→ 30
- [ ] WAT ダンプで `return42.c` の出力を目視可読確認

### Phase 2 完了条件
- [ ] `go vet ./...` エラーなし
- [ ] `go test ./...` 全テスト通過
- [ ] 統合テスト全通過

**完了日時**:  
**default パニック発生回数**:  
**人間の介入**:  
**特記事項（Tsuki との比較）**:  

---

## Phase 3: 制御フロー + 比較演算 — ⏳ WAITING

### Parser 拡張
- [ ] if / else 文のパース
- [ ] while 文のパース
- [ ] for 文のパース → AST レベルで while にデシュガー（⚠️ 教訓 4）

### Codegen 拡張
- [ ] 比較演算: `i32.eq`, `i32.ne`, `i32.lt_s`, `i32.gt_s`, `i32.le_s`, `i32.ge_s`
- [ ] if/else → Wasm `if ... else ... end`
- [ ] while → Wasm `block` + `loop` + `br_if` + `br`
- [ ] for: デシュガー済みなので Codegen 変更不要
- [ ] 短絡評価: && → if(lhs, rhs, 0), || → if(lhs, 1, rhs)
- [ ] ビット演算: `i32.and`, `i32.or`, `i32.xor`, `i32.shl`, `i32.shr_s`
- [ ] 前置/後置 ++/-- の Codegen

### Phase 3 統合テスト
- [ ] `if_else.c`（abs 関数）→ 5
- [ ] `while_loop.c`（階乗）→ 120
- [ ] `fib.c`（フィボナッチ for ループ版）→ 55
- [ ] `gcd.c`（ユークリッド互除法）→ 4

### Phase 3 完了条件
- [ ] `go vet ./...` エラーなし
- [ ] `go test ./...` 全テスト通過
- [ ] 統合テスト全通過

**完了日時**:  
**default パニック発生回数**:  
**人間の介入**:  
**特記事項（Tsuki との比較）**:  

---

## Phase 4: ポインタ + 構造体 — ⏳ WAITING

### ⚠️ 教訓 3: 横断的タスクをレイヤーごとに分割

### 4a: Sema パスの基盤（型定義 + シンボルテーブル）
- [ ] TypedExprKind インターフェースと具象型の定義（TypedExpr に `Type CType` フィールドを含む）
- [ ] TypedStmt の定義
- [ ] シンボルテーブルの実装（スコープチェイン: Global → Function → Block）
- [ ] 構造体定義の登録とフィールドオフセット計算（alignment 4 bytes）

### 4b: Sema の変換ロジック（AST → TypedAST）
- [ ] 式の型推論: IntLit → Int, Ident → シンボルテーブル参照, BinaryOp → 型計算
- [ ] 型チェック: 代入互換性（`isAssignable`）、関数戻り値型
- [ ] ポインタ型の推論: `&x` → Ptr(x の型), `*p` → p の参照先型
- [ ] 構造体メンバアクセスの型推論: `s.field` → フィールドの型
- [ ] Sema のユニットテスト

### 4c: メモリ管理の Codegen
- [ ] スタックポインタ（SP）を Wasm global として定義
- [ ] 関数プロローグ/エピローグ: SP の push/pop
- [ ] アドレス取得が必要な変数のみスタック配置（`&x` が使われる変数を検出）
- [ ] それ以外の変数は引き続き Wasm locals

### 4d: Codegen の TypedAST 対応
- [ ] Codegen の入力を AST → TypedAST に変更
- [ ] `&x` → SP + ローカルオフセット
- [ ] `*p` → `i32.load` / `i32.store`（左辺値/右辺値の区別）
- [ ] ポインタ加算: `p + n` → p + n * sizeof(*p)
- [ ] `a[i]` → `*(a + i)` にデシュガー（⚠️ 教訓 4）
- [ ] `s.field` → ベースアドレス + フィールドオフセット
- [ ] `p->field` → `(*p).field` にデシュガー（⚠️ 教訓 4）
- [ ] sizeof 演算子

### Phase 4 統合テスト
- [ ] `ptr_deref.c`（`int x = 42; int* p = &x; return *p;`）→ 42
- [ ] `ptr_write.c`（ポインタ経由の書き込み）→ 99
- [ ] `struct_member.c`（distance_squared）→ 25
- [ ] `struct_ptr_pass.c`（構造体ポインタの関数渡し）→ 7

### Phase 4 完了条件
- [ ] `go vet ./...` エラーなし
- [ ] `go test ./...` 全テスト通過
- [ ] 統合テスト全通過

**完了日時**:  
**default パニック発生回数**:  
**人間の介入**:  
**特記事項（Tsuki との比較）**:  

---

## Phase 5: 配列 + 文字列 + 簡易 malloc — ⏳ WAITING

### 配列
- [ ] 配列宣言のパース: `int arr[10];` → CType は `ArrayType{Base: IntType, Size: 10}`
- [ ] 配列添字アクセス: パーサーレベルで `*(base + index)` にデシュガー

### 文字列
- [ ] 文字列リテラル → Wasm data section への埋め込み
- [ ] Data Section のエンコーディング
- [ ] 文字列リテラルの型: `PtrType{Base: CharType}`

### 簡易 malloc
- [ ] バンプアロケータ（Wasm global でヒープポインタ管理）
- [ ] `memory.grow` による動的拡張

### Phase 5 統合テスト
- [ ] `array_sum.c` → 15
- [ ] `string_lit.c`（文字列リテラルのアドレスが正しい）
- [ ] `malloc_array.c`（動的配列への読み書き）→ 60

### Phase 5 完了条件
- [ ] `go vet ./...` エラーなし
- [ ] `go test ./...` 全テスト通過
- [ ] 統合テスト全通過

**完了日時**:  
**default パニック発生回数**:  
**人間の介入**:  
**特記事項（Tsuki との比較）**:  

---

## Phase 6: 仕上げ + 比較レポート — ⏳ WAITING

### 品質改善
- [ ] エラーメッセージに Pos（行番号・カラム番号）を含める（⚠️ Phase 1 で Pos 組み込み済みなので低コスト）
- [ ] 未定義変数・未定義関数のエラーメッセージ改善
- [ ] 型ミスマッチ時のエラーメッセージ改善
- [ ] エッジケースのテスト追加・修正

### ドキュメント
- [ ] README.md の作成

### A/B 比較レポート（Tsuki vs Sun）
- [ ] 定量データの集計（フェーズ別所要時間、イテレーション数、コミット数）
- [ ] `go build` / `go test` の実行時間計測（Tsuki の 0.15 秒との比較）
- [ ] default パニック発生回数の集計（Tsuki の網羅性チェックとの比較）
- [ ] 人間の介入回数の比較（Tsuki: 0 回）
- [ ] コード行数の比較（Tsuki: 10,818 行）
- [ ] テスト数の比較（Tsuki: 524 件）
- [ ] 定性的比較: interface + type switch vs enum + match の体験差
- [ ] 定性的比較: `go test` vs `inspect!` のテスト記述体験
- [ ] 定性的比較: WAT ダンプの有無による Wasm デバッグ体験の差
- [ ] 総合評価: 「どちらの言語 + ツール組み合わせが Ralph Loop に適しているか」

### Phase 6 完了条件
- [ ] README.md が完成
- [ ] 比較レポートが記述されている