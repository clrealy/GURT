//! where the samples go on Linux and the BSDs. The system's own sound libraries, opened when they're needed (dlopen: the app
//! starts without them too): PulseAudio's, which PipeWire answers as well, then pw-cat, then ALSA's, then paplay / aplay.
use std::ffi::{c_char, c_int, c_long, c_ulong, c_void, CString};
use std::io::Write;
use std::process::{Child, Command, Stdio};
use std::ptr::{null, null_mut};
use std::sync::{Mutex, OnceLock};

const RATE: u32 = 44100; // mono, 16 bit
const LATENCY_MS: u32 = 200;

/// what plays GURT's sounds here, or why nothing does (Settings shows it)
static HOW: Mutex<String> = Mutex::new(String::new());
pub fn how() -> String {
    HOW.lock().map(|h| h.clone()).unwrap_or_default()
}
fn note(s: &str) {
    if let Ok(mut h) = HOW.lock() {
        if *h != s {
            *h = s.into();
        }
    }
}

fn lib(names: &[&str]) -> usize {
    for n in names {
        let c = CString::new(*n).unwrap();
        let h = unsafe { libc::dlopen(c.as_ptr(), libc::RTLD_NOW | libc::RTLD_LOCAL) };
        if !h.is_null() {
            return h as usize;
        }
    }
    0
}
/// a function out of an opened library, as the type it's asked for
macro_rules! sym {
    ($h:expr, $name:literal) => {{
        let p = unsafe { libc::dlsym($h as *mut c_void, concat!($name, "\0").as_ptr() as *const c_char) };
        if p.is_null() {
            return None;
        }
        unsafe { std::mem::transmute(p) }
    }};
}

#[repr(C)]
struct PaSpec { format: c_int, rate: u32, channels: u8 }
#[repr(C)]
struct PaAttr { maxlength: u32, tlength: u32, prebuf: u32, minreq: u32, fragsize: u32 }
type PaNew = unsafe extern "C" fn(*const c_char, *const c_char, c_int, *const c_char, *const c_char, *const PaSpec, *const c_void, *const PaAttr, *mut c_int) -> *mut c_void;
struct Pulse {
    new: PaNew,
    write: unsafe extern "C" fn(*mut c_void, *const c_void, usize, *mut c_int) -> c_int,
    drain: unsafe extern "C" fn(*mut c_void, *mut c_int) -> c_int,
    flush: unsafe extern "C" fn(*mut c_void, *mut c_int) -> c_int,
    free: unsafe extern "C" fn(*mut c_void),
}
fn pulse() -> Option<&'static Pulse> {
    static L: OnceLock<Option<Pulse>> = OnceLock::new();
    L.get_or_init(|| {
        let h = lib(&["libpulse-simple.so.0", "libpulse-simple.so"]);
        (h != 0).then_some(())?;
        Some(Pulse { new: sym!(h, "pa_simple_new"), write: sym!(h, "pa_simple_write"), drain: sym!(h, "pa_simple_drain"), flush: sym!(h, "pa_simple_flush"), free: sym!(h, "pa_simple_free") })
    })
    .as_ref()
}

struct Alsa {
    open: unsafe extern "C" fn(*mut *mut c_void, *const c_char, c_int, c_int) -> c_int,
    nonblock: unsafe extern "C" fn(*mut c_void, c_int) -> c_int,
    params: unsafe extern "C" fn(*mut c_void, c_int, c_int, u32, u32, c_int, u32) -> c_int,
    writei: unsafe extern "C" fn(*mut c_void, *const c_void, c_ulong) -> c_long,
    recover: unsafe extern "C" fn(*mut c_void, c_int, c_int) -> c_int,
    drain: unsafe extern "C" fn(*mut c_void) -> c_int,
    drop: unsafe extern "C" fn(*mut c_void) -> c_int,
    close: unsafe extern "C" fn(*mut c_void) -> c_int,
}
fn alsa() -> Option<&'static Alsa> {
    static L: OnceLock<Option<Alsa>> = OnceLock::new();
    L.get_or_init(|| {
        let h = lib(&["libasound.so.2"]);
        (h != 0).then_some(())?;
        Some(Alsa {
            open: sym!(h, "snd_pcm_open"), nonblock: sym!(h, "snd_pcm_nonblock"), params: sym!(h, "snd_pcm_set_params"), writei: sym!(h, "snd_pcm_writei"),
            recover: sym!(h, "snd_pcm_recover"), drain: sym!(h, "snd_pcm_drain"), drop: sym!(h, "snd_pcm_drop"), close: sym!(h, "snd_pcm_close"),
        })
    })
    .as_ref()
}

