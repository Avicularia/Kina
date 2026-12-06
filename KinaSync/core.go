// Kina Sync: carries each PC's Kina_Sync.lua copy through a cloud folder, so Kina on the other
// PC can merge it at login. It never touches Kina.lua (Kina's main save), only works while
// WoW is closed, writes only its own PC's file in the cloud folder, and keeps backups.
//
// Per WoW account folder (WTF\Account\<name>):
//   local  <acct>\SavedVariables\Kina_Sync.lua   KinaSyncOut (this PC writes it, via Kina)
//                                                KinaSyncIn  (we fill it: every other PC's Out)
//   cloud  <cloud>\<acct>\<pc>.lua               each PC's KinaSyncOut, written only by that PC
//          <cloud>\<acct>\backup\...             the last 10 versions of each
package main

import (
	"bytes"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

const fileName = "Kina_Sync.lua"
const keepBackups = 10

var topLine = regexp.MustCompile(`^([A-Za-z_][A-Za-z0-9_]*) = `)
var pcField = regexp.MustCompile(`\["pc"\] = "([0-9a-z]{6,32})"`)
var safeName = regexp.MustCompile(`^[0-9a-z]{6,32}$`)

// splitBlocks: a saved-variables file is "Name = value" blocks, each starting at the left
// edge (nested lines start with "[" or "}" or a value, never "Name = ").
func splitBlocks(text string) map[string]string {
	out := map[string]string{}
	lines := strings.Split(strings.ReplaceAll(text, "\r\n", "\n"), "\n")
	name := ""
	var cur []string
	flush := func() {
		if name != "" {
			out[name] = strings.TrimRight(strings.Join(cur, "\n"), "\n ")
		}
	}
	for _, l := range lines {
		if m := topLine.FindStringSubmatch(l); m != nil {
			flush()
			name = m[1]
			cur = []string{strings.TrimPrefix(l, m[0])}
			continue
		}
		if name != "" {
			cur = append(cur, l)
		}
	}
	flush()
	return out
}

// balanced: a value must open and close its braces (a half-written file is skipped)
func balanced(v string) bool {
	v = strings.TrimSpace(v)
	if v == "" || v == "nil" {
		return false
	}
	depth, inStr := 0, false
	var q byte
	for i := 0; i < len(v); i++ {
		c := v[i]
		if inStr {
			if c == '\\' {
				i++
			} else if c == q {
				inStr = false
			}
			continue
		}
		switch c {
		case '"', '\'':
			inStr, q = true, c
		case '{':
			depth++
		case '}':
			depth--
			if depth < 0 {
				return false
			}
		}
	}
	return depth == 0 && !inStr && strings.HasPrefix(v, "{") && strings.HasSuffix(v, "}")
}

func pcOf(out string) string {
	if m := pcField.FindStringSubmatch(out); m != nil {
		return m[1]
	}
	return ""
}

// writeAtomic: write to a temp file, then swap it in (a crash never leaves half a file)
func writeAtomic(path string, data []byte) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	tmp := path + ".kinasync-tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return err
	}
	return os.Rename(tmp, path)
}

func backup(dir, pc string, data []byte, now time.Time) {
	bdir := filepath.Join(dir, "backup")
	_ = os.MkdirAll(bdir, 0o755)
	_ = os.WriteFile(filepath.Join(bdir, fmt.Sprintf("%s-%s.lua", pc, now.Format("20060102-150405"))), data, 0o644)
	ents, _ := os.ReadDir(bdir)
	var mine []string
	for _, e := range ents {
		if strings.HasPrefix(e.Name(), pc+"-") {
			mine = append(mine, e.Name())
		}
	}
	sort.Strings(mine)
	for len(mine) > keepBackups {
		_ = os.Remove(filepath.Join(bdir, mine[0]))
		mine = mine[1:]
	}
}

type Result struct {
	Account  string
	Sent     bool
	Received []string
	Note     string
}

