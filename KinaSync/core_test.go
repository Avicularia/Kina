package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

const outDesk = `KinaSyncOut = {
["realms"] = {
["CAMWOW"] = {
["pc"] = "desk000001",
["seq"] = 5,
["data"] = {
["note"] = "a } brace and a \" quote in text",
},
},
},
["pc"] = "desk000001",
["seq"] = 5,
}
KinaSyncIn = nil
`

const outLap = `KinaSyncOut = {
["realms"] = {
},
["pc"] = "lap0000001",
["seq"] = 9,
}
`

func setupDirs(t *testing.T) (wtf, cloud, acct string) {
	root := t.TempDir()
	wtf = filepath.Join(root, "PC1", "WTF")
	cloud = filepath.Join(root, "Cloud", "Kina Sync")
	acct = filepath.Join(wtf, "Account", "123#1")
	if err := os.MkdirAll(filepath.Join(acct, "SavedVariables"), 0o755); err != nil {
		t.Fatal(err)
	}
	return
}

func TestSendAndReceive(t *testing.T) {
	_, cloud, acct := setupDirs(t)
	local := filepath.Join(acct, "SavedVariables", fileName)
	os.WriteFile(local, []byte(outDesk), 0o644)
	// Kina's main save sits next to it and must never change
	main := filepath.Join(acct, "SavedVariables", "Kina.lua")
	os.WriteFile(main, []byte("KinaDB = {}\n"), 0o644)
	// the laptop's copy is already in the cloud
	os.MkdirAll(filepath.Join(cloud, "123#1"), 0o755)
	os.WriteFile(filepath.Join(cloud, "123#1", "lap0000001.lua"), []byte(outLap), 0o644)

	r, err := syncAccount(acct, cloud, time.Now())
	if err != nil {
		t.Fatal(err)
	}
	if !r.Sent {
		t.Fatal("this PC's copy should go up")
	}
	up, _ := os.ReadFile(filepath.Join(cloud, "123#1", "desk000001.lua"))
	if !strings.Contains(string(up), `"desk000001"`) || !strings.HasPrefix(string(up), "KinaSyncOut = {") {
		t.Fatalf("cloud copy wrong:\n%s", up)
	}
	got, _ := os.ReadFile(local)
	g := string(got)
	if !strings.Contains(g, `KinaSyncIn = {`) || !strings.Contains(g, `["lap0000001"] = {`) {
		t.Fatalf("KinaSyncIn missing the laptop:\n%s", g)
	}
	if !strings.Contains(g, `a } brace and a \" quote`) {
		t.Fatal("this PC's own copy must be kept intact")
	}
	if b, _ := os.ReadFile(main); string(b) != "KinaDB = {}\n" {
		t.Fatal("Kina.lua must never change")
	}
	if _, err := os.Stat(local + ".bak"); err != nil {
		t.Fatal("a .bak of the old file is kept")
	}
	// again: nothing new, nothing written
	r2, _ := syncAccount(acct, cloud, time.Now())
	if r2.Sent || len(r2.Received) > 0 {
		t.Fatalf("second pass should change nothing: %+v", r2)
	}
	if !balanced(splitBlocks(g)["KinaSyncIn"]) {
		t.Fatal("KinaSyncIn must be a whole table")
	}
}

func TestHalfUploadedSkipped(t *testing.T) {
	_, cloud, acct := setupDirs(t)
	os.WriteFile(filepath.Join(acct, "SavedVariables", fileName), []byte(outDesk), 0o644)
	os.MkdirAll(filepath.Join(cloud, "123#1"), 0o755)
	half := outLap[:len(outLap)/2]
	os.WriteFile(filepath.Join(cloud, "123#1", "lap0000001.lua"), []byte(half), 0o644)
	// and a file that claims to be another PC
	os.WriteFile(filepath.Join(cloud, "123#1", "fake000001.lua"), []byte(outLap), 0o644)
	r, err := syncAccount(acct, cloud, time.Now())
	if err != nil {
		t.Fatal(err)
	}
	if len(r.Received) != 0 {
		t.Fatalf("half-uploaded or mislabelled copies must be skipped: %v", r.Received)
	}
}

func TestNoFileYet(t *testing.T) {
	_, cloud, acct := setupDirs(t)
	r, err := syncAccount(acct, cloud, time.Now())
	if err != nil || r.Note == "" {
		t.Fatalf("no file: a note, no error (%v)", err)
	}
}

func TestUnfinishedOwnCopyNotSent(t *testing.T) {
	_, cloud, acct := setupDirs(t)
	os.WriteFile(filepath.Join(acct, "SavedVariables", fileName), []byte(outDesk[:60]), 0o644)
	r, _ := syncAccount(acct, cloud, time.Now())
	if r.Sent {
		t.Fatal("an unfinished copy must not go up")
	}
}

func TestBackupsCapped(t *testing.T) {
	dir := t.TempDir()
	base := time.Now()
	for i := 0; i < 15; i++ {
		backup(dir, "desk000001", []byte("x"), base.Add(time.Duration(i)*time.Second))
	}
	ents, _ := os.ReadDir(filepath.Join(dir, "backup"))
	if len(ents) != keepBackups {
		t.Fatalf("want %d backups, got %d", keepBackups, len(ents))
	}
}

func TestWoWRunningStops(t *testing.T) {
	wtf, cloud, acct := setupDirs(t)
	os.WriteFile(filepath.Join(acct, "SavedVariables", fileName), []byte(outDesk), 0o644)
	syncAll([]string{wtf}, cloud, func() bool { return true }, t.Logf)
	if _, err := os.Stat(filepath.Join(cloud, "123#1", "desk000001.lua")); err == nil {
		t.Fatal("nothing may happen while WoW runs")
	}
	syncAll([]string{wtf}, cloud, func() bool { return false }, t.Logf)
	if _, err := os.Stat(filepath.Join(cloud, "123#1", "desk000001.lua")); err != nil {
		t.Fatal("with WoW closed the copy goes up")
	}
}
