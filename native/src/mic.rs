//! The microphone of a Mac. Godot opens it while the game starts, and when there is none, as on a Mac mini, it gives up
//! on sound altogether. Nor does it say when the player refused. So `audio/driver/enable_input` is off on a Mac and an
//! audio queue brings the sound, on a thread of its own because opening one can take a while. Elsewhere Godot does it.
//!
//! Wireless headphones that lend their microphone fall back to the sound of a phone call, for everything they play. So
//! when the usual microphone is one of those and nobody chose it by name, the one built into the Mac is taken.
use godot::prelude::*;

#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct NativeMic {
    m: mac::Mic,
}
#[godot_api]
impl NativeMic {
    /// 0 opening, 1 open, 2 refused, 3 there is none.
    #[func]
    fn state(&self) -> i64 {
        self.m.state()
    }
    /// device: a line of AudioServer.get_input_device_list. Null where Godot itself is good enough. Closed when let go.
    #[func]
    fn open(device: GString) -> Option<Gd<Self>> {
        mac::Mic::open(&device.to_string()).map(|m| Gd::from_object(Self { m }))
    }
    #[func]
    fn rate() -> f64 {
        16000.0
    }
    /// What has come in since the last time.
    #[func]
    fn take(&mut self) -> PackedVector2Array {
        self.m.take().iter().map(|v| Vector2::new(*v, *v)).collect()
    }
}

#[cfg(not(target_os = "macos"))]
mod mac {
    pub enum Mic {}
    impl Mic {
        pub fn open(_: &str) -> Option<Self> {
            None
        }
        pub fn state(&self) -> i64 {
            match *self {}
        }
        pub fn take(&mut self) -> Vec<f32> {
            match *self {}
        }
    }
}

#[cfg(target_os = "macos")]
mod mac {
    use objc2::{class, msg_send, runtime::AnyObject};
    use objc2_foundation::NSString;
    use std::ffi::c_void;
    use std::ptr::{null, null_mut};
    use std::sync::atomic::{AtomicBool, AtomicI64, Ordering::Relaxed};
    use std::sync::{Arc, Mutex};
    use std::thread::{sleep, JoinHandle};
    use std::time::Duration;

    type Status = i32;
    #[repr(C)]
    struct Format {
        rate: f64,
        id: u32,
        flags: u32,
        packet_bytes: u32,
        packet_frames: u32,
        frame_bytes: u32,
        channels: u32,
        bits: u32,
        none: u32,
    }
    #[repr(C)]
    struct Buffer {
        room: u32,
        data: *mut c_void,
        bytes: u32,
        user: *mut c_void,
        packet_room: u32,
        packets: *mut c_void,
        packet_n: u32,
    }
    #[repr(C)]
    struct Property {
        what: u32,
        scope: u32,
        element: u32,
    }
    type Heard = extern "C" fn(*mut c_void, *mut c_void, *mut Buffer, *const c_void, u32, *const c_void);
    #[link(name = "AudioToolbox", kind = "framework")]
    extern "C" {
        fn AudioQueueNewInput(
            f: *const Format,
            heard: Heard,
            user: *mut c_void,
            runloop: *const c_void,
            mode: *const c_void,
            flags: u32,
            out: *mut *mut c_void,
        ) -> Status;
        fn AudioQueueAllocateBuffer(q: *mut c_void, bytes: u32, out: *mut *mut Buffer) -> Status;
        fn AudioQueueEnqueueBuffer(q: *mut c_void, b: *mut Buffer, n: u32, packets: *const c_void) -> Status;
        fn AudioQueueSetProperty(q: *mut c_void, what: u32, data: *const c_void, bytes: u32) -> Status;
        fn AudioQueueStart(q: *mut c_void, when: *const c_void) -> Status;
        fn AudioQueueStop(q: *mut c_void, now: u8) -> Status;
        fn AudioQueueDispose(q: *mut c_void, now: u8) -> Status;
    }
    #[link(name = "CoreAudio", kind = "framework")]
    extern "C" {
        fn AudioObjectGetPropertyData(
            o: u32,
            p: *const Property,
            n: u32,
            q: *const c_void,
            bytes: *mut u32,
            data: *mut c_void,
        ) -> Status;
    }
    #[link(name = "CoreFoundation", kind = "framework")]
    extern "C" {
        fn CFRelease(x: *const c_void);
    }
    #[link(name = "AVFoundation", kind = "framework")]
    extern "C" {}
    const fn code(s: &[u8; 4]) -> u32 {
        u32::from_be_bytes(*s)
    }

