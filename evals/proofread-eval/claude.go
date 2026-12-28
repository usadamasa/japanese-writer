package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"strings"
	"time"
)

const (
	mainModel   = "claude-opus-5-6"
	effort      = "high"
	callTimeout = 30 * time.Minute
)

// judgeModels は判定役のモデル｡推敲する Opus と同じモデルには判定させない｡
var judgeModels = []string{"claude-fable-5-2"}

// call は claude -p の 1 回の呼び出し｡
type call struct {
	Dir       string
	Prompt    string
	Model     string
	Tools     string   // --tools の値｡空なら道具を使わせない
	Allowed   []string // 確認なしで許す道具
	PluginDir string
	Schema    string
	BudgetUSD float64
}

// reply は stream-json から取り出した結果｡Raw は保存用の全行｡
type reply struct {
	Text       string
	Structured json.RawMessage
	CostUSD    float64
	Turns      int
	Model      string // 最後に応答したモデル
	Denials    int
	Plugins    []plugin
	Findings   *findings
	Raw        []byte
}

type plugin struct {
	Name string `json:"name"`
	Path string `json:"path"`
}

// findings は proofreader subagent が返す JSON のうち、集計に使う部分｡
type findings struct {
	Tier1 []finding `json:"tier1_applied"`
	Tier2 []finding `json:"tier2_proposals"`
	Tier3 []finding `json:"tier3_warnings"`
}

type finding struct {
	Category string `json:"category,omitempty"`
	Rule     string `json:"rule,omitempty"`
}

// claudeArgs は利用者の設定・CLAUDE.md・MCP・入れてある plugin を読ませない引数を組む｡
// 認証だけは手元の Claude Code のログインを使う｡
func claudeArgs(c call) []string {
	args := []string{
		"-p", "--output-format", "stream-json", "--verbose",
		"--setting-sources=", "--strict-mcp-config", "--no-session-persistence",
		"--model", c.Model, "--effort", effort,
		"--max-budget-usd", fmt.Sprintf("%.2f", c.BudgetUSD),
		"--tools", c.Tools,
	}
	if c.Tools != "" {
		args = append(args, "--permission-mode", "acceptEdits")
	}
	if len(c.Allowed) > 0 {
		args = append(args, "--allowedTools", strings.Join(c.Allowed, ","))
	}
	if c.PluginDir != "" {
		args = append(args, "--plugin-dir", c.PluginDir)
	}
	if c.Schema != "" {
		args = append(args, "--json-schema", c.Schema)
	}
	return args
}

// childEnv は、Claude Code の中から起動したときに親のセッションの状態を引き継がないようにする｡
func childEnv(env []string) []string {
	keep := []string{"CLAUDE_CONFIG_DIR=", "CLAUDE_CODE_OAUTH_TOKEN="}
	var out []string
	for _, kv := range env {
		inherited := strings.HasPrefix(kv, "CLAUDECODE=") || strings.HasPrefix(kv, "CLAUDE_")
		for _, k := range keep {
			if strings.HasPrefix(kv, k) {
				inherited = false
			}
		}
		if !inherited {
			out = append(out, kv)
		}
	}
	return append(out, "CLAUDE_CODE_DISABLE_AUTO_MEMORY=1")
}

func runClaude(bin string, c call) (reply, error) {
	ctx, cancel := context.WithTimeout(context.Background(), callTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, bin, claudeArgs(c)...)
	cmd.Dir = c.Dir
	cmd.Env = childEnv(os.Environ())
	cmd.Stdin = strings.NewReader(c.Prompt)
	cmd.WaitDelay = 10 * time.Second
	var stdout, stderr bytes.Buffer
	cmd.Stdout, cmd.Stderr = &stdout, &stderr
	runErr := cmd.Run()

	r, parseErr := parseStream(stdout.Bytes())
	if parseErr != nil {
		return r, errors.Join(parseErr, runErr, errors.New(strings.TrimSpace(stderr.String())))
	}
	if runErr != nil {
		return r, fmt.Errorf("claude が失敗しました: %w: %s", runErr, strings.TrimSpace(stderr.String()))
	}
	return r, nil
}

