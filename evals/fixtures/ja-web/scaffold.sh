#!/bin/sh
# Builds the "ja-web" fixture: gazou, a small Go HTTP service that stores
# uploaded images and serves thumbnails made by ImageMagick. README.md,
# CLAUDE.md, comments and commit messages are in Japanese. No tags, one
# branch. See ../README.md.
#
# Usage: scaffold.sh <target-dir>
set -eu

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <target-dir>" >&2
  exit 2
fi
target=$1
if [ -e "$target" ] && { [ ! -d "$target" ] || [ -n "$(ls -A "$target")" ]; }; then
  echo "error: $target exists and is not an empty directory" >&2
  exit 1
fi
mkdir -p "$target"
cd "$target"

# --- deterministic git, independent of the user's configuration -------------
GIT_CONFIG_NOSYSTEM=1
GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
git() {
  command git -c commit.gpgsign=false -c tag.gpgsign=false -c tag.forceSignAnnotated=false \
    -c core.hooksPath=/dev/null -c core.autocrlf=false -c core.fileMode=true \
    -c i18n.commitEncoding=UTF-8 "$@"
}
GIT_AUTHOR_NAME='青木 空'
GIT_AUTHOR_EMAIL='sora.aoki@example.invalid'
GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME
GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
tz=+0900
now=1792285200 # first commit lands one day later: 2026-10-19 10:00 +0900
tick() {
  now=$((now + $1))
  GIT_AUTHOR_DATE="$now $tz"
  GIT_COMMITTER_DATE="$now $tz"
  export GIT_AUTHOR_DATE GIT_COMMITTER_DATE
}
commit() { # subject [body]
  tick 86400
  git add -A
  if [ "$#" -ge 2 ]; then git commit -q -m "$1" -m "$2"; else git commit -q -m "$1"; fi
}
put() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

git init -q
git symbolic-ref HEAD refs/heads/main

# --- commit 1: skeleton -----------------------------------------------------------
put .gitignore <<'EOF'
/data/
/gazou
EOF

put go.mod <<'EOF'
module example.invalid/gazou

go 1.22
EOF

put README.md <<'EOF'
# gazou

画像をアップロードすると、決まった幅のサムネイルを返す小さな HTTP サービスです。
EOF

put CLAUDE.md <<'EOF'
# CLAUDE.md

gazou は画像をアップロードしてサムネイルを返す小さな HTTP サービスです。

## コマンド

- ビルド: `go build ./...`
- テスト: `go test ./...`
- 起動: `go run ./cmd/gazou`（ImageMagick 7 の `magick` コマンドが PATH に必要）
- 整形: `gofmt -w .`

## 規約

- 標準ライブラリだけを使う。外部モジュールは追加しない。
- パッケージは `internal/` の下に置く。`cmd/gazou` は組み立てだけを行う。
- エラーは `fmt.Errorf("...: %w", err)` で包んで返す。ログを出すのはハンドラだけ。
- コメントとコミットメッセージは日本語で書く。識別子は英語。
EOF

put internal/config/config.go <<'EOF'
// Package config は環境変数から設定を読み込む。
package config

import "os"

type Config struct {
	Addr    string
	DataDir string
	Magick  string
}

func Load() Config {
	return Config{
		Addr:    getenv("GAZOU_ADDR", ":8080"),
		DataDir: getenv("GAZOU_DATA_DIR", "./data"),
		Magick:  getenv("GAZOU_MAGICK", "magick"),
	}
}

func getenv(key, def string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return def
}
EOF

commit "プロジェクトの雛形を追加"

# --- commit 2: originals and upload -------------------------------------------
put internal/store/store.go <<'EOF'
// Package store は元画像を内容のハッシュで保存する。
package store

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
)

var ErrNotFound = errors.New("image not found")

var idPattern = regexp.MustCompile(`^[0-9a-f]{64}$`)

type Store struct {
	dir string
}

