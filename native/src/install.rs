//! What a game needs that puts a newer one in its own place: locks that say whether another one runs from the same files, names that change places so
//! that the game is whole at every moment, and on Linux to become the new one without a new process. What happens when: scripts/core.gd and scripts/update.gd.
use godot::prelude::*;
use std::fs::{self, File, OpenOptions, TryLockError};
use std::io;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::{
    atomic::{AtomicBool, Ordering::Relaxed},
    Arc,
};
use std::thread::{sleep, JoinHandle};
use std::time::Duration;

fn there(p: &Path) -> bool {
    fs::symlink_metadata(p).is_ok()
}
fn folder(p: &Path) -> bool {
    fs::symlink_metadata(p).is_ok_and(|m| m.is_dir())
}
/// Never follows a link out of the folder. Nothing there is fine too.
fn remove(p: &Path) -> io::Result<()> {
    if !there(p) {
        Ok(())
    } else if folder(p) {
        fs::remove_dir_all(p)
    } else {
        fs::remove_file(p)
    }
}
/// Virus scanners on Windows hold new files for a moment, here for up to a second.
fn patiently(mut f: impl FnMut() -> io::Result<()>) -> io::Result<()> {
    for _ in 0..16 {
        if f().is_ok() {
            return Ok(());
        }
        sleep(Duration::from_millis(60));
    }
    f()
}
fn rename(a: &Path, b: &Path) -> io::Result<()> {
    patiently(|| fs::rename(a, b))
}
/// The new names themselves have to reach the disk.
fn sync_names(p: &Path) {
    #[cfg(unix)]
    if let Some(d) = p.parent() {
        let _ = File::open(d).and_then(|f| f.sync_all());
    }
    #[cfg(not(unix))]
    let _ = p;
}
/// Two folders change names in one step, which only a Mac needs: there the game is one.
#[cfg(target_os = "macos")]
fn exchange(a: &Path, b: &Path) -> bool {
    use std::{
        ffi::{c_char, CString},
        os::unix::ffi::OsStrExt,
    };
    extern "C" {
        fn renamex_np(from: *const c_char, to: *const c_char, flags: u32) -> i32;
    }
    match (CString::new(a.as_os_str().as_bytes()), CString::new(b.as_os_str().as_bytes())) {
        (Ok(a), Ok(b)) => unsafe { renamex_np(a.as_ptr(), b.as_ptr(), 2) == 0 },
        _ => false,
    }
}
#[cfg(not(target_os = "macos"))]
fn exchange(_: &Path, _: &Path) -> bool {
    false
}

/// Lies in the place of the old file where the old game had none. Without it nobody could tell a file that came from one that never went.
fn none(old: &Path) -> PathBuf {
    let mut s = old.as_os_str().to_owned();
    s.push(".none");
    s.into()
}

