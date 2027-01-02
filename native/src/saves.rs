//! Puts saves on disk so that a crash, a power cut or a full disk can never take the last good one: write beside it, force it
//! onto the disk, read it back, keep the old one as a copy, then swap names. A thread does this, so it costs no frame.
//! Which copy to open is decided in scripts/saves.gd. File: magic, size unpacked, CRC-32 of the rest, size of meta, meta, body.
use godot::prelude::*;
use std::fs::{self, File, TryLockError};
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};
use std::sync::{
    atomic::{AtomicU64, Ordering::SeqCst},
    OnceLock,
};
use std::thread::{sleep, JoinHandle};
use std::time::{Duration, Instant, UNIX_EPOCH};

const OLD: u32 = 0x494D_5331; // until 0.2.0: magic, size unpacked, body
const NEW: u32 = 0x494D_5332;
const HEAD: usize = 16;
/// Copies kept: the last few, then the last one of each of the latest hours and days on which was played.
const OUTSIDE: u32 = 65536; // the most that stands outside of the packed world: a small picture, and what people did there
const RECENT: usize = 4;
const HOURS: usize = 6;
const DAYS: usize = 7;
const PINNED: usize = 5;
const DAMAGED: usize = 3;

fn crc(parts: &[&[u8]]) -> u32 {
    let mut table = [0u32; 256];
    for (i, t) in table.iter_mut().enumerate() {
        *t = (0..8).fold(i as u32, |c, _| if c & 1 == 1 { 0xEDB8_8320 ^ (c >> 1) } else { c >> 1 });
    }
    !parts.iter().flat_map(|p| p.iter()).fold(!0, |c, b| table[((c ^ *b as u32) & 255) as usize] ^ (c >> 8))
}
fn word(b: &[u8], i: usize) -> u32 {
    u32::from_le_bytes([b[i], b[i + 1], b[i + 2], b[i + 3]])
}
fn pack(raw: u32, meta: &[u8], body: &[u8]) -> Vec<u8> {
    let m = (meta.len() as u32).to_le_bytes();
    let mut b = Vec::with_capacity(HEAD + meta.len() + body.len());
    for x in [NEW, raw, crc(&[&raw.to_le_bytes(), &m, meta, body])] {
        b.extend(x.to_le_bytes());
    }
    b.extend(m);
    b.extend(meta);
    b.extend(body);
    b
}
/// Size unpacked, meta and body, or nothing if a single bit is wrong.
fn unpack(b: &[u8]) -> Option<(u32, &[u8], &[u8])> {
    if b.len() > 8 && word(b, 0) == OLD {
        return Some((word(b, 4), &[], &b[8..]));
    }
    if b.len() < HEAD || word(b, 0) != NEW {
        return None;
    }
    let n = word(b, 12) as usize;
    if b.len() < HEAD + n || crc(&[&b[4..8], &b[12..]]) != word(b, 8) {
        return None;
    }
    Some((word(b, 4), &b[HEAD..HEAD + n], &b[HEAD + n..]))
}