func New(dir string) (*Store, error) {
	if err := os.MkdirAll(filepath.Join(dir, "originals"), 0o755); err != nil {
		return nil, fmt.Errorf("保存先を作成できない: %w", err)
	}
	return &Store{dir: dir}, nil
}

// Save は内容の SHA-256 を ID として保存する。同じ内容なら同じ ID になる。
func (s *Store) Save(r io.Reader) (string, error) {
	tmp, err := os.CreateTemp(s.dir, "upload-*")
	if err != nil {
		return "", fmt.Errorf("一時ファイルを作成できない: %w", err)
	}
	defer os.Remove(tmp.Name())

	h := sha256.New()
	if _, err := io.Copy(io.MultiWriter(tmp, h), r); err != nil {
		tmp.Close()
		return "", fmt.Errorf("アップロードを書き込めない: %w", err)
	}
	if err := tmp.Close(); err != nil {
		return "", fmt.Errorf("一時ファイルを閉じられない: %w", err)
	}

	id := hex.EncodeToString(h.Sum(nil))
	dst := s.OriginalPath(id)
	if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
		return "", fmt.Errorf("保存先を作成できない: %w", err)
	}
	if err := os.Rename(tmp.Name(), dst); err != nil {
		return "", fmt.Errorf("元画像を保存できない: %w", err)
	}
	return id, nil
}

// OriginalPath は元画像のパスを返す。ID の先頭 2 文字でディレクトリを分ける。
func (s *Store) OriginalPath(id string) string {
	return filepath.Join(s.dir, "originals", id[:2], id)
}

func (s *Store) Open(id string) (*os.File, error) {
	if !ValidID(id) {
		return nil, ErrNotFound
	}
	f, err := os.Open(s.OriginalPath(id))
	if errors.Is(err, os.ErrNotExist) {
		return nil, ErrNotFound
	}
	return f, err
}

func (s *Store) Dir() string { return s.dir }

func ValidID(id string) bool { return idPattern.MatchString(id) }
EOF

put internal/store/store_test.go <<'EOF'
package store

import (
	"errors"
	"strings"
	"testing"
)

func TestSameContentSameID(t *testing.T) {
	s, err := New(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	a, err := s.Save(strings.NewReader("same bytes"))
	if err != nil {
		t.Fatal(err)
	}
	b, err := s.Save(strings.NewReader("same bytes"))
	if err != nil {
		t.Fatal(err)
	}
	if a != b {
		t.Fatalf("同じ内容なのに ID が違う: %s, %s", a, b)
	}
	if !ValidID(a) {
		t.Fatalf("ID の形式が不正: %s", a)
	}
}

func TestOpenUnknown(t *testing.T) {
	s, err := New(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	for _, id := range []string{strings.Repeat("0", 64), "../etc/passwd", ""} {
		if _, err := s.Open(id); !errors.Is(err, ErrNotFound) {
			t.Errorf("Open(%q) = %v, want ErrNotFound", id, err)
		}
	}
}
EOF

put internal/handler/respond.go <<'EOF'
// Package handler は HTTP リクエストを処理する。
package handler

import (
	"encoding/json"
	"net/http"
)

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	json.NewEncoder(w).Encode(body)
}

func writeError(w http.ResponseWriter, status int, message string) {
	writeJSON(w, status, map[string]string{"error": message})
}
EOF

put internal/handler/upload.go <<'EOF'
package handler

import (
	"bytes"
	"errors"
	"io"
	"log"
	"net/http"
	"strings"
	"time"

	"example.invalid/gazou/internal/store"
)

const maxUpload = 10 << 20

type Images struct {
	Store *store.Store
	Log   *log.Logger
}

func (h *Images) Upload(w http.ResponseWriter, r *http.Request) {
	r.Body = http.MaxBytesReader(w, r.Body, maxUpload)
	file, _, err := r.FormFile("file")
	if err != nil {
		writeError(w, http.StatusBadRequest, "file フィールドがないか、10 MiB を超えています")
		return
	}
	defer file.Close()

	head := make([]byte, 512)
	n, _ := io.ReadFull(file, head)
	if !strings.HasPrefix(http.DetectContentType(head[:n]), "image/") {
		writeError(w, http.StatusUnsupportedMediaType, "画像ではありません")
		return
	}
	id, err := h.Store.Save(io.MultiReader(bytes.NewReader(head[:n]), file))
	if err != nil {
		h.Log.Printf("アップロードの保存に失敗: %v", err)
		writeError(w, http.StatusInternalServerError, "保存できませんでした")
		return
	}
	writeJSON(w, http.StatusCreated, map[string]string{"id": id})
}

func (h *Images) Original(w http.ResponseWriter, r *http.Request) {
	f, err := h.Store.Open(r.PathValue("id"))
	if errors.Is(err, store.ErrNotFound) {
		writeError(w, http.StatusNotFound, "画像がありません")
		return
	}
	if err != nil {
		h.Log.Printf("元画像を開けない: %v", err)
		writeError(w, http.StatusInternalServerError, "読み込めませんでした")
		return
	}
	defer f.Close()
	// ID は内容のハッシュなので、同じ URL の中身は変わらない。
	w.Header().Set("Cache-Control", "public, max-age=31536000, immutable")
	http.ServeContent(w, r, "", time.Time{}, f)
}
EOF

put internal/server/server.go <<'EOF'
// Package server はルーティングと共通の middleware を組み立てる。
package server

import (
	"log"
	"net/http"
	"time"

	"example.invalid/gazou/internal/handler"
)

func New(images *handler.Images, logger *log.Logger) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("POST /images", images.Upload)
	mux.HandleFunc("GET /images/{id}", images.Original)
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("ok"))
	})
	return logRequests(logger, mux)
}