/// new goes to target, and what was there to old. After an error it is as before. On Linux and a Mac there is no moment without a target. Windows
/// cannot do that with a program that runs: a power cut just between its two names leaves the file in old, and `back` or a second `trade` go on from there.
fn trade(new: &Path, target: &Path, old: &Path) -> io::Result<()> {
    if !there(new) {
        return Err(io::Error::new(io::ErrorKind::NotFound, "the new file is gone"));
    }
    if there(target) {
        patiently(|| remove(old))?;
        if cfg!(unix) && !folder(target) && fs::hard_link(target, old).is_ok() {
            if let Err(e) = rename(new, target) {
                let _ = remove(old);
                return Err(e);
            }
        } else if folder(target) && exchange(new, target) {
            if let Err(e) = rename(new, old) {
                exchange(new, target);
                return Err(e);
            }
        } else {
            rename(target, old)?;
            if let Err(e) = rename(new, target) {
                rename(old, target)?;
                return Err(e);
            }
        }
    } else if there(old) {
        rename(new, target)?;
    } else {
        fs::write(none(old), "")?;
        if let Err(e) = rename(new, target) {
            let _ = remove(&none(old));
            return Err(e);
        }
    }
    sync_names(target);
    sync_names(old);
    Ok(())
}
/// Undoes a `trade`, also half of one, and does nothing where there was none.
fn back(new: &Path, target: &Path, old: &Path) -> io::Result<()> {
    if there(old) {
        if there(target) && (cfg!(windows) || folder(target)) {
            patiently(|| remove(new))?;
            rename(target, new)?;
        }
        rename(old, target)?;
    } else if there(&none(old)) {
        if there(target) && !there(new) {
            rename(target, new)?;
        }
        patiently(|| remove(&none(old)))?;
    }
    sync_names(target);
    Ok(())
}
fn settle(p: &Path, stop: &AtomicBool) -> io::Result<()> {
    if stop.load(Relaxed) {
        return Err(io::Error::other("stopped"));
    }
    let m = fs::symlink_metadata(p)?;
    if m.is_dir() {
        for e in fs::read_dir(p)? {
            settle(&e?.path(), stop)?;
        }
        #[cfg(unix)]
        File::open(p)?.sync_all()?;
    } else if m.is_file() {
        patiently(|| OpenOptions::new().read(true).write(cfg!(windows)).open(p)?.sync_all())?;
    }
    Ok(())
}
/// True if it is ours, or if this disk has no locks.
fn lock(p: &Path, alone: bool) -> Option<Option<File>> {
    let f = File::open(p).or_else(|_| {
        if let Some(d) = p.parent() {
            let _ = fs::create_dir_all(d);
        }
        OpenOptions::new().read(true).append(true).create(true).open(p)
    });
    let Ok(f) = f else { return Some(None) };
    match if alone { f.try_lock() } else { f.try_lock_shared() } {
        Err(TryLockError::WouldBlock) => None,
        Err(_) => Some(None),
        Ok(()) => Some(Some(f)),
    }
}

fn path(s: &GString) -> PathBuf {
    PathBuf::from(s.to_string())
}
fn said(r: io::Result<()>) -> GString {
    GString::from(&r.err().map_or(String::new(), |e| e.to_string()))
}