fn stamp(p: &Path) -> u64 {
    fs::metadata(p)
        .and_then(|m| m.modified())
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map_or(0, |d| d.as_secs())
}
/// Virus scanners on Windows hold new files for a moment.
fn patiently<T>(mut f: impl FnMut() -> io::Result<T>) -> io::Result<T> {
    for _ in 0..8 {
        if let Ok(r) = f() {
            return Ok(r);
        }
        sleep(Duration::from_millis(60));
    }
    f()
}
fn beside(p: &Path, end: &str) -> PathBuf {
    let mut s = p.as_os_str().to_owned();
    s.push(end);
    s.into()
}
/// Afterwards the bytes are on the disk under a second name, and proven to be readable.
fn lay_down(to: &Path, data: &[u8]) -> io::Result<PathBuf> {
    let tmp = beside(to, ".tmp");
    lay(&tmp, data, false)?;
    Ok(tmp)
}
/// The same under a given name. secret: on unix only its owner may read it, from before anything is in it, whatever lay there before.
fn lay(tmp: &Path, data: &[u8], secret: bool) -> io::Result<()> {
    if let Some(d) = tmp.parent() {
        fs::create_dir_all(d)?;
    }
    let r = (|| {
        let _ = fs::remove_file(tmp); // it would keep its rights
        let mut o = File::options();
        o.write(true).create_new(true);
        #[cfg(unix)]
        if secret {
            std::os::unix::fs::OpenOptionsExt::mode(&mut o, 0o600);
        }
        #[cfg(not(unix))]
        let _ = secret;
        let mut f = o.open(tmp)?;
        f.write_all(data)?;
        f.sync_all()?;
        drop(f);
        if fs::read(tmp)? == data {
            Ok(())
        } else {
            Err(io::Error::other("the disk returned something else than was written"))
        }
    })();
    if r.is_err() {
        let _ = fs::remove_file(tmp);
    }
    r
}
fn swap(tmp: &Path, to: &Path) -> io::Result<()> {
    patiently(|| fs::rename(tmp, to))?;
    #[cfg(unix)]
    if let Some(d) = to.parent() {
        let _ = File::open(d).and_then(|f| f.sync_all());
    }
    Ok(())
}
/// Older than this, and the game that was writing it is gone.
const LEFT: Duration = Duration::from_secs(60);
/// A small file, written at once. Beside it goes NAME.PID.part, so that two games never write into each other's. What a killed game left goes once it is old.
fn small(to: &Path, data: &[u8], secret: bool) -> io::Result<()> {
    if let (Some(d), Some(n)) = (to.parent(), to.file_name().and_then(|n| n.to_str())) {
        for e in fs::read_dir(d).into_iter().flatten().flatten() {
            let left = e
                .file_name()
                .to_str()
                .and_then(|f| f.strip_prefix(n)?.strip_prefix('.')?.strip_suffix(".part"))
                .is_some_and(|p| !p.is_empty() && p.bytes().all(|b| b.is_ascii_digit()));
            if left
                && e.metadata()
                    .and_then(|m| m.modified())
                    .ok()
                    .and_then(|t| t.elapsed().ok())
                    .is_some_and(|age| age > LEFT)
            {
                let _ = fs::remove_file(e.path());
            }
        }
    }
    let tmp = beside(to, &format!(".{}.part", std::process::id()));
    lay(&tmp, data, secret)?;
    swap(&tmp, to).inspect_err(|_| {
        let _ = fs::remove_file(&tmp);
    })
}
/// A second name costs no space and cannot fail half way. Where a disk cannot do that, a copy.
fn twin(from: &Path, to: &Path) -> io::Result<()> {
    if to.exists() {
        return Ok(());
    }
    fs::hard_link(from, to).or_else(|_| swap(&lay_down(to, &fs::read(from)?)?, to))
}

/// Where a save of that second goes on the shelf. Another one from the same second keeps its place, and this one goes to the next that is free.
fn place(dir: &Path, t: u64, end: &str, data: &[u8]) -> PathBuf {
    (t..)
        .map(|t| dir.join(format!("{t}{end}.sav")))
        .find(|p| !p.exists() || fs::read(p).is_ok_and(|b| b == data))
        .unwrap()
}
/// A save that lies on the disk also becomes a copy with this ending.
fn hold(file: &Path, dir: &Path, end: &str) -> io::Result<()> {
    fs::create_dir_all(dir)?;
    twin(file, &place(dir, stamp(file), end, &fs::read(file)?))
}