type statusRecorder struct {
	http.ResponseWriter
	status int
}

func (s *statusRecorder) WriteHeader(code int) {
	s.status = code
	s.ResponseWriter.WriteHeader(code)
}

func logRequests(logger *log.Logger, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		rec := &statusRecorder{ResponseWriter: w, status: http.StatusOK}
		next.ServeHTTP(rec, r)
		logger.Printf("%s %s %d %s", r.Method, r.URL.Path, rec.status, time.Since(start).Round(time.Millisecond))
	})
}
EOF

put cmd/gazou/main.go <<'EOF'
package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"example.invalid/gazou/internal/config"
	"example.invalid/gazou/internal/handler"
	"example.invalid/gazou/internal/server"
	"example.invalid/gazou/internal/store"
)

func main() {
	cfg := config.Load()
	logger := log.New(os.Stderr, "gazou ", log.LstdFlags)

	st, err := store.New(cfg.DataDir)
	if err != nil {
		logger.Fatal(err)
	}
	images := &handler.Images{Store: st, Log: logger}

	srv := &http.Server{
		Addr:              cfg.Addr,
		Handler:           server.New(images, logger),
		ReadHeaderTimeout: 5 * time.Second,
	}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go func() {
		<-ctx.Done()
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		srv.Shutdown(shutdownCtx)
	}()

	logger.Printf("%s で待ち受けます", cfg.Addr)
	if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		logger.Fatal(err)
	}
}
EOF

commit "元画像の保存とアップロード API を追加"

# --- commit 3: thumbnails -----------------------------------------------------
put internal/thumb/path.go <<'EOF'
package thumb

import (
	"fmt"
	"path/filepath"
)

// Widths は返せるサムネイルの幅。キャッシュが際限なく増えないよう固定する。
var Widths = []int{160, 320, 640}

func allowedWidth(w int) bool {
	for _, a := range Widths {
		if a == w {
			return true
		}
	}
	return false
}

func cachePath(dataDir, id string, width int) string {
	return filepath.Join(dataDir, "thumbs", id[:2], fmt.Sprintf("%s_%d.jpg", id, width))
}

// ETag はサムネイルの ETag を返す。
func ETag(id string, width int) string {
	return fmt.Sprintf(`"%s-%d"`, id[:16], width)
}
EOF

put internal/thumb/convert.go <<'EOF'
package thumb

import (
	"bytes"
	"context"
	"fmt"
	"os/exec"
	"strconv"
	"time"
)

