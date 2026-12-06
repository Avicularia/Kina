//go:build windows

package main

import (
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"time"
	"unsafe"
)

const appName = "Kina Sync"
const version = "1.0.0"

var (
	user32         = syscall.NewLazyDLL("user32.dll")
	kernel32       = syscall.NewLazyDLL("kernel32.dll")
	procMessageBox = user32.NewProc("MessageBoxW")
	procMutex      = kernel32.NewProc("CreateMutexW")
)

const (
	mbOK          = 0x0
	mbYesNo       = 0x4
	mbIconInfo    = 0x40
	mbIconWarn    = 0x30
	mbIconQ       = 0x20
	mbDefButton2  = 0x100
	idYes         = 6
	errAlreadyExt = 183
	noWindow      = 0x08000000
)

func msg(text string, flags uintptr) int {
	t, _ := syscall.UTF16PtrFromString(text)
	c, _ := syscall.UTF16PtrFromString(appName)
	r, _, _ := procMessageBox.Call(0, uintptr(unsafe.Pointer(t)), uintptr(unsafe.Pointer(c)), flags)
	return int(r)
}

type Config struct {
	WTF      []string `json:"wtf"`
	Cloud    string   `json:"cloud"`
	LastSync string   `json:"lastSync"`
}

func dataDir() string {
	d := os.Getenv("APPDATA")
	if d == "" {
		d = os.TempDir()
	}
	return filepath.Join(d, "KinaSync")
}
func cfgPath() string { return filepath.Join(dataDir(), "config.json") }
func logPath() string { return filepath.Join(dataDir(), "log.txt") }

func loadCfg() (*Config, error) {
	b, err := os.ReadFile(cfgPath())
	if err != nil {
		return nil, err
	}
	var c Config
	if err := json.Unmarshal(b, &c); err != nil {
		return nil, err
	}
	return &c, nil
}
func saveCfg(c *Config) {
	_ = os.MkdirAll(dataDir(), 0o755)
	b, _ := json.MarshalIndent(c, "", "  ")
	_ = writeAtomic(cfgPath(), b)
}

func logf(format string, a ...any) {
	_ = os.MkdirAll(dataDir(), 0o755)
	line := time.Now().Format("2006-01-02 15:04:05") + "  " + fmt.Sprintf(format, a...) + "\n"
	// keep the log small: start over past 1 MB
	if st, err := os.Stat(logPath()); err == nil && st.Size() > 1<<20 {
		_ = os.Rename(logPath(), logPath()+".old")
	}
	f, err := os.OpenFile(logPath(), os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o644)
	if err == nil {
		f.WriteString(line)
		f.Close()
	}
}

func hidden(name string, args ...string) *exec.Cmd {
	cmd := exec.Command(name, args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: noWindow}
	return cmd
}

// any WoW client running? (Wow.exe, WowClassic.exe, Wow-64.exe, ...)
func wowRunning() bool {
	out, err := hidden("tasklist", "/FO", "CSV", "/NH").Output()
	if err != nil {
		return true // can't tell: do nothing this round
	}
	for _, l := range strings.Split(strings.ToLower(string(out)), "\n") {
		name := strings.Trim(strings.SplitN(l, ",", 2)[0], "\" \r")
		if strings.HasPrefix(name, "wow") && strings.HasSuffix(name, ".exe") {
			return true
		}
	}
	return false
}

// WoW installs: every drive, the usual places, every "_name_" client folder with a WTF
func findWTF() []string {
	var found []string
	seen := map[string]bool{}
	roots := []string{`Program Files (x86)\World of Warcraft`, `Program Files\World of Warcraft`, `World of Warcraft`,
		`Games\World of Warcraft`, `Blizzard\World of Warcraft`, `Battle.net\World of Warcraft`}
	for d := 'C'; d <= 'Z'; d++ {
		for _, r := range roots {
			base := fmt.Sprintf(`%c:\%s`, d, r)
			ents, err := os.ReadDir(base)
			if err != nil {
				continue
			}
			for _, e := range ents {
				n := e.Name()
				if e.IsDir() && strings.HasPrefix(n, "_") && strings.HasSuffix(n, "_") {
					w := filepath.Join(base, n, "WTF")
					if st, err := os.Stat(w); err == nil && st.IsDir() && !seen[strings.ToLower(w)] {
						seen[strings.ToLower(w)] = true
						found = append(found, w)
					}
				}
			}
		}
	}
	return found
}