/// (time, ending, path) of everything on a shelf, newest first. The ending is "" for a normal copy, "-keep", "-damaged" or "-first", which nothing ever removes.
fn shelf(dir: &Path) -> Vec<(u64, String, PathBuf)> {
    let mut r: Vec<_> = fs::read_dir(dir)
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| {
            let n = e.file_name().into_string().ok()?;
            let n = n.strip_suffix(".sav")?;
            let i = n.find('-').unwrap_or(n.len());
            Some((n[..i].parse().ok()?, n[i..].to_string(), e.path()))
        })
        .collect();
    r.sort_by(|a, b| b.cmp(a));
    r
}
/// Which of these times, newest first, may go.
fn spare(t: &[u64]) -> Vec<usize> {
    let mut keep = vec![false; t.len()];
    keep.iter_mut().take(RECENT).for_each(|k| *k = true);
    for (len, most) in [(3600, HOURS), (86400, DAYS)] {
        let (mut last, mut n) = (None, 0);
        for (i, x) in t.iter().enumerate() {
            if last != Some(x / len) && n < most {
                last = Some(x / len);
                n += 1;
                keep[i] = true;
            }
        }
    }
    (0..t.len()).filter(|i| !keep[*i]).collect()
}
/// but: this one stays and takes the place of another.
fn thin(dir: &Path, but: Option<&Path>) {
    let all = shelf(dir);
    let but = but.and_then(|b| b.file_name());
    let chosen = |x: &(u64, String, PathBuf)| but.is_some() && x.2.file_name() == but;
    for (end, most) in [("-keep", PINNED), ("-damaged", DAMAGED)] {
        let most = most - all.iter().any(|x| x.1 == end && chosen(x)) as usize;
        for x in all.iter().filter(|x| x.1 == end && !chosen(x)).skip(most) {
            let _ = fs::remove_file(&x.2);
        }
    }
    let plain: Vec<_> = all.iter().filter(|x| x.1.is_empty()).collect();
    for i in spare(&plain.iter().map(|x| x.0).collect::<Vec<_>>()) {
        let _ = fs::remove_file(&plain[i].2);
    }
}
/// gap: seconds that must lie between two copies, so that saving by hand many times does not push the older ones out.
fn commit(file: &Path, dir: &Path, data: &[u8], gap: u64) -> io::Result<()> {
    let tmp = lay_down(file, data)?;
    if let Ok(now) = fs::read(file) {
        let t = stamp(file);
        let _ = fs::create_dir_all(dir);
        if unpack(&now).is_none() {
            let _ = fs::rename(file, dir.join(format!("{t}-damaged.sav")));
        } else if shelf(dir)
            .iter()
            .any(|x| x.0 == t && (x.1 == "-keep" || x.1 == "-first") && fs::read(&x.2).is_ok_and(|b| b == now))
        {
        }
        // there already
        else if shelf(dir).iter().find(|x| x.1.is_empty()).is_none_or(|x| t >= x.0 + gap) {
            let _ = twin(file, &dir.join(format!("{t}.sav")));
        }
    }
    swap(&tmp, file)?;
    thin(dir, None);
    Ok(())
}

#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct NativeSaves {
    job: Option<JoinHandle<io::Result<()>>>,
    lock: Option<File>,
}

fn path(s: &GString) -> PathBuf {
    PathBuf::from(s.to_string())
}
/// For a player: the reason without the number of the system.
fn said(e: &str) -> GString {
    GString::from(e.split(" (os error").next().unwrap_or(""))
}