const convertTimeout = 10 * time.Second

// convert は ImageMagick を呼び、src から幅 width の JPEG を dst に書き出す。
func convert(ctx context.Context, magick, src, dst string, width int) error {
	ctx, cancel := context.WithTimeout(ctx, convertTimeout)
	defer cancel()

	args := []string{
		src + "[0]", // アニメーション GIF などは先頭フレームだけ使う
		"-thumbnail", strconv.Itoa(width) + "x>",
		"-quality", "85",
		"jpeg:" + dst,
	}
	cmd := exec.CommandContext(ctx, magick, args...)
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("magick の実行に失敗: %w: %s", err, bytes.TrimSpace(stderr.Bytes()))
	}
	return nil
}
EOF

put internal/thumb/service.go <<'EOF'
// Package thumb はサムネイルの生成とディスクキャッシュを扱う。
package thumb

import (
	"context"
	"errors"
	"fmt"
	"os"
	"path/filepath"

	"example.invalid/gazou/internal/store"
)

var ErrBadWidth = errors.New("width not allowed")

type Service struct {
	store  *store.Store
	magick string
}

func NewService(st *store.Store, magick string) *Service {
	return &Service{store: st, magick: magick}
}

// Get はサムネイルのファイルパスを返す。キャッシュになければ生成する。
func (s *Service) Get(ctx context.Context, id string, width int) (string, error) {
	if !allowedWidth(width) {
		return "", ErrBadWidth
	}
	if !store.ValidID(id) {
		return "", store.ErrNotFound
	}
	dst := cachePath(s.store.Dir(), id, width)
	if _, err := os.Stat(dst); err == nil {
		return dst, nil
	}
	if err := s.render(ctx, id, width, dst); err != nil {
		return "", err
	}
	return dst, nil
}

func (s *Service) render(ctx context.Context, id string, width int, dst string) error {
	src := s.store.OriginalPath(id)
	if _, err := os.Stat(src); errors.Is(err, os.ErrNotExist) {
		return store.ErrNotFound
	}
	if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
		return fmt.Errorf("キャッシュ先を作成できない: %w", err)
	}
	tmp := dst + ".tmp"
	if err := convert(ctx, s.magick, src, tmp, width); err != nil {
		os.Remove(tmp)
		return err
	}
	if err := os.Rename(tmp, dst); err != nil {
		return fmt.Errorf("サムネイルを保存できない: %w", err)
	}
	return nil
}
EOF

put internal/handler/thumb.go <<'EOF'
package handler

import (
	"errors"
	"fmt"
	"net/http"
	"strconv"

	"example.invalid/gazou/internal/store"
	"example.invalid/gazou/internal/thumb"
)

func (h *Images) Thumb(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	width, err := strconv.Atoi(r.URL.Query().Get("w"))
	if err != nil {
		writeError(w, http.StatusBadRequest, "w に幅を指定してください")
		return
	}

	path, err := h.Thumbs.Get(r.Context(), id, width)
	switch {
	case errors.Is(err, thumb.ErrBadWidth):
		writeError(w, http.StatusBadRequest, fmt.Sprintf("幅は %v のいずれかです", thumb.Widths))
		return
	case errors.Is(err, store.ErrNotFound):
		writeError(w, http.StatusNotFound, "画像がありません")
		return
	case err != nil:
		h.Log.Printf("サムネイル生成に失敗 id=%s w=%d: %v", id, width, err)
		writeError(w, http.StatusBadGateway, "サムネイルを作れませんでした")
		return
	}

	w.Header().Set("Content-Type", "image/jpeg")
	w.Header().Set("Cache-Control", "public, max-age=86400")
	w.Header().Set("ETag", thumb.ETag(id, width))
	http.ServeFile(w, r, path)
}
EOF

put internal/handler/upload.go <<'EOF'
package handler

import (
	"bytes"
	"errors"
	"io"
	"log"
	"net/http"
	"strings"
	"time"

	"example.invalid/gazou/internal/store"
	"example.invalid/gazou/internal/thumb"
)