// syncAccount: one WoW account folder against its cloud folder. Call only while WoW is closed.
func syncAccount(acctDir, cloudRoot string, now time.Time) (Result, error) {
	acct := filepath.Base(acctDir)
	res := Result{Account: acct}
	local := filepath.Join(acctDir, "SavedVariables", fileName)
	raw, err := os.ReadFile(local)
	if errors.Is(err, os.ErrNotExist) {
		res.Note = "no Kina_Sync file yet (log in once with Kina 2.3.0 or newer)"
		return res, nil
	}
	if err != nil {
		return res, err
	}
	blocks := splitBlocks(string(raw))
	out := blocks["KinaSyncOut"]
	pc := ""
	if balanced(out) {
		pc = pcOf(out)
	}
	cdir := filepath.Join(cloudRoot, acct)
	// 1) this PC's copy up to the cloud (only when it changed)
	if pc != "" {
		dst := filepath.Join(cdir, pc+".lua")
		body := []byte("KinaSyncOut = " + out + "\n")
		old, _ := os.ReadFile(dst)
		if !bytes.Equal(old, body) {
			if err := writeAtomic(dst, body); err != nil {
				return res, err
			}
			backup(cdir, pc, body, now)
			res.Sent = true
		}
	} else if strings.TrimSpace(out) != "" {
		res.Note = "this PC's copy looks unfinished: skipped until Kina writes it again"
	}
	// 2) every other PC's copy into KinaSyncIn
	ents, _ := os.ReadDir(cdir)
	type in struct{ pc, body string }
	var ins []in
	for _, e := range ents {
		n := e.Name()
		if e.IsDir() || !strings.HasSuffix(n, ".lua") {
			continue
		}
		other := strings.TrimSuffix(n, ".lua")
		if other == pc || !safeName.MatchString(other) {
			continue
		}
		b, err := os.ReadFile(filepath.Join(cdir, n))
		if err != nil {
			continue
		}
		ob := splitBlocks(string(b))["KinaSyncOut"]
		if !balanced(ob) || pcOf(ob) != other {
			continue // half-uploaded or not what it says it is
		}
		ins = append(ins, in{other, ob})
	}
	sort.Slice(ins, func(i, j int) bool { return ins[i].pc < ins[j].pc })
	var sb strings.Builder
	if strings.TrimSpace(out) != "" {
		sb.WriteString("KinaSyncOut = " + out + "\n")
	}
	if len(ins) == 0 {
		sb.WriteString("KinaSyncIn = nil\n")
	} else {
		sb.WriteString("KinaSyncIn = {\n")
		for _, x := range ins {
			sb.WriteString(fmt.Sprintf("[%q] = %s,\n", x.pc, x.body))
			res.Received = append(res.Received, x.pc)
		}
		sb.WriteString("}\n")
	}
	// keep any other top-level values the file had
	var others []string
	for k := range blocks {
		if k != "KinaSyncOut" && k != "KinaSyncIn" {
			others = append(others, k)
		}
	}
	sort.Strings(others)
	for _, k := range others {
		sb.WriteString(k + " = " + blocks[k] + "\n")
	}
	next := []byte(sb.String())
	if !bytes.Equal(bytes.ReplaceAll(raw, []byte("\r\n"), []byte("\n")), next) {
		_ = os.WriteFile(local+".bak", raw, 0o644)
		if err := writeAtomic(local, next); err != nil {
			return res, err
		}
	} else {
		res.Received = nil // nothing new
	}
	return res, nil
}

// accounts: every WTF\Account\<name> folder under the given WTF folders
func accounts(wtfDirs []string) []string {
	var out []string
	for _, w := range wtfDirs {
		ents, err := os.ReadDir(filepath.Join(w, "Account"))
		if err != nil {
			continue
		}
		for _, e := range ents {
			if e.IsDir() && e.Name() != "SavedVariables" {
				p := filepath.Join(w, "Account", e.Name())
				// a folder linked somewhere else (the old shared-folder setup) is left alone
				if real, err := filepath.EvalSymlinks(p); err == nil && !strings.EqualFold(filepath.Clean(real), filepath.Clean(p)) {
					continue
				}
				sv := filepath.Join(p, "SavedVariables")
				if real, err := filepath.EvalSymlinks(sv); err == nil && !strings.EqualFold(filepath.Clean(real), filepath.Clean(sv)) {
					continue
				}
				out = append(out, p)
			}
		}
	}
	return out
}

// syncAll: every account; wowRunning is checked again right before each account
func syncAll(wtfDirs []string, cloudRoot string, wowRunning func() bool, logf func(string, ...any)) {
	for _, a := range accounts(wtfDirs) {
		if wowRunning() {
			return
		}
		r, err := syncAccount(a, cloudRoot, time.Now())
		if err != nil {
			logf("%s: error: %v", filepath.Base(a), err)
			continue
		}
		if r.Sent {
			logf("%s: sent this PC's copy", r.Account)
		}
		if len(r.Received) > 0 {
			logf("%s: brought in %s", r.Account, strings.Join(r.Received, ", "))
		}
		if r.Note != "" {
			logf("%s: %s", r.Account, r.Note)
		}
	}
}