#[godot_api]
impl NativeSaves {
    /// Starts writing. dir holds the copies. Wait for the one before with finish() first.
    #[func]
    fn start(&mut self, file: GString, dir: GString, raw: i64, meta: PackedByteArray, body: PackedByteArray, gap: i64) {
        let (f, d, m, b) = (path(&file), path(&dir), meta.to_vec(), body.to_vec());
        self.finish();
        self.job = Some(std::thread::spawn(move || commit(&f, &d, &pack(raw as u32, &m, &b), gap as u64)));
    }
    /// The same care for a small file without a format of its own. keep: the present one is good, so it becomes NAME.bak.
    #[func]
    fn put(&mut self, file: GString, data: PackedByteArray, keep: bool) {
        let (f, b) = (path(&file), data.to_vec());
        self.finish();
        self.job = Some(std::thread::spawn(move || {
            let tmp = lay_down(&f, &b)?;
            if keep {
                if let Ok(old) = fs::read(&f) {
                    let k = beside(&f, ".bak");
                    swap(&lay_down(&k, &old)?, &k)?;
                }
            }
            swap(&tmp, &f)
        }));
    }
    #[func]
    fn busy(&self) -> bool {
        self.job.as_ref().is_some_and(|j| !j.is_finished())
    }
    /// Waits for the end. Empty when all is well, else what went wrong.
    #[func]
    fn finish(&mut self) -> GString {
        let e = match self.job.take().map(|j| j.join()) {
            Some(Ok(Err(e))) => e.to_string(),
            Some(Err(_)) => "the writer stopped".into(),
            _ => String::new(),
        };
        said(&e)
    }
    /// For a small file that is written now and waited for, see `small`. Empty when all is well, else what went wrong.
    #[func]
    fn put_small(file: GString, data: PackedByteArray, secret: bool) -> GString {
        said(&small(&path(&file), data.as_slice(), secret).err().map_or(String::new(), |e| e.to_string()))
    }
    /// [size unpacked, meta, body], or [] when the file is missing or damaged.
    #[func]
    fn read(file: GString) -> VarArray {
        let Ok(b) = fs::read(path(&file)) else { return VarArray::new() };
        let Some((raw, meta, body)) = unpack(&b) else { return VarArray::new() };
        varray![raw as i64, &PackedByteArray::from(meta), &PackedByteArray::from(body)]
    }
    /// The same for a whole save that is not on the disk.
    #[func]
    fn parts(b: PackedByteArray) -> VarArray {
        let Some((raw, meta, body)) = unpack(b.as_slice()) else { return VarArray::new() };
        varray![raw as i64, &PackedByteArray::from(meta), &PackedByteArray::from(body)]
    }
    /// Only meta, for lists. Does not check the rest.
    #[func]
    fn peek(file: GString) -> PackedByteArray {
        let mut h = [0u8; HEAD];
        let Ok(mut f) = File::open(path(&file)) else { return PackedByteArray::new() };
        if f.read_exact(&mut h).is_err() || word(&h, 0) != NEW || word(&h, 12) > OUTSIDE {
            return PackedByteArray::new();
        }
        let mut m = vec![0; word(&h, 12) as usize];
        if f.read_exact(&mut m).is_err() {
            return PackedByteArray::new();
        }
        PackedByteArray::from(m)
    }
    /// Keeps this file as a copy that is not thinned out.
    #[func]
    fn pin(file: GString, dir: GString) -> bool {
        let d = path(&dir);
        let r = hold(&path(&file), &d, "-keep").is_ok();
        thin(&d, None);
        r
    }
    /// The same, while the copy `but` is being opened: nothing else has what is in it until the world is saved anew, so it does not make room.
    #[func]
    fn pin_but(file: GString, dir: GString, but: GString) -> bool {
        let d = path(&dir);
        let r = hold(&path(&file), &d, "-keep").is_ok();
        thin(&d, Some(&path(&but)));
        r
    }
    /// Keeps this file for good, whatever else is kept.
    #[func]
    fn seal(file: GString, dir: GString) -> bool {
        hold(&path(&file), &path(&dir), "-first").is_ok()
    }
    /// The same for a save that is not on the disk yet. at: when it was written.
    #[func]
    fn shelve(data: PackedByteArray, dir: GString, at: i64) -> bool {
        let (b, d) = (data.as_slice(), path(&dir));
        let to = place(&d, at.max(0) as u64, "-first", b);
        unpack(b).is_some() && (to.exists() || lay_down(&to, b).and_then(|t| swap(&t, &to)).is_ok())
    }
    /// One game at a time per save. The lock ends with the process, however that ends. True if it is ours, or if the disk has no locks.
    #[func]
    fn lock(&mut self, file: GString) -> bool {
        self.lock = None;
        let f = path(&file);
        if let Some(d) = f.parent() {
            let _ = fs::create_dir_all(d);
        }
        let Ok(l) = File::create(&f) else { return true };
        match l.try_lock() {
            Err(TryLockError::WouldBlock) => false,
            _ => {
                self.lock = Some(l);
                true
            }
        }
    }
    #[func]
    fn unlock(&mut self) {
        self.lock = None;
    }
}
impl Drop for NativeSaves {
    fn drop(&mut self) {
        if let Some(j) = self.job.take() {
            let _ = j.join();
        }
    }
}