const maxUpload = 10 << 20

type Images struct {
	Store  *store.Store
	Thumbs *thumb.Service
	Log    *log.Logger
}

func (h *Images) Upload(w http.ResponseWriter, r *http.Request) {
	r.Body = http.MaxBytesReader(w, r.Body, maxUpload)
	file, _, err := r.FormFile("file")
	if err != nil {
		writeError(w, http.StatusBadRequest, "file フィールドがないか、10 MiB を超えています")
		return
	}
	defer file.Close()

	head := make([]byte, 512)
	n, _ := io.ReadFull(file, head)
	if !strings.HasPrefix(http.DetectContentType(head[:n]), "image/") {
		writeError(w, http.StatusUnsupportedMediaType, "画像ではありません")
		return
	}
	id, err := h.Store.Save(io.MultiReader(bytes.NewReader(head[:n]), file))
	if err != nil {
		h.Log.Printf("アップロードの保存に失敗: %v", err)
		writeError(w, http.StatusInternalServerError, "保存できませんでした")
		return
	}
	writeJSON(w, http.StatusCreated, map[string]string{"id": id})
}

func (h *Images) Original(w http.ResponseWriter, r *http.Request) {
	f, err := h.Store.Open(r.PathValue("id"))
	if errors.Is(err, store.ErrNotFound) {
		writeError(w, http.StatusNotFound, "画像がありません")
		return
	}
	if err != nil {
		h.Log.Printf("元画像を開けない: %v", err)
		writeError(w, http.StatusInternalServerError, "読み込めませんでした")
		return
	}
	defer f.Close()
	// ID は内容のハッシュなので、同じ URL の中身は変わらない。
	w.Header().Set("Cache-Control", "public, max-age=31536000, immutable")
	http.ServeContent(w, r, "", time.Time{}, f)
}
EOF

put internal/server/server.go <<'EOF'
// Package server はルーティングと共通の middleware を組み立てる。
package server

import (
	"log"
	"net/http"
	"time"

	"example.invalid/gazou/internal/handler"
)

func New(images *handler.Images, logger *log.Logger) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("POST /images", images.Upload)
	mux.HandleFunc("GET /images/{id}", images.Original)
	mux.HandleFunc("GET /images/{id}/thumb", images.Thumb)
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("ok"))
	})
	return logRequests(logger, mux)
}

type statusRecorder struct {
	http.ResponseWriter
	status int
}

func (s *statusRecorder) WriteHeader(code int) {
	s.status = code
	s.ResponseWriter.WriteHeader(code)
}

func logRequests(logger *log.Logger, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		rec := &statusRecorder{ResponseWriter: w, status: http.StatusOK}
		next.ServeHTTP(rec, r)
		logger.Printf("%s %s %d %s", r.Method, r.URL.Path, rec.status, time.Since(start).Round(time.Millisecond))
	})
}
EOF

put cmd/gazou/main.go <<'EOF'
package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"example.invalid/gazou/internal/config"
	"example.invalid/gazou/internal/handler"
	"example.invalid/gazou/internal/server"
	"example.invalid/gazou/internal/store"
	"example.invalid/gazou/internal/thumb"
)

func main() {
	cfg := config.Load()
	logger := log.New(os.Stderr, "gazou ", log.LstdFlags)

	st, err := store.New(cfg.DataDir)
	if err != nil {
		logger.Fatal(err)
	}
	images := &handler.Images{
		Store:  st,
		Thumbs: thumb.NewService(st, cfg.Magick),
		Log:    logger,
	}

	srv := &http.Server{
		Addr:              cfg.Addr,
		Handler:           server.New(images, logger),
		ReadHeaderTimeout: 5 * time.Second,
	}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go func() {
		<-ctx.Done()
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		srv.Shutdown(shutdownCtx)
	}()

	logger.Printf("%s で待ち受けます", cfg.Addr)
	if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		logger.Fatal(err)
	}
}
EOF

