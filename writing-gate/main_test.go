package main

import (
	"encoding/json"
	"io"
	"os"
	"path/filepath"
	"testing"

	"github.com/usadamasa/japanese-writer/writing-gate/internal/prose"
)

// captureStdout は fn の実行中に stdout へ書かれた内容を返す｡
func captureStdout(t *testing.T, fn func() error) (string, error) {
	t.Helper()
	stdout := os.Stdout
	r, w, err := os.Pipe()
	if err != nil {
		t.Fatalf("Pipe: %v", err)
	}
	os.Stdout = w
	runErr := fn()
	_ = w.Close()
	os.Stdout = stdout
	out, err := io.ReadAll(r)
	if err != nil {
		t.Fatalf("ReadAll: %v", err)
	}
	return string(out), runErr
}

func TestRulesFlagRejected(t *testing.T) {
	dir := t.TempDir()
	md := writeTestFile(t, dir, "doc.md", "設定を分割した｡\n")
	transcript := writeTestFile(t, dir, "t.jsonl", toolUseLine("Write", md)+"\n")
	rulesPath := writeTestFile(t, dir, "rules.json", `{}`)

	t.Run("scan", func(t *testing.T) {
		_, err := captureStdout(t, func() error {
			return runScan([]string{"--rules", rulesPath, md})
		})
		if err == nil {
			t.Error("--rules を受け付けている")
		}
	})

	t.Run("gate", func(t *testing.T) {
		_, err := captureStdout(t, func() error {
			return runGate([]string{"--transcript", transcript, "--rules", rulesPath})
		})
		if err == nil {
			t.Error("--rules を受け付けている")
		}
	})
}

func TestUserRulesFileIgnored(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	writeTestFile(t, home, filepath.Join(".claude", "writing-gate-rules.json"),
		`{"phrase_rules":[{"id":"team-jargon","severity":"error","message":"社内語","patterns":["よしなに"]}]}`)
	md := writeTestFile(t, t.TempDir(), "doc.md", "よしなに調整する｡\n")

	out, err := captureStdout(t, func() error {
		return runScan([]string{"--format", "json", md})
	})
	if err != nil {
		t.Fatalf("runScan: %v", err)
	}
	var got struct {
		Findings []prose.Finding `json:"findings"`
	}
	if err := json.Unmarshal([]byte(out), &got); err != nil {
		t.Fatalf("出力が JSON ではありません: %v\n%s", err, out)
	}
	for _, f := range got.Findings {
		if f.RuleID == "team-jargon" {
			t.Errorf("~/.claude/writing-gate-rules.json のルールが効いている: %+v", f)
		}
	}
}