// ---------------------------------------------------------------- being told to end
static SINCE: OnceLock<Instant> = OnceLock::new(); // set before anything can be heard
static ASKED: AtomicU64 = AtomicU64::new(0); // when for the first time, in ms after SINCE and never 0. 0: not yet
/// Many say it twice within a millisecond: `timeout` to its game and then to the group, a closing terminal through the shell and by itself.
/// So what comes within a second of the first is the same wish. True for a later one: the game hangs and somebody has had enough.
/// Runs wherever a signal hits, maybe inside a lock or an allocation: only atomics and the clock in here.
fn told() -> bool {
    let now = 1 + SINCE.get().map_or(0, |t| t.elapsed().as_millis() as u64);
    ASKED.compare_exchange(0, now, SeqCst, SeqCst).is_err_and(|first| now > first + 1000)
}
#[cfg(unix)]
mod end {
    use super::*;
    extern "C" {
        fn signal(sig: i32, f: usize) -> usize;
        fn raise(sig: i32) -> i32;
    }
    extern "C" fn heard(sig: i32) {
        if told() {
            unsafe {
                signal(sig, 0);
                raise(sig);
            }
        }
    } // the system ends us when this returns, and nothing is saved
    pub fn listen() {
        for s in [1, 2, 15] {
            unsafe {
                if signal(s, heard as extern "C" fn(i32) as usize) == 1 && s == 1 {
                    signal(s, 1);
                }
            }
        }
    } // 1: ignored, by `nohup`, and it stays so
}
#[cfg(windows)]
mod end {
    use super::*;
    #[link(name = "kernel32")]
    extern "system" {
        fn SetConsoleCtrlHandler(f: Option<unsafe extern "system" fn(u32) -> i32>, add: i32) -> i32;
    }
    unsafe extern "system" fn heard(why: u32) -> i32 {
        // every time on a thread of its own
        if told() {
            return 0;
        } // Windows ends us, and nothing is saved
        if why >= 2 {
            sleep(Duration::from_secs(4));
        } // the window closes or the computer goes down: Windows ends us when this returns
        1
    }
    pub fn listen() {
        unsafe {
            SetConsoleCtrlHandler(Some(heard), 1);
        }
    }
}