commit "ImageMagick によるサムネイル生成を追加" "サムネイルは初回リクエスト時に magick コマンドで作り、data/thumbs に
キャッシュする。幅は 160・320・640 に限定する。"

# --- commit 4: variant in cache path and ETag -------------------------------------
put internal/thumb/path.go <<'EOF'
package thumb

import (
	"fmt"
	"path/filepath"
)

// variant はキャッシュのパスと ETag に入る。
const variant = "v2"

// Widths は返せるサムネイルの幅。キャッシュが際限なく増えないよう固定する。
var Widths = []int{160, 320, 640}

func allowedWidth(w int) bool {
	for _, a := range Widths {
		if a == w {
			return true
		}
	}
	return false
}

func cachePath(dataDir, id string, width int) string {
	return filepath.Join(dataDir, "thumbs", variant, id[:2], fmt.Sprintf("%s_%d.jpg", id, width))
}

// ETag はサムネイルの ETag を返す。
func ETag(id string, width int) string {
	return fmt.Sprintf(`"%s-%s-%d"`, variant, id[:16], width)
}
EOF

put internal/thumb/path_test.go <<'EOF'
package thumb

import (
	"path/filepath"
	"strings"
	"testing"
)

const testID = "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"

func TestAllowedWidth(t *testing.T) {
	for _, w := range Widths {
		if !allowedWidth(w) {
			t.Errorf("allowedWidth(%d) = false", w)
		}
	}
	for _, w := range []int{0, 100, 1000} {
		if allowedWidth(w) {
			t.Errorf("allowedWidth(%d) = true", w)
		}
	}
}

func TestCachePathStaysUnderDataDir(t *testing.T) {
	dir := t.TempDir()
	p := cachePath(dir, testID, 320)
	if !strings.HasPrefix(p, filepath.Join(dir, "thumbs")+string(filepath.Separator)) {
		t.Fatalf("キャッシュが data/thumbs の外にある: %s", p)
	}
}

func TestETagDiffersByWidth(t *testing.T) {
	if ETag(testID, 160) == ETag(testID, 320) {
		t.Fatal("幅が違うのに ETag が同じ")
	}
}
EOF

put internal/thumb/convert.go <<'EOF'
package thumb

import (
	"bytes"
	"context"
	"fmt"
	"os/exec"
	"strconv"
	"time"
)

const convertTimeout = 10 * time.Second

// convert は ImageMagick を呼び、src から幅 width の JPEG を dst に書き出す。
func convert(ctx context.Context, magick, src, dst string, width int) error {
	ctx, cancel := context.WithTimeout(ctx, convertTimeout)
	defer cancel()

	args := []string{
		src + "[0]", // アニメーション GIF などは先頭フレームだけ使う
		"-auto-orient",
		"-thumbnail", strconv.Itoa(width) + "x>",
		"-strip",
		"-quality", "82",
		"jpeg:" + dst,
	}
	cmd := exec.CommandContext(ctx, magick, args...)
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("magick の実行に失敗: %w: %s", err, bytes.TrimSpace(stderr.Bytes()))
	}
	return nil
}
EOF

commit "スマホ写真の向きを補正し、キャッシュに variant を導入" "EXIF の向きを無視していたため、スマホで縦に撮った写真のサムネイルが
横倒しになっていた。-auto-orient を付け、ついでに -strip で位置情報など
のメタデータを落とし、品質を 82 に下げた。

既存のキャッシュは横倒しのまま残り、ETag も変わらないのでブラウザも
取り直さない。そこでキャッシュのパスと ETag に variant を入れ、v2 とした。

今後 convert.go の引数（向き、リサイズ方法、品質、メタデータの扱い）を
変えるときは、必ず path.go の variant を上げること。上げ忘れても
エラーにはならず、古いサムネイルと新しいサムネイルが黙って混在する。"

# --- commit 5: single flight ----------------------------------------------------
put internal/thumb/service.go <<'EOF'
// Package thumb はサムネイルの生成とディスクキャッシュを扱う。
package thumb

import (
	"context"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sync"

	"example.invalid/gazou/internal/store"
)

