# PRD: Sun — Small C to Wasm Compiler in Go

> **プロジェクト名**: Sun  
> **言語**: Go  
> **出力ターゲット**: WebAssembly (Wasm)  
> **開発手法**: Ralph Loop（Claude Code）  
> **主目的**: MoonBit 版 µCC（Tsuki）との A/B 比較による開発体験の定量評価  
> **ステータス**: Draft v1.0  
> **作成日**: 2026-03-20  
> **前提**: MoonBit 版 µCC（Tsuki）が完成済み。同一仕様・同一タスク分割で Go 実装を行い、比較データを収集する。

---

## 1. プロジェクト概要

### 1.1 何を作るか

MoonBit 版 Tsuki と**完全に同一の C 言語サブセット**を受け取り、実行可能な WebAssembly バイナリを出力するコンパイラを Go で実装する。

### 1.2 何を検証するか

Tsuki（MoonBit 版）で得られた以下の結論を、Sun（Go 版）での対照実験で検証する。

| # | Tsuki の結論 | Sun で検証する仮説 |
|---|---|---|
| 1 | `moon check` 0.15 秒がイテレーション効率を決定的に向上させた | Go の `go vet` + `go build` は数秒を要するが、Ralph Loop のスループットにどの程度影響するか |
| 2 | enum + match の網羅性チェックが段階的 AST 拡張を安全にした | Go の interface + type switch（`default:` あり）で同等の安全性を実現できるか。拡張漏れは発生するか |
| 3 | `inspect!` テストの自動期待値生成がテスト記述コストをゼロにした | Go の標準 `testing` パッケージで同等の効率を出せるか |
| 4 | moonbit-practice プラグインが訓練データ不足を補った | Go は訓練データが豊富なため、プラグイン不要で高い初回コンパイル通過率を実現できるか |

### 1.3 計測項目（Tsuki と同一）

| 計測項目 | 方法 |
|---|---|
| フェーズあたりの所要時間 | 開始・終了の wall clock |
| Ralph Loop のイテレーション回数 | tasks.md への記録 |
| `go vet` / `go test` のエラー→修正の平均サイクル | ログから集計 |
| Claude Code が生成した Go コードの初回コンパイル通過率 | 手動記録 |
| 人間の介入回数と内容 | tasks.md に都度メモ |
| **AST 拡張時の対応漏れ件数** | `default: panic(...)` ヒット or テスト失敗を記録 |

### 1.4 スコープ

Tsuki と完全に同一。以下はスコープ外。
- プリプロセッサ（#include, #define）
- 浮動小数点型
- 可変長引数
- 標準ライブラリの完全実装
- 最適化パス
- セルフホスティング

---

## 2. Tsuki（MoonBit 版）からの教訓の反映

Tsuki の開発体験レポートで得られた落とし穴を、PRD/タスク設計の段階で潰す。

### 教訓 1: 位置情報は Phase 1 で AST に組み込む

> Tsuki の落とし穴: Phase 6 で位置情報を後付けし、1,888 秒の大規模リファクタリングが発生した。

**対策**: Phase 1 の AST 定義時に `Pos` 構造体を含める。全 AST ノードは最初から `Pos` を持つ。

```go
type Pos struct {
    Line   int
    Column int
    File   string
}

type Expr struct {
    Kind ExprKind
    Pos  Pos
}
```

### 教訓 2: 型表現は最初から専用型を使う

> Tsuki の落とし穴: VarDecl の型を `String`（`"int"`, `"int*"`）で仮表現し、後に `resolve_type_name` が必要になった。

**対策**: Phase 1 で `CType` を定義し、Parser は最初から `CType` を直接構築する。

```go
type CType interface{ ctype() }
type IntType struct{}
type CharType struct{}
type VoidType struct{}
type PtrType struct{ Base CType }
type ArrayType struct{ Base CType; Size int }
type StructType struct{ Name string }
```

### 教訓 3: 横断的タスクはレイヤーごとに分割する

> Tsuki の落とし穴: 「型付き AST への変換」を1タスクにしたら 2,465 秒かかった。

**対策**: Phase 4 の Sema 導入を 4a〜4d の4サブフェーズに分割する。

### 教訓 4: デシュガーパターンを活用する

> Tsuki の成功パターン: for → while, a[i] → *(a+i), p->field → (*p).field

**対策**: 同じデシュガー戦略を Sun でも採用し、tasks.md に明示する。

### 教訓 5: WAT ダンプ機能を早期に実装する

> Tsuki の落とし穴: Wasm バイト列のデバッグが困難だった。

**対策**: Phase 2 の Wasm エンコーダ実装時に、簡易的な WAT テキスト出力を同時実装する。

---

## 3. C 言語サブセット仕様