#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct NativeInstall {
    held: Vec<File>,
    job: Option<JoinHandle<io::Result<()>>>,
    stop: Arc<AtomicBool>,
    child: Option<Child>,
}
#[godot_api]
impl NativeInstall {
    /// Locks all of these files or none, together with others or alone. What this object held before is let go first. The locks end with the
    /// process, however that ends, and also when it becomes another one.
    #[func]
    fn take(&mut self, files: PackedStringArray, alone: bool) -> bool {
        self.held.clear();
        let mut h = vec![];
        for f in files.as_slice() {
            match lock(&path(f), alone) {
                None => return false,
                Some(l) => h.extend(l),
            }
        }
        self.held = h;
        true
    }
    #[func]
    fn leave(&mut self) {
        self.held.clear();
    }
    #[func]
    fn trade(new: GString, target: GString, old: GString) -> GString {
        said(trade(&path(&new), &path(&target), &path(&old)))
    }
    #[func]
    fn back(new: GString, target: GString, old: GString) -> GString {
        said(back(&path(&new), &path(&target), &path(&old)))
    }
    /// Everything in this folder is forced onto the disk: after a power cut a file that only has its name would be a broken game. That takes seconds,
    /// so a thread does it: ask `busy`, then `finish` says how it went. These too may only be called from the main thread, like everything in Rust.
    #[func]
    fn settle(&mut self, dir: GString) {
        let (d, s) = (path(&dir), self.stop.clone());
        self.job = Some(std::thread::spawn(move || settle(&d, &s)));
    }
    #[func]
    fn busy(&self) -> bool {
        self.job.as_ref().is_some_and(|j| !j.is_finished())
    }
    #[func]
    fn finish(&mut self) -> GString {
        match self.job.take().map(|j| j.join()) {
            Some(Ok(r)) => said(r),
            Some(Err(_)) => GString::from("the writer stopped"),
            None => GString::new(),
        }
    }
    /// Starts another program without a window, "" when it runs. Not by the engine: on Windows that asks for it to leave the job of this game whenever this
    /// one has no console it can read, so always in the single exe after its first start, and where a job allows nobody to leave Windows starts nothing.
    #[func]
    fn start(&mut self, program: GString, args: PackedStringArray) -> GString {
        let mut c = Command::new(path(&program));
        c.args(args.as_slice().iter().map(|a| a.to_string()))
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null());
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            c.creation_flags(0x0800_0000);
        }
        self.end();
        said(patiently(|| {
            self.child = Some(c.spawn()?);
            Ok(())
        }))
    }
    #[func]
    fn runs(&mut self) -> bool {
        self.child.as_mut().is_some_and(|c| matches!(c.try_wait(), Ok(None)))
    }
    /// Its exit code. Ends it if it still runs. -1 if there is none.
    #[func]
    fn end(&mut self) -> i32 {
        let Some(mut c) = self.child.take() else { return -1 };
        if matches!(c.try_wait(), Ok(None)) {
            let _ = c.kill();
        }
        c.wait().ok().and_then(|s| s.code()).unwrap_or(-1)
    }
    /// Removes a file or a whole folder. False if something is left.
    #[func]
    fn clear(what: GString) -> bool {
        remove(&path(&what)).is_ok()
    }
    /// Everything this game was started with. `OS.get_cmdline_args` leaves out what the engine understood, like --max-fps.
    #[func]
    fn args() -> PackedStringArray {
        #[cfg(target_os = "linux")] // here a library is not told
        let all: Vec<String> = fs::read("/proc/self/cmdline")
            .unwrap_or_default()
            .split(|b| *b == 0)
            .map(|a| String::from_utf8_lossy(a).into_owned())
            .collect::<Vec<_>>()
            .split_last()
            .map_or(vec![], |x| x.1.to_vec());
        #[cfg(not(target_os = "linux"))]
        let all: Vec<String> = std::env::args_os().map(|a| a.to_string_lossy().into_owned()).collect();
        all.iter().skip(1).map(GString::from).collect()
    }
    /// Linux only: this process goes on as that program, so that a server keeps its number and a terminal or systemd its game. Comes back only
    /// if that fails, and says why. Windows has no such thing, and on a Mac a window belongs to the app that the system has started: there `OS.create_process`.
    #[func]
    fn go_over(program: GString, args: PackedStringArray) -> GString {
        #[cfg(target_os = "linux")]
        {
            use std::os::unix::process::CommandExt;
            extern "C" {
                fn fflush(f: *mut std::ffi::c_void) -> i32;
            }
            unsafe {
                fflush(std::ptr::null_mut());
            } // what was printed so far would be lost
            GString::from(
                &std::process::Command::new(path(&program))
                    .args(args.as_slice().iter().map(|a| a.to_string()))
                    .exec()
                    .to_string(),
            )
        }
        #[cfg(not(target_os = "linux"))]
        {
            let _ = (program, args);
            GString::from("only on Linux")
        }
    }
}