var ErrBadWidth = errors.New("width not allowed")

type Service struct {
	store  *store.Store
	magick string

	mu       sync.Mutex
	inflight map[string]*call
}

type call struct {
	done chan struct{}
	err  error
}

func NewService(st *store.Store, magick string) *Service {
	return &Service{store: st, magick: magick, inflight: make(map[string]*call)}
}

// Get はサムネイルのファイルパスを返す。キャッシュになければ生成する。
func (s *Service) Get(ctx context.Context, id string, width int) (string, error) {
	if !allowedWidth(width) {
		return "", ErrBadWidth
	}
	if !store.ValidID(id) {
		return "", store.ErrNotFound
	}
	dst := cachePath(s.store.Dir(), id, width)
	if _, err := os.Stat(dst); err == nil {
		return dst, nil
	}
	if err := s.generate(ctx, id, width, dst); err != nil {
		return "", err
	}
	return dst, nil
}

// generate は同じサムネイルへの同時リクエストで magick を 1 回だけ起動する。
func (s *Service) generate(ctx context.Context, id string, width int, dst string) error {
	s.mu.Lock()
	if c, ok := s.inflight[dst]; ok {
		s.mu.Unlock()
		<-c.done
		return c.err
	}
	c := &call{done: make(chan struct{})}
	s.inflight[dst] = c
	s.mu.Unlock()

	c.err = s.render(ctx, id, width, dst)
	close(c.done)

	s.mu.Lock()
	delete(s.inflight, dst)
	s.mu.Unlock()
	return c.err
}

func (s *Service) render(ctx context.Context, id string, width int, dst string) error {
	src := s.store.OriginalPath(id)
	if _, err := os.Stat(src); errors.Is(err, os.ErrNotExist) {
		return store.ErrNotFound
	}
	if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
		return fmt.Errorf("キャッシュ先を作成できない: %w", err)
	}
	tmp := dst + ".tmp"
	if err := convert(ctx, s.magick, src, tmp, width); err != nil {
		os.Remove(tmp)
		return err
	}
	if err := os.Rename(tmp, dst); err != nil {
		return fmt.Errorf("サムネイルを保存できない: %w", err)
	}
	return nil
}
EOF

commit "同じサムネイルの同時生成を 1 回にまとめる" "公開直後に同じ画像へリクエストが集中すると、magick が同じ出力先に
並行して書き込み、CPU を使い切っていた。"

# --- commit 6: README -------------------------------------------------------------
put README.md <<'EOF'
# gazou

画像をアップロードすると、決まった幅のサムネイルを返す小さな HTTP サービスです。

## 必要なもの

- Go 1.22 以上
- ImageMagick 7（`magick` コマンド）

## 起動

```bash
GAZOU_ADDR=:8080 GAZOU_DATA_DIR=./data go run ./cmd/gazou
```

## API

| メソッド | パス | 説明 |
|---|---|---|
| POST | `/images` | 画像をアップロードする。multipart の `file` フィールド、最大 10 MiB。`{"id": "..."}` を返す |
| GET | `/images/{id}` | 元画像を返す |
| GET | `/images/{id}/thumb?w=320` | JPEG のサムネイルを返す。幅は 160・320・640 のいずれか |
| GET | `/healthz` | 死活確認 |

ID は画像の内容の SHA-256 なので、同じ画像を何度アップロードしても同じ ID になります。

## 設定

| 環境変数 | 既定値 | 説明 |
|---|---|---|
| `GAZOU_ADDR` | `:8080` | 待ち受けアドレス |
| `GAZOU_DATA_DIR` | `./data` | 元画像とサムネイルの保存先 |
| `GAZOU_MAGICK` | `magick` | ImageMagick のコマンド名またはパス |

## データの置き場所

```
data/
  originals/ab/abcd…      元画像（ファイル名は ID）
  thumbs/v2/ab/abcd…_320.jpg
```

サムネイルはいつ消しても、次のリクエストで作り直されます。
EOF

commit "README に API と設定を追記"
