//! GURT.app and gpm:// links: macOS doesn't put a link on the command line, it sends the app an Apple event
//! (kInternetEventClass / kAEGetURL, both 'GURL'). this catches it, at launch and while GURT is open, and the window
//! picks it up on its next frame (app.rs: the same confirm as everywhere else)
use objc2::rc::Retained;
use objc2::runtime::{AnyObject, NSObject};
use objc2::{class, define_class, msg_send, sel, AnyThread};
use objc2_foundation::NSString;
use std::sync::Mutex;

pub static LINKS: Mutex<Vec<String>> = Mutex::new(Vec::new());
const GURL: u32 = u32::from_be_bytes(*b"GURL");
const DIRECT: u32 = u32::from_be_bytes(*b"----"); // keyDirectObject: the URL itself

define_class!(
    // SAFETY: NSObject has no subclassing requirements, and Handler doesn't implement Drop
    #[unsafe(super(NSObject))]
    #[name = "GurtLinkHandler"]
    struct Handler;

    impl Handler {
        #[unsafe(method(handleGetURLEvent:withReplyEvent:))]
        fn handle(&self, event: &AnyObject, _reply: &AnyObject) {
            // SAFETY: an NSAppleEventDescriptor, asked for its direct object and that one's string
            let d: Option<Retained<AnyObject>> = unsafe { msg_send![event, paramDescriptorForKeyword: DIRECT] };
            let s: Option<Retained<NSString>> = d.and_then(|d| unsafe { msg_send![&*d, stringValue] });
            if let (Some(s), Ok(mut l)) = (s, LINKS.lock()) {
                l.push(s.to_string());
            }
            if let Some(r) = crate::jobs::REPAINT.get() {
                r();
            }
        }
    }
);

/// before the window opens (so the link that launched GURT isn't missed)
pub fn install() {
    let this = Handler::alloc().set_ivars(());
    // SAFETY: NSObject's init; NSAppleEventManager's documented handler signature
    let h: Retained<Handler> = unsafe { msg_send![super(this), init] };
    let m: Retained<AnyObject> = unsafe { msg_send![class!(NSAppleEventManager), sharedAppleEventManager] };
    unsafe {
        let _: () = msg_send![&*m, setEventHandler: &*h, andSelector: sel!(handleGetURLEvent:withReplyEvent:), forEventClass: GURL, andEventID: GURL];
    }
    std::mem::forget(h); // the manager doesn't keep it: it lives as long as GURT does
}
pub fn take() -> Option<String> {
    LINKS.lock().ok().and_then(|mut l| (!l.is_empty()).then(|| l.remove(0)))
}
