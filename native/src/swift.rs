//! Low latency, as the makers of graphics cards offer it: the picture is begun as late as possible, so that it knows the newest move of the mouse.
//! NVIDIA calls it Reflex (`VK_NV_low_latency2`), AMD Anti-Lag 2 (`VK_AMD_anti_lag`). The engine knows neither, so this library also is a Vulkan layer:
//! it stands between engine and driver, asks for the extension when the card is opened, and waits after each picture as long as the driver says.
//! It only comes in when `user://swift` exists, which the setting writes. `user://swift.try` lies there until pictures have been shown: a start that
//! finds it knows that the last one failed, and does without. See "Low latency" in docs/rendering/frames.md.
use godot::classes::Os;
use godot::prelude::*;
use std::ffi::{c_char, c_void, CStr};
use std::path::PathBuf;
use std::ptr::null;
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU64, AtomicUsize, Ordering::Relaxed};
use std::sync::{Mutex, OnceLock};

const NAME: &str = "VK_LAYER_MESSIAH_swift";
type P = *const c_void;
type Fun = Option<unsafe extern "system" fn()>;
type Gipa = unsafe extern "system" fn(P, *const c_char) -> Fun;
static ON: AtomicBool = AtomicBool::new(true);
static CAP: AtomicU32 = AtomicU32::new(0); // no more pictures a second than this, 0: as many as there are
static MAKER: AtomicU32 = AtomicU32::new(0); // 0: none, 1: NVIDIA, 2: AMD
static SHOWN: AtomicU64 = AtomicU64::new(0);
static TRY: OnceLock<PathBuf> = OnceLock::new();

/// Before the engine opens the graphics card: tell Vulkan's loader where the layer is.
pub fn enter() {
    if cfg!(target_os = "macos") {
        return;
    }
    let dir = PathBuf::from(Os::singleton().get_user_data_dir().to_string());
    let (flag, probe) = (dir.join("swift"), dir.join("swift.try"));
    if !flag.exists() {
        return;
    }
    if probe.exists() {
        let _ = std::fs::remove_file(&flag);
        let _ = std::fs::remove_file(&probe);
        return;
    }
    let Some(lib) = own_path() else { return };
    let text = format!(
        r#"{{"file_format_version":"1.1.2","layer":{{"name":"{NAME}","type":"GLOBAL","library_path":"{}","api_version":"1.3.0","implementation_version":"1","description":"low latency","functions":{{"vkGetInstanceProcAddr":"swift_gipa","vkGetDeviceProcAddr":"swift_gdpa"}}}}}}"#,
        lib.replace('\\', "\\\\")
    );
    let at = dir.join("layer");
    if std::fs::create_dir_all(&at).is_err()
        || std::fs::write(at.join("swift.json"), text).is_err()
        || std::fs::write(&probe, "").is_err()
    {
        return;
    }
    let _ = TRY.set(probe);
    for (k, first) in
        [("VK_ADD_LAYER_PATH", at.to_string_lossy().to_string()), ("VK_INSTANCE_LAYERS", NAME.to_string())]
    {
        let was = std::env::var(k).unwrap_or_default();
        let sep = if cfg!(windows) { ";" } else { ":" };
        std::env::set_var(k, if was.is_empty() { first } else { format!("{first}{sep}{was}") });
    }
}
/// A clean end, even one without a picture, is no failure.
pub fn leave() {
    if let Some(p) = TRY.get() {
        let _ = std::fs::remove_file(p);
    }
}
#[cfg(target_os = "linux")]
fn own_path() -> Option<String> {
    let here = own_path as fn() -> Option<String> as usize;
    std::fs::read_to_string("/proc/self/maps").ok()?.lines().find_map(|l| {
        let (a, b) = l.split_whitespace().next()?.split_once('-')?;
        if !(usize::from_str_radix(a, 16).ok()?..usize::from_str_radix(b, 16).ok()?).contains(&here) {
            return None;
        }
        l.find('/').map(|i| l[i..].to_string())
    })
}
#[cfg(windows)]
fn own_path() -> Option<String> {
    #[link(name = "kernel32")]
    extern "system" {
        fn GetModuleHandleExW(flags: u32, at: *const u16, out: *mut usize) -> i32;
        fn GetModuleFileNameW(m: usize, out: *mut u16, n: u32) -> u32;
    }
    let (mut m, mut s) = (0usize, vec![0u16; 4096]);
    unsafe {
        if GetModuleHandleExW(6, own_path as fn() -> Option<String> as usize as *const u16, &mut m) == 0 {
            return None;
        }
        let n = GetModuleFileNameW(m, s.as_mut_ptr(), 4096) as usize;
        (n > 0 && n < 4096).then(|| String::from_utf16_lossy(&s[..n]))
    }
}
#[cfg(not(any(windows, target_os = "linux")))]
fn own_path() -> Option<String> {
    None
}