/// The library may not go while a thread is in it. At most one file is waited for.
impl Drop for NativeInstall {
    fn drop(&mut self) {
        self.stop.store(true, Relaxed);
        if let Some(j) = self.job.take() {
            let _ = j.join();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn place(n: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("messiah-{n}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }
    fn is(p: &Path, s: &str) -> bool {
        fs::read_to_string(p).is_ok_and(|x| x == s)
    }
    #[test]
    fn files_change_places_and_back() {
        let d = place("trade");
        let (n, t, o) = (d.join("n"), d.join("t"), d.join("o"));
        fs::write(&n, "new").unwrap();
        fs::write(&t, "old").unwrap();
        fs::write(&o, "from long ago").unwrap();
        trade(&n, &t, &o).unwrap();
        assert!(is(&t, "new") && is(&o, "old") && !there(&n));
        back(&n, &t, &o).unwrap();
        assert!(is(&t, "old") && !there(&o));
        back(&n, &t, &o).unwrap();
        let _ = fs::remove_file(&n);
        fs::write(&n, "new").unwrap();
        fs::remove_file(&t).unwrap(); // a file the old game did not have
        trade(&n, &t, &o).unwrap();
        assert!(is(&t, "new") && !there(&o));
        back(&n, &t, &o).unwrap();
        assert!(is(&n, "new") && !there(&t) && !there(&none(&o)));
        fs::write(&t, "old").unwrap();
        fs::remove_file(&n).unwrap();
        back(&n, &t, &o).unwrap();
        assert!(is(&t, "old") && !there(&n)); // the new file got lost and nothing was traded: the old one stays
        fs::remove_dir_all(&d).unwrap();
    }
    #[test]
    fn a_trade_cut_in_half_goes_on() {
        let d = place("half");
        let (n, t, o) = (d.join("n"), d.join("t"), d.join("o"));
        fs::write(&n, "new").unwrap();
        fs::write(&o, "old").unwrap(); // Windows, between the two names
        trade(&n, &t, &o).unwrap();
        assert!(is(&t, "new") && is(&o, "old"));
        fs::rename(&t, &n).unwrap();
        back(&n, &t, &o).unwrap();
        assert!(is(&t, "old") && is(&n, "new"));
        #[cfg(unix)]
        {
            fs::hard_link(&t, &o).unwrap();
            trade(&n, &t, &o).unwrap();
            assert!(is(&t, "new") && is(&o, "old"));
        } // the others, before the only step that counts
        fs::remove_dir_all(&d).unwrap();
    }
    #[test]
    fn what_fails_changes_nothing() {
        let d = place("fail");
        let (n, t) = (d.join("n"), d.join("t"));
        fs::write(&t, "old").unwrap();
        assert!(trade(&n, &t, &d.join("o")).is_err() && is(&t, "old"));
        fs::write(&n, "new").unwrap();
        assert!(trade(&n, &t, &d.join("no/such/o")).is_err() && is(&t, "old") && is(&n, "new"));
        fs::remove_dir_all(&d).unwrap();
    }
    #[test]
    fn whole_folders_change_places() {
        let d = place("app");
        let (n, t, o) = (d.join("n.app"), d.join("t.app"), d.join("o.app"));
        for (p, s) in [(&n, "new"), (&t, "old")] {
            fs::create_dir_all(p.join("in")).unwrap();
            fs::write(p.join("in/x"), s).unwrap();
        }
        settle(&n, &AtomicBool::new(false)).unwrap();
        trade(&n, &t, &o).unwrap();
        assert!(is(&t.join("in/x"), "new") && is(&o.join("in/x"), "old") && !there(&n));
        back(&n, &t, &o).unwrap();
        assert!(is(&t.join("in/x"), "old") && is(&n.join("in/x"), "new") && !there(&o));
        fs::remove_dir_all(&d).unwrap();
    }
    #[test]
    fn many_run_or_one_changes() {
        let d = place("lock");
        let f = d.join("not/yet/x");
        let (a, b) = (lock(&f, false), lock(&f, false));
        assert!(a.as_ref().unwrap().is_some() && b.as_ref().unwrap().is_some());
        assert!(lock(&f, true).is_none());
        drop(a);
        assert!(lock(&f, true).is_none());
        drop(b);
        let c = lock(&f, true);
        assert!(c.is_some() && lock(&f, false).is_none());
        drop(c);
        assert!(lock(&f, false).is_some());
        fs::remove_dir_all(&d).unwrap();
    }
}