Tsuki と完全に同一。PRD-muCC.md のセクション 2 を参照。

テスト用 C プログラムも同一の 33 個のフィクスチャを使用する。
Tsuki の `tests/fixtures/` をそのままコピーして利用する。

---

## 4. アーキテクチャ

### 4.1 コンパイルパイプライン

Tsuki と同一の 4 段パイプライン。

```
C ソースコード → Lexer → Parser → Sema → Codegen → .wasm バイナリ
```

### 4.2 Go でのデータ構造設計

Tsuki の `enum` + パターンマッチに対応する Go のイディオム。

| Tsuki（MoonBit） | Sun（Go） | 備考 |
|---|---|---|
| `enum Token { Plus; IntLit(Int); ... }` | `interface Token { tokenNode() }` + 各構造体 | sealed interface パターン |
| `enum ExprKind { BinaryOp(...); ... }` | `interface ExprKind { exprKind() }` + 各構造体 | 同上 |
| `match expr { BinaryOp(l, op, r) => ... }` | `switch e := expr.(type) { case *BinaryOp: ... }` | `default:` に注意 |
| `Result[T, E]` | `(T, error)` パターン | Go 標準 |
| `inspect!(...)` | `if got != want { t.Errorf(...) }` | 手動比較 |

### 4.3 Sun 固有の設計判断

**`default: panic("unreachable")` の扱い**:

Go の type switch には網羅性チェックがない。AST 拡張時の対応漏れを検出するため、以下のルールを設ける。

```go
default:
    panic(fmt.Sprintf("unhandled ExprKind: %T at %s", e, e.Pos()))
```

**テストパターン**:

Go には `inspect!` 相当の自動期待値生成がないため、以下の戦略を採る。
- Lexer / Parser のテスト: AST の `String()` メソッドを実装し、文字列比較でスナップショットテスト
- Codegen テスト: 生成した .wasm を wasmtime で実行し、終了コードで検証
- WAT ダンプテスト: バイナリではなく WAT テキスト出力を文字列比較

### 4.4 パッケージ構成

```
sun/
├── cmd/
│   └── sun/
│       └── main.go          # CLI エントリポイント
├── internal/
│   ├── ast/
│   │   ├── ast.go           # AST 型定義（Pos 含む）
│   │   ├── types.go         # CType 定義
│   │   └── print.go         # AST の String() 表現
│   ├── lexer/
│   │   ├── lexer.go
│   │   ├── token.go
│   │   └── lexer_test.go
│   ├── parser/
│   │   ├── parser.go
│   │   └── parser_test.go
│   ├── sema/
│   │   ├── sema.go
│   │   ├── symtab.go
│   │   ├── typed_ast.go
│   │   └── sema_test.go
│   ├── codegen/
│   │   ├── codegen.go
│   │   └── codegen_test.go
│   └── wasm/
│       ├── encoder.go
│       ├── leb128.go
│       ├── sections.go
│       ├── wat.go
│       └── wasm_test.go
├── testdata/
│   └── fixtures/            # Tsuki と同一の .c ファイル
├── go.mod
├── go.sum
├── CLAUDE.md
├── PROMPT.md
├── tasks.md
└── ralph.sh
```

---

## 5. フェーズ設計

Tsuki と同一の 6 フェーズ構成。教訓を反映したタスク分割の差異は tasks.md に記載。

| Phase | 内容 | Tsuki 所要時間 | 予想所要時間（Sun） | 差異の予想 |
|---|---|---|---|---|
| 1 | Lexer + AST 基盤 | 1h12m | 45m–1h | Go は訓練データ豊富で高速化を期待 |
| 2 | Parser + Codegen + WAT | 1h36m | 1h30m–2h | WAT ダンプ追加分を考慮 |
| 3 | 制御フロー | 32m | 30m–45m | ほぼ同等を期待 |
| 4 | ポインタ + 構造体 | 2h11m | 1h30m–2h30m | タスク分割改善で短縮を期待。網羅性チェックなしの漏れリスク |
| 5 | 配列 + 文字列 + malloc | 27m | 25m–40m | ほぼ同等を期待 |
| 6 | 仕上げ + 比較レポート | 21m | 30m–1h | 比較レポート作成分を追加 |

---

## 6. 成功基準

### 最小成功（Must）
- Phase 3 まで完了し、Tsuki と同じ統合テストが通る
- Tsuki との所要時間・イテレーション回数の比較データが取れる

### 目標成功（Should）
- Phase 5 まで完了し、33 個の C テストフィクスチャ全てが通る
- 型 switch の `default:` パニック発生回数の記録がある
- 開発体験の定性的比較が書ける

### 理想成功（Could）
- Phase 6 の比較レポートが公開可能な品質
- A/B テストの知見が Ralph Loop のタスク設計テンプレートに還元される