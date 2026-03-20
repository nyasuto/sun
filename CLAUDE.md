# Sun — Small C to Wasm Compiler in Go

C 言語のサブセットを WebAssembly バイナリにコンパイルするツール。Go で実装。
Tsuki（MoonBit 版 µCC）との A/B 比較実験として、同一仕様・同一タスク分割で開発する。

## ビルド・テストコマンド

```bash
go vet ./...                                    # 静的解析
go test ./...                                   # 全テスト実行
go test ./... -v                                # 詳細出力
go build -o sun ./cmd/sun                       # バイナリビルド
./sun testdata/fixtures/FILE.c -o output.wasm   # C → Wasm コンパイル
wasmtime output.wasm ; echo "exit: $?"          # Wasm 実行検証
./sun testdata/fixtures/FILE.c --wat            # WAT テキスト出力（デバッグ用）
```

## アーキテクチャ

```
C ソース → Lexer → Parser → Sema → Codegen → .wasm バイナリ
```

パッケージ依存は一方向: `lexer` ← `parser` ← `sema` ← `codegen`

## パッケージ構成

- `cmd/sun/` — CLI エントリポイント
- `internal/ast/` — AST 型定義（Expr, Stmt, TopLevel, CType）。全ノードに Pos を含む
- `internal/lexer/` — 字句解析（C ソース → Token 列）
- `internal/parser/` — 構文解析（Token 列 → AST）。型は CType を直接使う
- `internal/sema/` — 意味解析（型チェック、シンボル解決、TypedAST 変換）
- `internal/codegen/` — コード生成（TypedAST → Wasm 命令列）
- `internal/wasm/` — Wasm バイナリエンコーダ + WAT テキストダンプ
- `testdata/fixtures/` — テスト用 C ファイル（Tsuki と同一の 33 ファイル）

## 設計ルール

### AST 設計（⚠️ 最重要）
- 全 AST ノードは `Pos` フィールドを持つ: `type Expr struct { Kind ExprKind; Pos Pos }`
- 型表現は `CType` インターフェース + 具象型。文字列で型を表現しない
- ExprKind, StmtKind, TopLevel はインターフェース + 具象構造体パターン

### type switch のルール
- 全ての type switch に `default: panic(fmt.Sprintf("unhandled %T", x))` を入れる
- パニックが発生したら AST 拡張漏れ。tasks.md に記録する
- これは Tsuki の enum 網羅性チェックの代替策

### デシュガーパターン
新しい構文を追加するとき、既存構文へのデシュガーを最優先で検討する。
- `for (init; cond; update) body` → `{ init; while (cond) { body; update; } }`
- `a[i]` → `*(a + i)`
- `p->field` → `(*p).field`

### テスト
- 標準 `testing` パッケージのみ使用
- AST のテスト: `String()` メソッドによるスナップショット比較
- Wasm のテスト: WAT ダンプのテキスト比較 + wasmtime 実行の終了コード検証
- ヘルパー関数 `assertEq(t, got, want)` を共通テストユーティリティに定義

### Wasm 生成
- .wasm バイナリを直接生成（wat2wasm 不使用）
- WAT テキストダンプ機能を併設（デバッグ・テスト用）
- ポインタは i32（線形メモリアドレス）
- メモリレイアウト: 静的データ → グローバル → ヒープ↓ ... スタック↑

### コード規約
- exported な型・関数は最小限にする
- エラーは `fmt.Errorf` で位置情報を含める: `return fmt.Errorf("%s: ...", pos)`
- `error` の wrap には `%w` を使う