    #[derive(Default)]
    struct Shared {
        x: Mutex<Vec<f32>>,
        stop: AtomicBool,
        state: AtomicI64,
    }
    pub struct Mic {
        s: Arc<Shared>,
        thread: Option<JoinHandle<()>>,
    }
    impl Mic {
        pub fn open(device: &str) -> Option<Self> {
            let s = Arc::new(Shared::default());
            let id = device.rsplit_once('(').and_then(|q| q.1.trim_end_matches(')').parse().ok()); // Godot writes "Name (id)"
            let t = s.clone();
            let thread = std::thread::Builder::new().name("microphone".into()).spawn(move || run(&t, id)).ok();
            Some(Mic { s, thread })
        }
        pub fn state(&self) -> i64 {
            self.s.state.load(Relaxed)
        }
        pub fn take(&mut self) -> Vec<f32> {
            std::mem::take(&mut *self.s.x.lock().unwrap())
        }
    }
    impl Drop for Mic {
        /// The thread closes the microphone by itself. Nobody waits for it.
        fn drop(&mut self) {
            self.s.stop.store(true, Relaxed);
            self.thread.take();
        }
    }
    /// 0 not asked yet, 1 not allowed on this computer, 2 refused, 3 allowed.
    fn allowed() -> i64 {
        // SAFETY: a class method that takes a string and returns NSInteger. The media type for sound is the string "soun".
        unsafe {
            let kind = NSString::from_str("soun");
            let c: *const AnyObject = (class!(AVCaptureDevice) as *const objc2::runtime::AnyClass).cast();
            let n: isize = msg_send![c, authorizationStatusForMediaType: &*kind];
            n as i64
        }
    }
    fn read<T: Default>(o: u32, what: &[u8; 4]) -> Option<T> {
        let p = Property { what: code(what), scope: code(b"glob"), element: 0 };
        let mut v = T::default();
        let mut n = size_of::<T>() as u32;
        // SAFETY: at most n bytes are written to v.
        let e = unsafe { AudioObjectGetPropertyData(o, &p, 0, null(), &mut n, (&mut v as *mut T).cast()) };
        (e == 0).then_some(v)
    }
    /// The microphone in the Mac itself, when the usual one is that of wireless headphones.
    fn own() -> Option<u32> {
        let wireless = |o: u32| read::<u32>(o, b"tran").is_some_and(|t| t == code(b"blue") || t == code(b"blea"));
        let usual = read::<u32>(1, b"dIn ").filter(|o| *o != 0)?;
        if !wireless(usual) {
            return None;
        }
        let list = |o: u32, what: &[u8; 4], scope: &[u8; 4]| {
            let p = Property { what: code(what), scope: code(scope), element: 0 };
            let mut v = [0u32; 64];
            let mut n = size_of_val(&v) as u32;
            // SAFETY: at most n bytes are written to v.
            let e = unsafe { AudioObjectGetPropertyData(o, &p, 0, null(), &mut n, v.as_mut_ptr().cast()) };
            v[..if e == 0 { n as usize / 4 } else { 0 }].to_vec()
        };
        list(1, b"dev#", b"glob")
            .into_iter()
            .find(|&o| read::<u32>(o, b"tran") == Some(code(b"bltn")) && !list(o, b"stm#", b"inpt").is_empty())
    }
    extern "C" fn heard(user: *mut c_void, q: *mut c_void, b: *mut Buffer, _: *const c_void, _: u32, _: *const c_void) {
        // SAFETY: `run` keeps Shared alive until the queue is gone. The buffer belongs to us until it is given back.
        unsafe {
            let s = &*(user as *const Shared);
            let x = std::slice::from_raw_parts((*b).data as *const f32, (*b).bytes as usize / 4);
            if let Ok(mut v) = s.x.lock() {
                if v.len() < 16000 {
                    v.extend_from_slice(x); // more than a second behind: the game stands still and nobody is listening
                }
            }
            if !s.stop.load(Relaxed) {
                AudioQueueEnqueueBuffer(q, b, 0, null());
            }
        }
    }
    fn run(s: &Arc<Shared>, id: Option<u32>) {
        if read::<u32>(1, b"dIn ").unwrap_or(0) == 0 && id.is_none() {
            return s.state.store(3, Relaxed);
        }
        let id = id.or_else(own);
        while !s.stop.load(Relaxed) {
            let before = allowed();
            if before == 1 || before == 2 {
                return s.state.store(2, Relaxed);
            }
            let f = Format {
                rate: 16000.0,
                id: code(b"lpcm"),
                flags: 1 | 8,
                packet_bytes: 4,
                packet_frames: 1,
                frame_bytes: 4,
                channels: 1,
                bits: 32,
                none: 0,
            };
            let mut q = null_mut();
            // SAFETY: the queue is made, fed, stopped and thrown away here. Dispose waits for the last call of `heard`.
            unsafe {
                if AudioQueueNewInput(&f, heard, Arc::as_ptr(s) as *mut c_void, null(), null(), 0, &mut q) != 0 {
                    return s.state.store(3, Relaxed);
                }
                if let Some(uid) = id.and_then(|i| read::<usize>(i, b"uid ")).filter(|u| *u != 0) {
                    AudioQueueSetProperty(q, code(b"aqcd"), (&uid as *const usize).cast(), 8);
                    CFRelease(uid as *const c_void);
                }
                for _ in 0..4 {
                    let mut b = null_mut();
                    if AudioQueueAllocateBuffer(q, 320 * 4, &mut b) == 0 {
                        AudioQueueEnqueueBuffer(q, b, 0, null());
                    }
                }
                let e = AudioQueueStart(q, null()); // the first time, macOS asks the player now
                s.state.store(
                    if e != 0 {
                        3
                    } else if before == 3 {
                        1
                    } else {
                        0
                    },
                    Relaxed,
                );
                while e == 0 && !s.stop.load(Relaxed) && (before == 3 || allowed() == 0) {
                    sleep(Duration::from_millis(20));
                }
                AudioQueueStop(q, 1);
                AudioQueueDispose(q, 1);
                if e != 0 {
                    return;
                }
            }
            // the player has answered: once more with the new answer
        }
    }
}
