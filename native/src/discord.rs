//! The pipe to the Discord app on this computer. A thread of its own finds it, keeps it open and passes text both ways,
//! so a slow or missing Discord never costs a frame. What is said is decided in scripts/client/discord.gd.
use godot::prelude::*;
use std::io::{self, Read, Write};
use std::sync::atomic::{AtomicBool, Ordering::Relaxed};
use std::sync::mpsc::{channel, Receiver, Sender};
use std::sync::Arc;
use std::thread::{sleep, JoinHandle};
use std::time::Duration;

const HELLO: u32 = 0;
const FRAME: u32 = 1;
const CLOSE: u32 = 2;
const PING: u32 = 3;
const PONG: u32 = 4;
const TICK: Duration = Duration::from_millis(100);

#[cfg(unix)]
mod pipe {
    use super::*;
    use std::os::unix::net::UnixStream;
    pub type Pipe = UnixStream;
    pub fn open() -> Option<Pipe> {
        let base = ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"].iter().find_map(|k| std::env::var(k).ok()).unwrap_or_else(|| "/tmp".into());
        for inside in ["", "app/com.discordapp.Discord/", "snap.discord/"] {
            for i in 0..10 {
                if let Ok(p) = UnixStream::connect(format!("{}/{inside}discord-ipc-{i}", base.trim_end_matches('/'))) {
                    p.set_read_timeout(Some(TICK)).ok()?;
                    p.set_write_timeout(Some(Duration::from_secs(2))).ok()?;
                    return Some(p);
                }
            }
        }
        None
    }
    /// Is there something to read? Waits one tick at most.
    pub fn waiting(p: &mut Pipe, first: &mut [u8; 1]) -> io::Result<bool> {
        match p.read(first) {
            Ok(0) => Err(io::ErrorKind::UnexpectedEof.into()),
            Ok(_) => Ok(true),
            Err(e) if matches!(e.kind(), io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut | io::ErrorKind::Interrupted) => Ok(false),
            Err(e) => Err(e),
        }
    }
}
#[cfg(windows)]
mod pipe {
    use super::*;
    use std::os::windows::io::AsRawHandle;
    pub type Pipe = std::fs::File;
    #[link(name = "kernel32")]
    extern "system" {
        fn PeekNamedPipe(h: *mut std::ffi::c_void, buf: *mut u8, size: u32, read: *mut u32, avail: *mut u32, left: *mut u32) -> i32;
    }
    pub fn open() -> Option<Pipe> {
        (0..10).find_map(|i| std::fs::OpenOptions::new().read(true).write(true).open(format!(r"\\.\pipe\discord-ipc-{i}")).ok())
    }
    /// A read on this kind of pipe would block every write, so look first.
    pub fn waiting(p: &mut Pipe, first: &mut [u8; 1]) -> io::Result<bool> {
        let mut n = 0u32;
        // SAFETY: the handle is open for as long as `p` lives, and every pointer is null or valid for the call.
        if unsafe { PeekNamedPipe(p.as_raw_handle().cast(), std::ptr::null_mut(), 0, std::ptr::null_mut(), &mut n, std::ptr::null_mut()) } == 0 {
            return Err(io::Error::last_os_error());
        }
        if n == 0 {
            sleep(TICK);
            return Ok(false);
        }
        p.read_exact(first)?;
        Ok(true)
    }
}
use pipe::Pipe;

/// Header and text have to leave in one piece.
fn put(p: &mut Pipe, op: u32, text: &[u8]) -> io::Result<()> {
    let mut b = Vec::with_capacity(8 + text.len());
    b.extend(op.to_le_bytes());
    b.extend((text.len() as u32).to_le_bytes());
    b.extend(text);
    p.write_all(&b)
}
/// Reads on through the short timeouts once a message has begun.
fn fill(p: &mut Pipe, b: &mut [u8]) -> io::Result<()> {
    let (mut at, mut tries) = (0, 0);
    while at < b.len() {
        match p.read(&mut b[at..]) {
            Ok(0) => return Err(io::ErrorKind::UnexpectedEof.into()),
            Ok(n) => at += n,
            Err(e) if matches!(e.kind(), io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut | io::ErrorKind::Interrupted) && tries < 50 => tries += 1,
            Err(e) => return Err(e),
        }
    }
    Ok(())
}
fn get(p: &mut Pipe) -> io::Result<Option<(u32, Vec<u8>)>> {
    let mut one = [0u8; 1];
    if !pipe::waiting(p, &mut one)? {
        return Ok(None);
    }
    let mut rest = [0u8; 7];
    fill(p, &mut rest)?;
    let op = u32::from_le_bytes([one[0], rest[0], rest[1], rest[2]]);
    let n = u32::from_le_bytes([rest[3], rest[4], rest[5], rest[6]]) as usize;
    if n > 1 << 20 {
        return Err(io::ErrorKind::InvalidData.into());
    }
    let mut b = vec![0; n];
    fill(p, &mut b)?;
    Ok(Some((op, b)))
}
fn talk(p: &mut Pipe, id: &str, stop: &AtomicBool, ready: &AtomicBool, out: &Receiver<String>, back: &Sender<String>) -> io::Result<()> {
    put(p, HELLO, format!("{{\"v\":1,\"client_id\":\"{id}\"}}").as_bytes())?;
    while !stop.load(Relaxed) {
        match get(p)? {
            Some((FRAME, b)) => {
                ready.store(true, Relaxed);
                back.send(String::from_utf8_lossy(&b).into_owned()).ok();
            }
            Some((PING, b)) => put(p, PONG, &b)?,
            Some((CLOSE, _)) => return Ok(()),
            _ => {}
        }
        if ready.load(Relaxed) {
            for t in out.try_iter() {
                put(p, FRAME, t.as_bytes())?;
            }
        }
    }
    put(p, CLOSE, b"{}")
}

