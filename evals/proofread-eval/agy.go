package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os/exec"
	"strings"
	"time"
)

// judgeModels は判定役のモデル｡推敲するのが Claude なので、Claude らしい文を好む偏りを避けて Gemini に判定させる｡
var judgeModels = []string{"gemini-helium-high"}

const judgeTimeout = 10 * time.Minute

// agySettings は、判定役に道具を使わせない｡渡した文だけで判定させ、手元のファイルを読ませないため｡
const agySettings = `{"permissions":{"deny":["command(*)","write_file(*)","read_file(*)","read_url(*)","execute_url(*)","mcp(*)"]}}`

func agyArgs(model, prompt, schema string) []string {
	return []string{
		"--model", model, "--output-format", "json", "--json-schema", schema,
		"--settings", agySettings, "--disable-slash-commands", "--print-timeout", judgeTimeout.String(),
		"-p", prompt,
	}
}

func runAgy(bin, dir, model, prompt, schema string) (reply, error) {
	ctx, cancel := context.WithTimeout(context.Background(), judgeTimeout+time.Minute)
	defer cancel()
	cmd := exec.CommandContext(ctx, bin, agyArgs(model, prompt, schema)...)
	cmd.Dir = dir
	cmd.WaitDelay = 10 * time.Second
	var stdout, stderr bytes.Buffer
	cmd.Stdout, cmd.Stderr = &stdout, &stderr
	runErr := cmd.Run()

	r := reply{Raw: stdout.Bytes()}
	var out struct {
		Status     string          `json:"status"`
		Error      json.RawMessage `json:"error"`
		Structured json.RawMessage `json:"structured_output"`
		Turns      int             `json:"num_turns"`
		Usage      struct {
			Total int `json:"total_tokens"`
		} `json:"usage"`
	}
	parseErr := json.Unmarshal(stdout.Bytes(), &out)
	r.Structured, r.Turns, r.Tokens = out.Structured, out.Turns, out.Usage.Total
	switch {
	case runErr != nil:
		return r, fmt.Errorf("agy が失敗しました: %w: %s %s", runErr, out.Error, strings.TrimSpace(stderr.String()))
	case parseErr != nil:
		return r, errors.Join(errors.New("agy の出力を JSON として読めません"), parseErr)
	case out.Status != "SUCCESS":
		return r, fmt.Errorf("agy がエラーを返しました (%s): %s", out.Status, out.Error)
	}
	return r, nil
}