/// Ctrl+C, a service manager or a logout, so that the world can still be saved and a guest can say goodbye.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct NativeEnd {}
#[godot_api]
impl NativeEnd {
    #[func]
    fn listen() {
        if SINCE.set(Instant::now()).is_ok() {
            end::listen();
        }
    }
    #[func]
    fn asked() -> bool {
        ASKED.load(SeqCst) > 0
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn thinning_keeps_recent_hours_and_days() {
        let now = 20_000 * 86400 + 12 * 3600;
        let t: Vec<u64> = (0..10_000).map(|i| now - i * 180).collect(); // 3 weeks of non-stop play
        let gone = spare(&t);
        let kept: Vec<_> = (0..t.len()).filter(|i| !gone.contains(i)).map(|i| (now - t[i]) / 60).collect();
        assert_eq!(kept[..4], [0, 3, 6, 9]);
        assert!(kept.len() <= RECENT + HOURS + DAYS);
        assert!(*kept.last().unwrap() > 5 * 24 * 60);
    }
    #[test]
    fn what_is_sealed_is_not_copied_again() {
        let d = std::env::temp_dir().join(format!("messiah-sealed-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        let (f, all) = (d.join("w.sav"), d.join("w"));
        fs::create_dir_all(&all).unwrap();
        for (n, end) in ["-first", "-keep"].iter().enumerate() {
            fs::write(&f, pack(1, b"m", &[n as u8])).unwrap();
            let t = stamp(&f);
            twin(&f, &all.join(format!("{t}{end}.sav"))).unwrap();
            commit(&f, &all, &pack(1, b"m", b"later"), 0).unwrap();
            assert_eq!(shelf(&all).iter().map(|x| x.1.as_str()).collect::<Vec<_>>(), [*end]);
            commit(&f, &all, &pack(1, b"m", b"later still"), 0).unwrap();
            assert!(shelf(&all).iter().any(|x| x.1.is_empty()), "the next one is new");
            for x in shelf(&all) {
                fs::remove_file(x.2).unwrap();
            }
        }
        fs::remove_dir_all(&d).unwrap();
    }
    #[test]
    fn two_saves_of_one_second_are_both_held() {
        let d = std::env::temp_dir().join(format!("messiah-held-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        let f = d.join("w.sav");
        fs::create_dir_all(&d).unwrap();
        let t = std::time::SystemTime::now();
        for n in [1u8, 2, 1, 2, 3] {
            fs::write(&f, pack(1, b"m", &[n])).unwrap();
            File::options().write(true).open(&f).unwrap().set_modified(t).unwrap();
            hold(&f, &d.join("w"), "-first").unwrap();
            fs::remove_file(&f).unwrap();
        }
        let mut held: Vec<_> = shelf(&d.join("w")).iter().map(|x| fs::read(&x.2).unwrap().pop().unwrap()).collect();
        held.sort();
        assert_eq!(held, [1, 2, 3]);
        fs::remove_dir_all(&d).unwrap();
    }
    #[test]
    fn small_files_leave_nothing_behind() {
        let d = std::env::temp_dir().join(format!("messiah-small-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        let f = d.join("new").join("a.txt");
        let names = || {
            let mut n: Vec<_> =
                fs::read_dir(d.join("new")).unwrap().map(|e| e.unwrap().file_name().into_string().unwrap()).collect();
            n.sort();
            n
        };
        small(&f, b"one", false).unwrap();
        small(&f, b"two", false).unwrap();
        assert_eq!(fs::read(&f).unwrap(), b"two");
        assert_eq!(names(), ["a.txt"]);
        let mine = format!("a.txt.{}.part", std::process::id());
        for n in ["a.txt.1.part", "a.txt.2.part", "a.txt.part", "a.txt.x.part", "b.txt.1.part", &mine] {
            fs::write(d.join("new").join(n), b"half").unwrap();
        }
        let then = std::time::SystemTime::now() - LEFT * 2;
        for n in ["a.txt.1.part", "a.txt.part", "a.txt.x.part", "b.txt.1.part"] {
            File::options().write(true).open(d.join("new").join(n)).unwrap().set_modified(then).unwrap();
        }
        small(&f, b"three", false).unwrap();
        assert_eq!(fs::read(&f).unwrap(), b"three");
        assert_eq!(
            names(),
            ["a.txt", "a.txt.2.part", "a.txt.part", "a.txt.x.part", "b.txt.1.part"],
            "the old one of a killed game goes, a fresh one may be another game's"
        );
        fs::create_dir_all(d.join("new").join("c")).unwrap();
        assert!(small(&d.join("new").join("c"), b"x", false).is_err());
        assert!(!names().iter().any(|n| n.starts_with("c.")), "nor when it cannot be written");
        fs::remove_dir_all(&d).unwrap();
    }
    #[cfg(unix)]
    #[test]
    fn a_secret_is_only_its_owners() {
        use std::os::unix::fs::PermissionsExt;
        let d = std::env::temp_dir().join(format!("messiah-secret-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        let f = d.join("key.json");
        let mode = |p: &Path| fs::metadata(p).unwrap().permissions().mode() & 0o777;
        let tmp = beside(&f, &format!(".{}.part", std::process::id()));
        for p in [&f, &tmp] {
            fs::write(p, b"wide").unwrap();
            fs::set_permissions(p, fs::Permissions::from_mode(0o666)).unwrap();
        }
        lay(&tmp, b"key", true).unwrap();
        assert_eq!(mode(&tmp), 0o600, "before it has its name, also over a leftover");
        fs::set_permissions(&tmp, fs::Permissions::from_mode(0o666)).unwrap();
        small(&f, b"key", true).unwrap();
        assert_eq!((mode(&f), fs::read(&f).unwrap()), (0o600, b"key".to_vec()));
        fs::remove_dir_all(&d).unwrap();
    }
    #[test]
    fn any_flipped_bit_is_noticed() {
        let b = pack(9, b"meta", b"the body of a save");
        assert!(unpack(&b).is_some());
        for i in 0..b.len() * 8 {
            let mut c = b.clone();
            c[i / 8] ^= 1 << (i % 8);
            assert!(unpack(&c).is_none(), "bit {i}");
        }
        for n in 0..b.len() {
            assert!(unpack(&b[..n]).is_none(), "cut at {n}");
        }
        assert_eq!(crc(&[b"123456789"]), 0xCBF4_3926);
    }
}