#[derive(GodotClass)]
#[class(init, base=RefCounted)]
pub struct NativeSwift {}
#[godot_api]
impl NativeSwift {
    /// "" when no maker's low latency is at work, else its name.
    #[func]
    fn maker() -> GString {
        ["", "NVIDIA", "AMD"][MAKER.load(Relaxed) as usize].into()
    }
    #[func]
    fn tune(on: bool, cap: i32) {
        CAP.store(cap.max(0) as u32, Relaxed);
        ON.store(on, Relaxed);
    }
    #[func]
    fn shown() -> i64 {
        SHOWN.load(Relaxed) as i64
    }
}

// ---------------------------------------------------------------- the layer. Only what it touches is written out here, see vulkan_core.h
#[repr(C)]
struct Head {
    kind: i32,
    next: *const Head,
}
#[repr(C)]
struct Link {
    next: *const Link,
    gipa: Gipa,
    gdpa: Gipa,
}
#[repr(C)]
struct Chain {
    kind: i32,
    next: *const Head,
    what: i32,
    link: *const Link,
}
#[repr(C)]
#[derive(Clone, Copy)]
struct DeviceInfo {
    kind: i32,
    next: *const Head,
    flags: u32,
    queues: u32,
    queue: P,
    layers: u32,
    layer: P,
    count: u32,
    names: *const *const c_char,
    features: P,
}
#[repr(C)]
struct Flag {
    kind: i32,
    next: *const Head,
    on: u32,
}
#[repr(C)]
struct SleepMode {
    kind: i32,
    next: *const Head,
    low: u32,
    boost: u32,
    least_us: u32,
}
#[repr(C)]
struct Sleep {
    kind: i32,
    next: *const Head,
    semaphore: u64,
    value: u64,
}
#[repr(C)]
struct Marker {
    kind: i32,
    next: *const Head,
    id: u64,
    marker: i32,
}
#[repr(C)]
#[derive(Clone, Copy)]
struct Present {
    kind: i32,
    next: *const Head,
    waits: u32,
    wait: P,
    chains: u32,
    chain: *const u64,
    images: P,
    results: P,
}
#[repr(C)]
struct PresentId {
    kind: i32,
    next: *const Head,
    count: u32,
    ids: *const u64,
}
#[repr(C)]
struct Lag {
    kind: i32,
    next: *const Head,
    mode: i32,
    most: u32,
    about: *const LagStage,
}
#[repr(C)]
struct LagStage {
    kind: i32,
    next: *const Head,
    stage: i32,
    frame: u64,
}
#[repr(C)]
struct SemType {
    kind: i32,
    next: *const Head,
    timeline: i32,
    start: u64,
}
#[repr(C)]
struct SemInfo {
    kind: i32,
    next: *const SemType,
    flags: u32,
}
#[repr(C)]
struct SemWait {
    kind: i32,
    next: *const Head,
    flags: u32,
    count: u32,
    all: *const u64,
    values: *const u64,
}
#[repr(C)]
struct Extension {
    name: [c_char; 256],
    version: u32,
}