// cloud folders that already sync: Google Drive, OneDrive, Dropbox
func findClouds() []string {
	var c []string
	home := os.Getenv("USERPROFILE")
	for _, p := range []string{filepath.Join(home, "OneDrive"), filepath.Join(home, "Dropbox"), filepath.Join(home, "Google Drive"), filepath.Join(home, "My Drive")} {
		if st, err := os.Stat(p); err == nil && st.IsDir() {
			c = append(c, p)
		}
	}
	for d := 'D'; d <= 'Z'; d++ {
		p := fmt.Sprintf(`%c:\My Drive`, d)
		if st, err := os.Stat(p); err == nil && st.IsDir() {
			c = append([]string{p}, c...)
		}
	}
	return c
}

func pickFolder(prompt string) string {
	ps := `Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.FolderBrowserDialog; ` +
		`$f.Description = '` + strings.ReplaceAll(prompt, "'", "''") + `'; $f.ShowNewFolderButton = $true; ` +
		`if ($f.ShowDialog() -eq 'OK') { $f.SelectedPath }`
	out, err := hidden("powershell", "-NoProfile", "-STA", "-Command", ps).Output()
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(out))
}

func exePath() string { p, _ := os.Executable(); return p }

func setStartup(on bool) {
	key := `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`
	if on {
		_ = hidden("reg", "add", key, "/v", "KinaSync", "/t", "REG_SZ", "/d", `"`+exePath()+`" --background`, "/f").Run()
	} else {
		_ = hidden("reg", "delete", key, "/v", "KinaSync", "/f").Run()
	}
}

// one Kina Sync at a time
func alreadyRunning() bool {
	name, _ := syscall.UTF16PtrFromString("Local\\KinaSyncSingleInstance")
	_, _, err := procMutex.Call(0, 0, uintptr(unsafe.Pointer(name)))
	if e, ok := err.(syscall.Errno); ok && e == errAlreadyExt {
		return true
	}
	return false
}

// a shared WoW folder (the account folder linked into a cloud folder) defeats the point:
// both PCs would write the same file
func sharedAccountFolders(wtf []string) []string {
	var bad []string
	var all []string
	for _, w := range wtf {
		ents, _ := os.ReadDir(filepath.Join(w, "Account"))
		for _, e := range ents {
			if e.IsDir() && e.Name() != "SavedVariables" {
				all = append(all, filepath.Join(w, "Account", e.Name()))
			}
		}
	}
	// the link can be the account folder itself or its SavedVariables folder
	var withSV []string
	for _, a := range all {
		withSV = append(withSV, a, filepath.Join(a, "SavedVariables"))
	}
	for _, a := range withSV {
		if st, err := os.Lstat(a); err == nil && st.Mode()&os.ModeSymlink != 0 {
			bad = append(bad, a)
			continue
		}
		if real, err := filepath.EvalSymlinks(a); err == nil && !strings.EqualFold(filepath.Clean(real), filepath.Clean(a)) {
			bad = append(bad, a)
		}
	}
	return bad
}