type streamEvent struct {
	Type       string          `json:"type"`
	Subtype    string          `json:"subtype"`
	Plugins    []plugin        `json:"plugins"`
	Message    json.RawMessage `json:"message"`
	IsError    bool            `json:"is_error"`
	Result     string          `json:"result"`
	Structured json.RawMessage `json:"structured_output"`
	CostUSD    float64         `json:"total_cost_usd"`
	Turns      int             `json:"num_turns"`
	Denials    []any           `json:"permission_denials"`
}

func parseStream(raw []byte) (reply, error) {
	r := reply{Raw: raw}
	finished := false
	reader := bufio.NewReader(bytes.NewReader(raw))
	for {
		line, readErr := reader.ReadBytes('\n')
		if len(bytes.TrimSpace(line)) > 0 {
			var ev streamEvent
			if err := json.Unmarshal(line, &ev); err != nil {
				return r, fmt.Errorf("stream-json の行を読めません: %w", err)
			}
			switch ev.Type {
			case "system":
				if ev.Subtype == "init" {
					r.Plugins = ev.Plugins
				}
			case "assistant":
				var m struct {
					Model string `json:"model"`
				}
				if json.Unmarshal(ev.Message, &m) == nil && m.Model != "" {
					r.Model = m.Model
				}
			case "user":
				if f := findingsIn(ev.Message); f != nil {
					r.Findings = f
				}
			case "result":
				finished = true
				r.Text, r.Structured = ev.Result, ev.Structured
				r.CostUSD, r.Turns, r.Denials = ev.CostUSD, ev.Turns, len(ev.Denials)
				if ev.IsError || ev.Subtype != "success" {
					return r, fmt.Errorf("claude がエラーを返しました (%s): %s", ev.Subtype, ev.Result)
				}
			}
		}
		if readErr != nil {
			break
		}
	}
	if !finished {
		return r, errors.New("claude の出力に result がありません")
	}
	return r, nil
}

// findingsIn は、proofreader が返した scan の JSON を探す｡無ければ nil｡
// subagent が前面で動けば tool_result に、背後で動けば完了の通知の本文に載るので、両方を見る｡
func findingsIn(message json.RawMessage) *findings {
	var m struct {
		Content json.RawMessage `json:"content"`
	}
	if json.Unmarshal(message, &m) != nil {
		return nil
	}
	texts := textsOf(m.Content)
	var blocks []struct {
		Content json.RawMessage `json:"content"`
	}
	if json.Unmarshal(m.Content, &blocks) == nil {
		for _, b := range blocks {
			texts = append(texts, textsOf(b.Content)...)
		}
	}
	for _, text := range texts {
		if f := decodeFindings(text); f != nil {
			return f
		}
	}
	return nil
}

func textsOf(content json.RawMessage) []string {
	var s string
	if json.Unmarshal(content, &s) == nil {
		return []string{s}
	}
	var parts []struct {
		Text string `json:"text"`
	}
	if json.Unmarshal(content, &parts) != nil {
		return nil
	}
	var out []string
	for _, p := range parts {
		out = append(out, p.Text)
	}
	return out
}

// decodeFindings は前後に説明やコードフェンスが付いた JSON も読む｡
// proofreader.md を Read した結果にも同じキーの例が載るが、そちらは行番号が付いて JSON として読めない｡
func decodeFindings(text string) *findings {
	if !strings.Contains(text, `"tier2_proposals"`) {
		return nil
	}
	for i := strings.IndexByte(text, '{'); i >= 0; {
		var keys map[string]json.RawMessage
		if json.NewDecoder(strings.NewReader(text[i:])).Decode(&keys) == nil {
			if _, ok := keys["tier2_proposals"]; ok {
				var f findings
				if json.NewDecoder(strings.NewReader(text[i:])).Decode(&f) == nil {
					return &f
				}
			}
		}
		next := strings.IndexByte(text[i+1:], '{')
		if next < 0 {
			return nil
		}
		i += 1 + next
	}
	return nil
}