type Create = unsafe extern "system" fn(P, *const DeviceInfo, P, *mut P) -> i32;
type MakeChain = unsafe extern "system" fn(P, *const [u64; 13], P, *mut u64) -> i32;
type DropOne = unsafe extern "system" fn(P, u64, P);
type Submit = unsafe extern "system" fn(P, u32, P, u64) -> i32;
type Show = unsafe extern "system" fn(P, *const Present) -> i32;
/// What the layer calls below it.
#[derive(Clone, Copy)]
struct Below {
    device: usize,
    gdpa: Gipa,
    submit: Submit,
    show: Show,
    make: MakeChain,
    drop_chain: DropOne,
    drop_device: unsafe extern "system" fn(P, P),
    drop_sem: DropOne,
    mode: Option<unsafe extern "system" fn(P, u64, *const SleepMode) -> i32>,
    sleep: Option<unsafe extern "system" fn(P, u64, *const Sleep) -> i32>,
    mark: Option<unsafe extern "system" fn(P, u64, *const Marker)>,
    wait: Option<unsafe extern "system" fn(P, *const SemWait, u64) -> i32>,
    lag: Option<unsafe extern "system" fn(P, *const Lag)>,
    sem: u64,
}
static BELOW: Mutex<Option<Below>> = Mutex::new(None);
static GIPA: AtomicUsize = AtomicUsize::new(0);
static INST: AtomicUsize = AtomicUsize::new(0);
static CHAIN: AtomicU64 = AtomicU64::new(0);
static FRAME: AtomicU64 = AtomicU64::new(1);
static SUBMITTED: AtomicBool = AtomicBool::new(false);
static MODE: AtomicU64 = AtomicU64::new(u64::MAX); // what the driver was told last
fn below() -> Option<Below> {
    *BELOW.lock().unwrap_or_else(|e| e.into_inner())
}
unsafe fn next_gipa() -> Option<Gipa> {
    let g = GIPA.load(Relaxed);
    (g != 0).then(|| std::mem::transmute::<usize, Gipa>(g))
}
macro_rules! ask {
    ($g:expr, $of:expr, $n:literal) => {{
        #[allow(clippy::missing_transmute_annotations)] /* each use states the type it lands in */ let f =
            std::mem::transmute($g($of, concat!($n, "\0").as_ptr().cast()));
        f
    }};
}
unsafe fn link(mut h: *const Head, kind: i32) -> Option<*mut Chain> {
    while !h.is_null() {
        let c = h as *mut Chain;
        if (*h).kind == kind && (*c).what == 0 {
            return Some(c);
        }
        h = (*h).next;
    }
    None
}