/// one playing stream
pub struct Out(Kind);
enum Kind {
    Pulse(&'static Pulse, *mut c_void),
    Alsa(&'static Alsa, *mut c_void),
    Pipe(Child),
}

fn open_pulse() -> Option<Kind> {
    let l = pulse()?;
    let spec = PaSpec { format: 3, rate: RATE, channels: 1 }; // PA_SAMPLE_S16LE
    let tlength = RATE * 2 * LATENCY_MS / 1000;
    let attr = PaAttr { maxlength: u32::MAX, tlength, prebuf: u32::MAX, minreq: u32::MAX, fragsize: u32::MAX };
    let mut err = 0;
    let s = unsafe { (l.new)(null(), c"GURT".as_ptr(), 1, null(), c"GURT".as_ptr(), &spec, null(), &attr, &mut err) };
    (!s.is_null()).then_some(Kind::Pulse(l, s))
}

fn open_alsa() -> Option<Kind> {
    let l = alsa()?;
    let mut h = null_mut();
    unsafe {
        // non-blocking just for the opening: a sound card another program holds would wait forever
        if (l.open)(&mut h, c"default".as_ptr(), 0, 1) < 0 {
            return None;
        }
        (l.nonblock)(h, 0);
        if (l.params)(h, 2, 3, 1, RATE, 1, LATENCY_MS * 1000) < 0 { // S16_LE, read/write interleaved
            (l.close)(h);
            return None;
        }
    }
    Some(Kind::Alsa(l, h))
}

fn pipe(cmd: &[&str]) -> Option<Kind> {
    crate::data::has(cmd[0]).then_some(())?;
    Command::new(cmd[0]).args(&cmd[1..]).stdin(Stdio::piped()).stdout(Stdio::null()).stderr(Stdio::null()).spawn().ok().map(Kind::Pipe)
}
/// PipeWire's own player. newer ones only take plain samples on stdin with --raw, older ones don't know the word
fn open_pw() -> Option<Kind> {
    static RAW: OnceLock<bool> = OnceLock::new();
    let dir = std::env::var("PIPEWIRE_RUNTIME_DIR").or_else(|_| std::env::var("XDG_RUNTIME_DIR")).ok()?;
    std::path::Path::new(&dir).join("pipewire-0").exists().then_some(())?;
    crate::data::has("pw-cat").then_some(())?;
    let raw = *RAW.get_or_init(|| Command::new("pw-cat").arg("--help").output().is_ok_and(|o| [o.stdout, o.stderr].iter().any(|b| String::from_utf8_lossy(b).contains("--raw"))));
    let mut c = vec!["pw-cat", "--playback", "--format", "s16", "--rate", "44100", "--channels", "1", "--latency", "200ms"];
    if raw {
        c.push("--raw");
    }
    c.push("-");
    pipe(&c)
}

type Opener = fn() -> Option<Kind>;
const WAYS: [(&str, Opener); 5] = [
    ("PulseAudio / PipeWire", open_pulse),
    ("PipeWire (pw-cat)", open_pw),
    ("ALSA", open_alsa),
    ("PulseAudio (paplay)", || pipe(&["paplay", "--raw", "--format=s16le", "--rate=44100", "--channels=1", "--latency-msec=200", "--client-name=GURT"])),
    ("ALSA (aplay)", || pipe(&["aplay", "-q", "-t", "raw", "-f", "S16_LE", "-r", "44100", "-c", "1"])),
];

impl Out {
    /// the first way that works here
    pub fn open() -> Option<Out> {
        for (name, open) in WAYS {
            if let Some(k) = open() {
                note(name);
                return Some(Out(k));
            }
        }
        note("");
        None
    }
    /// waits while the buffer is full. false: it's over (the sound server went away…)
    pub fn write(&mut self, pcm: &[u8]) -> bool {
        match &mut self.0 {
            Kind::Pulse(l, s) => unsafe { (l.write)(*s, pcm.as_ptr() as *const c_void, pcm.len(), null_mut()) == 0 },
            Kind::Alsa(l, h) => {
                let (mut at, frames) = (0, pcm.len() / 2);
                while at < frames {
                    let n = unsafe { (l.writei)(*h, pcm[at * 2..].as_ptr() as *const c_void, (frames - at) as c_ulong) };
                    if n >= 0 {
                        at += n as usize;
                    } else if unsafe { (l.recover)(*h, n as c_int, 1) } < 0 {
                        return false;
                    }
                }
                true
            }
            Kind::Pipe(ch) => ch.stdin.as_mut().is_some_and(|w| w.write_all(pcm).is_ok()),
        }
    }
    /// let what's still in the buffer play, then close
    pub fn finish(mut self) {
        match &mut self.0 {
            Kind::Pulse(l, s) => unsafe { (l.drain)(*s, null_mut()); },
            Kind::Alsa(l, h) => unsafe { (l.drain)(*h); },
            Kind::Pipe(ch) => {
                drop(ch.stdin.take());
                let _ = ch.wait();
            }
        }
    }
    /// quiet, now
    pub fn stop(mut self) {
        match &mut self.0 {
            Kind::Pulse(l, s) => unsafe { (l.flush)(*s, null_mut()); },
            Kind::Alsa(l, h) => unsafe { (l.drop)(*h); },
            Kind::Pipe(ch) => {
                let _ = ch.kill();
            }
        }
    }
}
impl Drop for Out {
    fn drop(&mut self) {
        match &mut self.0 {
            Kind::Pulse(l, s) => unsafe { (l.free)(*s) },
            Kind::Alsa(l, h) => unsafe { (l.close)(*h); },
            Kind::Pipe(ch) => {
                drop(ch.stdin.take());
                let _ = ch.wait();
            }
        }
    }
}