func setup() *Config {
	if msg("Kina Sync carries your Kina progress between your PCs through a cloud folder you already sync "+
		"(Google Drive, OneDrive or Dropbox).\n\nIt never changes Kina's main save, only moves its small sync copy, "+
		"and only while WoW is closed.\n\nSet it up now?", mbYesNo|mbIconQ) != idYes {
		return nil
	}
	cfg := &Config{}
	cfg.WTF = findWTF()
	if len(cfg.WTF) > 0 {
		if msg("Found WoW here:\n\n"+strings.Join(cfg.WTF, "\n")+"\n\nUse this?", mbYesNo|mbIconQ) != idYes {
			cfg.WTF = nil
		}
	}
	if len(cfg.WTF) == 0 {
		p := pickFolder("Pick your WoW client's WTF folder (for example ...\\World of Warcraft\\_forever_\\WTF)")
		if p == "" {
			return nil
		}
		cfg.WTF = []string{p}
	}
	if bad := sharedAccountFolders(cfg.WTF); len(bad) > 0 {
		msg("Heads up: this WoW account folder is linked into another folder:\n\n"+strings.Join(bad, "\n")+
			"\n\nIf both PCs point at the same folder, whichever saves last overwrites the other. Undo that link "+
			"(Kina's Help > Two PCs explains how) and run Kina Sync again.", mbOK|mbIconWarn)
		return nil
	}
	clouds := findClouds()
	cloud := ""
	if len(clouds) > 0 && msg("Use this cloud folder?\n\n"+clouds[0]+"\n\n(Kina Sync makes a \"KinaSync\" folder inside it. "+
		"Pick the same cloud on both PCs.)", mbYesNo|mbIconQ) == idYes {
		cloud = clouds[0]
	}
	if cloud == "" {
		cloud = pickFolder("Pick a folder your cloud app syncs (Google Drive, OneDrive or Dropbox). Pick the same one on both PCs.")
		if cloud == "" {
			return nil
		}
	}
	cfg.Cloud = filepath.Join(cloud, "KinaSync")
	_ = os.MkdirAll(cfg.Cloud, 0o755)
	saveCfg(cfg)
	setStartup(true)
	msg("Kina Sync is on. It starts with Windows and works quietly in the background.\n\n"+
		"Do the same on your other PC, picking the same cloud folder.\n\nRun Kina Sync again any time to see how it's doing "+
		"or to turn it off.", mbOK|mbIconInfo)
	return cfg
}

func status(cfg *Config) {
	last := cfg.LastSync
	if last == "" {
		last = "not yet"
	}
	if msg(fmt.Sprintf("Kina Sync %s is running.\n\nWoW: %s\nCloud: %s\nLast sync: %s\n\nThe log is at %s\n\n"+
		"Turn Kina Sync off and stop it starting with Windows?", version, strings.Join(cfg.WTF, "; "), cfg.Cloud, last, logPath()),
		mbYesNo|mbIconInfo|mbDefButton2) == idYes {
		setStartup(false)
		_ = os.WriteFile(filepath.Join(dataDir(), "stop"), []byte("stop"), 0o644)
		msg("Kina Sync is off. Your synced copies stay in the cloud folder. Run it again to turn it back on.", mbOK|mbIconInfo)
	}
}

func loop(cfg *Config) {
	logf("started (version %s): WoW %v, cloud %s", version, cfg.WTF, cfg.Cloud)
	_ = os.Remove(filepath.Join(dataDir(), "stop"))
	wasRunning := true
	for {
		if _, err := os.Stat(filepath.Join(dataDir(), "stop")); err == nil {
			_ = os.Remove(filepath.Join(dataDir(), "stop"))
			logf("stopped")
			return
		}
		running := wowRunning()
		// right after WoW closes, and every 2 minutes while it's closed (to bring in what the
		// other PC sent)
		if !running {
			syncAll(cfg.WTF, cfg.Cloud, wowRunning, logf)
			cfg.LastSync = time.Now().Format("Jan 2 15:04")
			saveCfg(cfg)
			if wasRunning {
				time.Sleep(20 * time.Second)
			} else {
				time.Sleep(2 * time.Minute)
			}
		} else {
			time.Sleep(15 * time.Second)
		}
		wasRunning = running
	}
}

func main() {
	background := len(os.Args) > 1 && os.Args[1] == "--background"
	if alreadyRunning() {
		if !background {
			if cfg, err := loadCfg(); err == nil {
				status(cfg)
			}
		}
		return
	}
	cfg, err := loadCfg()
	if err != nil || cfg.Cloud == "" || len(cfg.WTF) == 0 {
		if background {
			return
		}
		cfg = setup()
		if cfg == nil {
			return
		}
	} else if !background {
		setStartup(true)
		msg("Kina Sync is back on.\n\nCloud: "+cfg.Cloud+"\n\nRun it again any time to check on it or turn it off.", mbOK|mbIconInfo)
	}
	loop(cfg)
}