unsafe extern "system" fn create_instance(info: *const Head, a: P, out: *mut P) -> i32 {
    let Some(c) = link((*info).next, 47) else { return -3 };
    let l = (*c).link;
    let g = (*l).gipa;
    (*c).link = (*l).next;
    for k in ["VK_ADD_LAYER_PATH", "VK_INSTANCE_LAYERS"] {
        std::env::remove_var(k);
    } // not for programs the game may start
    let make: Option<unsafe extern "system" fn(*const Head, P, *mut P) -> i32> = ask!(g, null(), "vkCreateInstance");
    let r = make.map_or(-3, |f| f(info, a, out));
    if r == 0 {
        GIPA.store(g as usize, Relaxed);
        INST.store(*out as usize, Relaxed);
    }
    r
}
unsafe extern "system" fn create_device(card: P, info: *const DeviceInfo, a: P, out: *mut P) -> i32 {
    let Some(c) = link((*info).next, 48) else { return -3 };
    let l = (*c).link;
    let (gipa, gdpa) = ((*l).gipa, (*l).gdpa);
    let inst = INST.load(Relaxed) as P;
    let Some(make): Option<Create> = ask!(gipa, inst, "vkCreateDevice") else { return -3 };
    let list: Option<unsafe extern "system" fn(P, *const c_char, *mut u32, *mut Extension) -> i32> =
        ask!(gipa, inst, "vkEnumerateDeviceExtensionProperties");
    let mut has = Vec::<Extension>::new();
    if let Some(f) = list {
        let mut n = 0;
        f(card, null(), &mut n, std::ptr::null_mut());
        has.reserve(n as usize);
        if f(card, null(), &mut n, has.as_mut_ptr()) >= 0 {
            has.set_len(n as usize);
        }
    }
    let old = if (*info).count > 0 { std::slice::from_raw_parts((*info).names, (*info).count as usize) } else { &[] };
    let knows = |n: &CStr| has.iter().any(|e| CStr::from_ptr(e.name.as_ptr()) == n);
    let asked = |n: &CStr| old.iter().any(|e| CStr::from_ptr(*e) == n);
    let mut plain = false;
    let mut h = (*info).next;
    while !h.is_null() {
        plain |= matches!((*h).kind, 51 | 1_000_207_000 | 1_000_294_001 | 1_000_476_000);
        h = (*h).next;
    } // the engine sets one of these by itself: not our place
    let want: &[&CStr] = if plain {
        &[]
    } else if knows(c"VK_NV_low_latency2") && knows(c"VK_KHR_present_id") {
        &[c"VK_NV_low_latency2", c"VK_KHR_present_id"]
    } else if knows(c"VK_AMD_anti_lag") {
        &[c"VK_AMD_anti_lag"]
    } else {
        &[]
    };
    let maker = match want.len() {
        2 => 1,
        1 => 2,
        _ => 0,
    };
    let mut names = old.to_vec();
    for n in want {
        if !asked(n) {
            names.push(n.as_ptr());
        }
    }
    let time = Flag { kind: 1_000_207_000, next: (*info).next, on: 1 };
    let id = Flag { kind: 1_000_294_001, next: &time as *const Flag as *const Head, on: 1 };
    let lag = Flag { kind: 1_000_476_000, next: (*info).next, on: 1 };
    let more = DeviceInfo {
        next: match maker {
            1 => &id as *const Flag as *const Head,
            2 => &lag as *const Flag as *const Head,
            _ => (*info).next,
        },
        count: names.len() as u32,
        names: names.as_ptr(),
        ..*info
    };
    let mut maker = maker;
    (*c).link = (*l).next;
    let mut r = make(card, &more, a, out);
    if r < 0 && maker != 0 {
        maker = 0;
        (*c).link = (*l).next;
        r = make(card, info, a, out);
    } // it says no: then as the engine wanted it
    if r < 0 {
        return r;
    }
    let d = *out;
    let (Some(submit), Some(show), Some(mk), Some(dc), Some(dd), Some(ds)): (
        Option<Submit>,
        Option<Show>,
        Option<MakeChain>,
        Option<DropOne>,
        _,
        Option<DropOne>,
    ) = (
        ask!(gdpa, d, "vkQueueSubmit"),
        ask!(gdpa, d, "vkQueuePresentKHR"),
        ask!(gdpa, d, "vkCreateSwapchainKHR"),
        ask!(gdpa, d, "vkDestroySwapchainKHR"),
        ask!(gdpa, d, "vkDestroyDevice"),
        ask!(gdpa, d, "vkDestroySemaphore"),
    ) else {
        return r;
    }; // a device without a window
    let mut b = Below {
        device: d as usize,
        gdpa,
        submit,
        show,
        make: mk,
        drop_chain: dc,
        drop_device: dd,
        drop_sem: ds,
        mode: None,
        sleep: None,
        mark: None,
        wait: None,
        lag: None,
        sem: 0,
    };
    if maker == 1 {
        b.mode = ask!(gdpa, d, "vkSetLatencySleepModeNV");
        b.sleep = ask!(gdpa, d, "vkLatencySleepNV");
        b.mark = ask!(gdpa, d, "vkSetLatencyMarkerNV");
        b.wait = ask!(gdpa, d, "vkWaitSemaphores");
        if b.wait.is_none() {
            b.wait = ask!(gdpa, d, "vkWaitSemaphoresKHR");
        }
        let t = SemType { kind: 1_000_207_002, next: null(), timeline: 1, start: 0 };
        let i = SemInfo { kind: 9, next: &t, flags: 0 };
        let ms: Option<unsafe extern "system" fn(P, *const SemInfo, P, *mut u64) -> i32> =
            ask!(gdpa, d, "vkCreateSemaphore");
        if ms.map_or(-1, |f| f(d, &i, null(), &mut b.sem)) != 0
            || b.mode.is_none()
            || b.sleep.is_none()
            || b.mark.is_none()
            || b.wait.is_none()
        {
            maker = 0;
        }
    } else if maker == 2 {
        b.lag = ask!(gdpa, d, "vkAntiLagUpdateAMD");
        if b.lag.is_none() {
            maker = 0;
        }
    }
    *BELOW.lock().unwrap_or_else(|e| e.into_inner()) = Some(b);
    MAKER.store(maker, Relaxed);
    r
}
unsafe extern "system" fn destroy_device(d: P, a: P) {
    let b = BELOW.lock().unwrap_or_else(|e| e.into_inner()).take_if(|b| b.device == d as usize);
    if let Some(b) = b {
        MAKER.store(0, Relaxed);
        if b.sem != 0 {
            (b.drop_sem)(d, b.sem, null());
        }
        (b.drop_device)(d, a);
    }
}
unsafe extern "system" fn create_swapchain(d: P, info: *const [u64; 13], a: P, out: *mut u64) -> i32 {
    let Some(b) = below() else { return -3 };
    if MAKER.load(Relaxed) != 1 {
        return (b.make)(d, info, a, out);
    }
    let mut i = *info;
    let f = Flag { kind: 1_000_505_007, next: i[1] as usize as *const Head, on: 1 };
    i[1] = &f as *const Flag as usize as u64;
    let r = (b.make)(d, &i, a, out);
    if r >= 0 {
        CHAIN.store(*out, Relaxed);
        MODE.store(u64::MAX, Relaxed);
    }
    r
}
unsafe extern "system" fn destroy_swapchain(d: P, s: u64, a: P) {
    let _ = CHAIN.compare_exchange(s, 0, Relaxed, Relaxed);
    if let Some(b) = below() {
        (b.drop_chain)(d, s, a);
    }
}
unsafe fn mark(b: &Below, id: u64, m: i32) {
    let s = CHAIN.load(Relaxed);
    if let (Some(f), true) = (b.mark, s != 0) {
        f(b.device as P, s, &Marker { kind: 1_000_505_002, next: null(), id, marker: m });
    }
}
unsafe extern "system" fn submit(q: P, n: u32, what: P, fence: u64) -> i32 {
    let Some(b) = below() else { return -3 };
    if MAKER.load(Relaxed) == 1 && !SUBMITTED.swap(true, Relaxed) {
        let id = FRAME.load(Relaxed);
        mark(&b, id, 1);
        mark(&b, id, 2);
    }
    (b.submit)(q, n, what, fence)
}
/// The end of a picture and the beginning of the next. The engine looks at the mouse right after this, so here is the place to wait.
unsafe extern "system" fn present(q: P, info: *const Present) -> i32 {
    let Some(b) = below() else { return -3 };
    let d = b.device as P;
    let id = FRAME.fetch_add(1, Relaxed);
    let (on, cap) = (ON.load(Relaxed), CAP.load(Relaxed));
    if SHOWN.fetch_add(1, Relaxed) == 30 {
        if let Some(p) = TRY.get() {
            let _ = std::fs::remove_file(p);
        }
    }
    match MAKER.load(Relaxed) {
        1 => {
            if !SUBMITTED.swap(false, Relaxed) {
                mark(&b, id, 1);
                mark(&b, id, 2);
            }
            mark(&b, id, 3);
            mark(&b, id, 4);
            let ids = vec![id; (*info).chains as usize];
            let p = PresentId { kind: 1_000_294_000, next: (*info).next, count: ids.len() as u32, ids: ids.as_ptr() };
            let r = (b.show)(q, &Present { next: &p as *const PresentId as *const Head, ..*info });
            mark(&b, id, 5);
            let s = CHAIN.load(Relaxed);
            if s == 0 {
                return r;
            }
            let (Some(mode), Some(sleep), Some(wait)) = (b.mode, b.sleep, b.wait) else { return r };
            let now = (cap as u64) << 1 | on as u64;
            if MODE.swap(now, Relaxed) != now {
                mode(
                    d,
                    s,
                    &SleepMode {
                        kind: 1_000_505_000,
                        next: null(),
                        low: on as u32,
                        boost: 0,
                        least_us: if on && cap > 0 { 1_000_000 / cap } else { 0 },
                    },
                );
            }
            if on
                && r >= 0
                && sleep(d, s, &Sleep { kind: 1_000_505_001, next: null(), semaphore: b.sem, value: id }) == 0
            {
                wait(
                    d,
                    &SemWait { kind: 1_000_207_004, next: null(), flags: 0, count: 1, all: &b.sem, values: &id },
                    100_000_000,
                );
            }
            mark(&b, id + 1, 0);
            r
        }
        2 => {
            let Some(lag) = b.lag else { return (b.show)(q, info) };
            let mode = if on { 1 } else { 2 };
            let tell = |stage: i32, frame: u64| {
                let s = LagStage { kind: 1_000_476_002, next: null(), stage, frame };
                lag(d, &Lag { kind: 1_000_476_001, next: null(), mode, most: if on { cap } else { 0 }, about: &s });
            };
            tell(1, id);
            let r = (b.show)(q, info);
            tell(0, id + 1);
            r
        }
        _ => (b.show)(q, info),
    }
}
unsafe fn ours(n: *const c_char, device: bool) -> Fun {
    macro_rules! f {
        ($x:expr) => {
            std::mem::transmute::<P, Fun>($x as P)
        };
    }
    match CStr::from_ptr(n).to_bytes() {
        b"vkGetDeviceProcAddr" => f!(swift_gdpa),
        b"vkDestroyDevice" => f!(destroy_device),
        b"vkCreateSwapchainKHR" => f!(create_swapchain),
        b"vkDestroySwapchainKHR" => f!(destroy_swapchain),
        b"vkQueueSubmit" => f!(submit),
        b"vkQueuePresentKHR" => f!(present),
        b"vkGetInstanceProcAddr" if !device => f!(swift_gipa),
        b"vkCreateInstance" if !device => f!(create_instance),
        b"vkCreateDevice" if !device => f!(create_device),
        _ => None,
    }
}
/// # Safety
/// Called by Vulkan's loader.
#[no_mangle]
pub unsafe extern "system" fn swift_gdpa(d: P, n: *const c_char) -> Fun {
    match below() {
        Some(b) if b.device == d as usize => ours(n, true).or_else(|| (b.gdpa)(d, n)),
        Some(b) => (b.gdpa)(d, n),
        None => None,
    }
}
/// # Safety
/// Called by Vulkan's loader.
#[no_mangle]
pub unsafe extern "system" fn swift_gipa(i: P, n: *const c_char) -> Fun {
    ours(n, false).or_else(|| next_gipa().and_then(|g| g(i, n)))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::mem::{offset_of, size_of};
    /// As the C compiler lays them out in vulkan_core.h.
    #[test]
    fn layout() {
        assert_eq!(
            [
                size_of::<DeviceInfo>(),
                size_of::<Flag>(),
                size_of::<SleepMode>(),
                size_of::<Sleep>(),
                size_of::<Marker>(),
                size_of::<Present>(),
                size_of::<PresentId>()
            ],
            [72, 24, 32, 32, 32, 64, 32]
        );
        assert_eq!(
            [
                size_of::<Lag>(),
                size_of::<LagStage>(),
                size_of::<SemType>(),
                size_of::<SemInfo>(),
                size_of::<SemWait>(),
                size_of::<Extension>()
            ],
            [32, 32, 32, 24, 40, 260]
        );
        assert_eq!(
            [
                offset_of!(DeviceInfo, count),
                offset_of!(DeviceInfo, names),
                offset_of!(Present, chains),
                offset_of!(Present, chain),
                offset_of!(SemWait, all)
            ],
            [48, 56, 32, 40, 24]
        );
    }
}