#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct DiscordPipe {
    stop: Arc<AtomicBool>,
    ready: Arc<AtomicBool>,
    out: Sender<String>,
    back: Receiver<String>,
    thread: Option<JoinHandle<()>>,
}
#[godot_api]
impl DiscordPipe {
    #[func]
    fn open(id: GString) -> Gd<Self> {
        let (out, rx) = channel::<String>();
        let (tx, back) = channel();
        let stop = Arc::new(AtomicBool::new(false));
        let ready = Arc::new(AtomicBool::new(false));
        let (s, r, id) = (stop.clone(), ready.clone(), id.to_string());
        let thread = std::thread::spawn(move || {
            while !s.load(Relaxed) {
                if let Some(mut p) = pipe::open() {
                    talk(&mut p, &id, &s, &r, &rx, &tx).ok();
                }
                r.store(false, Relaxed);
                rx.try_iter().for_each(drop); // stale by the time Discord is back
                for _ in 0..100 {
                    if s.load(Relaxed) {
                        break;
                    }
                    sleep(TICK);
                }
            }
        });
        Gd::from_object(Self { stop, ready, out, back, thread: Some(thread) })
    }
    #[func]
    fn ready(&self) -> bool {
        self.ready.load(Relaxed)
    }
    #[func]
    fn send(&self, json: GString) {
        self.out.send(json.to_string()).ok();
    }
    #[func]
    fn take(&self) -> PackedStringArray {
        self.back.try_iter().map(|t| GString::from(t.as_str())).collect()
    }
    /// Tells the system how to start the game when an invitation is accepted while it is closed. Only for this user account.
    #[func]
    fn register(id: GString, exe: GString) -> bool {
        register(&id.to_string(), &exe.to_string()).is_some()
    }
}
impl Drop for DiscordPipe {
    fn drop(&mut self) {
        self.stop.store(true, Relaxed);
        if let Some(t) = self.thread.take() {
            t.join().ok();
        }
    }
}

/// Writes only if something else is there, so it costs nothing on every later start.
#[cfg(unix)]
fn write_once(dir: std::path::PathBuf, name: &str, text: &str) -> Option<bool> {
    std::fs::create_dir_all(&dir).ok()?;
    let f = dir.join(name);
    if std::fs::read_to_string(&f).is_ok_and(|t| t == text) {
        return Some(false);
    }
    std::fs::write(f, text).ok()?;
    Some(true)
}
#[cfg(target_os = "macos")]
fn register(id: &str, exe: &str) -> Option<()> {
    // The place Discord itself looks for start commands on a Mac.
    let dir = std::path::PathBuf::from(std::env::var("HOME").ok()?).join("Library/Application Support/discord/games");
    let exe = exe.replace('\\', "\\\\").replace('"', "\\\"");
    write_once(dir, &format!("{id}.json"), &format!("{{\"command\": \"{exe}\"}}")).map(|_| ())
}
#[cfg(all(unix, not(target_os = "macos")))]
fn register(id: &str, exe: &str) -> Option<()> {
    let dir = std::env::var("XDG_DATA_HOME").map(std::path::PathBuf::from).or_else(|_| std::env::var("HOME").map(|h| std::path::PathBuf::from(h).join(".local/share"))).ok()?.join("applications");
    let exe = exe.replace('\\', "\\\\").replace('"', "\\\"").replace('%', "%%");
    let text = format!("[Desktop Entry]\nName=Industrial Messiah\nExec=\"{exe}\" %u\nType=Application\nNoDisplay=true\nCategories=Game;\nMimeType=x-scheme-handler/discord-{id};\n");
    if write_once(dir, &format!("discord-{id}.desktop"), &text)? {
        std::process::Command::new("xdg-mime").args(["default", &format!("discord-{id}.desktop"), &format!("x-scheme-handler/discord-{id}")]).status().ok()?;
    }
    Some(())
}
#[cfg(windows)]
fn register(id: &str, exe: &str) -> Option<()> {
    use std::os::windows::process::CommandExt;
    let exe = exe.replace('/', "\\");
    let key = format!(r"HKCU\Software\Classes\discord-{id}");
    for (k, name, val) in [(key.clone(), "", "URL:Run Industrial Messiah".to_string()), (key.clone(), "URL Protocol", String::new()), (format!(r"{key}\shell\open\command"), "", format!("\"{exe}\" \"%1\""))] {
        let mut c = std::process::Command::new("reg");
        c.args(["add", &k, "/f", "/d", &val]).creation_flags(0x0800_0000); // no console window
        if name.is_empty() { c.arg("/ve") } else { c.args(["/v", name]) };
        c.status().ok()?;
    }
    Some(())
}
