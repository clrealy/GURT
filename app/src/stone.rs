//! .stone: AerynOS's package format (what moss installs), written and read with AerynOS's own `stone` crate
//! (vendor/stone), the way their build tool (boulder) does it: everything lives under /usr, so a stone's paths are
//! relative to it; files are stored once each by their XXH3-128 hash.
//!   gurt-app --stone-pack <tree> <out.stone> <name> <version> <release> <arch> <summary> [depends…]
//!   gurt-app --stone-unpack <file.stone> <dir>     → the files under <dir>/usr, the metadata printed as key = value
//!   gurt-app --stone-info <file.stone>             → just the metadata
use std::collections::HashMap;
use std::fs::{self, File};
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::os::unix::fs::{MetadataExt, PermissionsExt};
use std::path::{Path, PathBuf};
use stone::{
    StoneDecodedPayload, StoneDigestWriter, StoneDigestWriterHasher, StoneHeaderV1FileType, StonePayloadLayoutFile, StonePayloadLayoutRecord,
    StonePayloadMetaDependency, StonePayloadMetaPrimitive, StonePayloadMetaRecord, StonePayloadMetaTag, StoneWriter,
};

fn walk(dir: &Path, out: &mut Vec<PathBuf>) -> io::Result<()> {
    let mut entries: Vec<_> = fs::read_dir(dir)?.collect::<Result<_, _>>()?;
    entries.sort_by_key(|e| e.file_name());
    for e in entries {
        let p = e.path();
        out.push(p.clone());
        if e.file_type()?.is_dir() {
            walk(&p, out)?;
        }
    }
    Ok(())
}

/// a dependency the way moss writes them: "binary(gcc)", "soname(libc.so.6(x86_64))", "pkgconfig(gtk4)", or a package name
fn dep(s: &str) -> (StonePayloadMetaDependency, String) {
    use StonePayloadMetaDependency as D;
    if let Some((kind, rest)) = s.split_once('(') {
        if let Some(name) = rest.strip_suffix(')') {
            let k = match kind {
                "soname" => D::SharedLibrary,
                "pkgconfig" => D::PkgConfig,
                "interpreter" => D::Interpreter,
                "cmake" => D::CMake,
                "python" => D::Python,
                "binary" => D::Binary,
                "sysbinary" => D::SystemBinary,
                "pkgconfig32" => D::PkgConfig32,
                _ => D::PackageName,
            };
            if k != D::PackageName {
                return (k, name.to_string());
            }
        }
    }
    (D::PackageName, s.to_string())
}

fn hash_file(p: &Path, hasher: &mut StoneDigestWriterHasher) -> io::Result<u128> {
    hasher.reset();
    let mut w = StoneDigestWriter::new(io::sink(), hasher);
    io::copy(&mut File::open(p)?, &mut w)?;
    Ok(hasher.digest128())
}

pub fn pack(args: &[String]) -> Result<(), String> {
    if args.len() < 7 {
        return Err("usage: gurt-app --stone-pack <tree> <out.stone> <name> <version> <release> <arch> <summary> [depends…]".into());
    }
    let (tree, out) = (Path::new(&args[0]), Path::new(&args[1]));
    let release: u64 = args[4].parse().map_err(|_| format!("the release has to be a number, not {}", args[4]))?;
    let usr = tree.join("usr");
    if !usr.is_dir() {
        return Err(format!("{} has no usr/: everything in a .stone lives under /usr", tree.display()));
    }
    let s = |t: StonePayloadMetaTag, v: &str| StonePayloadMetaRecord { tag: t, primitive: StonePayloadMetaPrimitive::String(v.to_string()) };
    let u = |t: StonePayloadMetaTag, v: u64| StonePayloadMetaRecord { tag: t, primitive: StonePayloadMetaPrimitive::Uint64(v) };
    let mut meta = vec![
        s(StonePayloadMetaTag::Name, &args[2]),
        s(StonePayloadMetaTag::Version, &args[3]),
        u(StonePayloadMetaTag::Release, release),
        u(StonePayloadMetaTag::BuildRelease, 1),
        s(StonePayloadMetaTag::Architecture, &args[5]),
        s(StonePayloadMetaTag::Summary, &args[6]),
        s(StonePayloadMetaTag::Description, &args[6]),
        s(StonePayloadMetaTag::SourceID, &args[2]),
        s(StonePayloadMetaTag::Homepage, ""),
    ];
    for d in &args[7..] {
        let (k, n) = dep(d);
        meta.push(StonePayloadMetaRecord { tag: StonePayloadMetaTag::Depends, primitive: StonePayloadMetaPrimitive::Dependency(k, n) });
    }
    // the layout: every path under usr/ (minus the "/usr"), files by hash, owned by root
    let mut paths = Vec::new();
    walk(&usr, &mut paths).map_err(|e| format!("couldn't read {}: {e}", usr.display()))?;
    let mut hasher = StoneDigestWriterHasher::new();
    let mut layout = Vec::new();
    let mut files: Vec<(u128, PathBuf, u64)> = Vec::new();
    let mut seen = std::collections::HashSet::new();
    for p in &paths {
        let md = fs::symlink_metadata(p).map_err(|e| e.to_string())?;
        let target = format!("/{}", p.strip_prefix(&usr).unwrap().to_string_lossy());
        let ft = md.file_type();
        let file = if ft.is_symlink() {
            StonePayloadLayoutFile::Symlink(fs::read_link(p).map_err(|e| e.to_string())?.to_string_lossy().as_ref().into(), target.as_str().into())
        } else if ft.is_dir() {
            StonePayloadLayoutFile::Directory(target.as_str().into())
        } else if ft.is_file() {
            let h = hash_file(p, &mut hasher).map_err(|e| e.to_string())?;
            if seen.insert(h) {
                files.push((h, p.clone(), md.len()));
            }
            StonePayloadLayoutFile::Regular(h, target.as_str().into())
        } else {
            continue; // devices, fifos, sockets: not in a package
        };
        layout.push(StonePayloadLayoutRecord { uid: 0, gid: 0, mode: md.mode(), tag: 0, file });
    }
    files.sort_by(|a, b| b.2.cmp(&a.2)); // biggest first, like boulder
    let tmp = out.with_extension("stone.content");
    let mut f = File::create(out).map_err(|e| format!("couldn't write {}: {e}", out.display()))?;
    let mut w = StoneWriter::new(&mut f, StoneHeaderV1FileType::Binary).map_err(|e| e.to_string())?;
    w.add_payload(meta.as_slice()).map_err(|e| e.to_string())?;
    if !layout.is_empty() {
        w.add_payload(layout.as_slice()).map_err(|e| e.to_string())?;
    }
    if files.is_empty() {
        w.finalize().map_err(|e| e.to_string())?;
    } else {
        let mut content = File::options().read(true).append(true).create(true).truncate(false).open(&tmp).map_err(|e| e.to_string())?;
        let total: u64 = files.iter().map(|x| x.2).sum();
        let threads = std::thread::available_parallelism().map(|n| n.get() as u32).unwrap_or(1);
        let mut cw = w.with_content(&mut content, Some(total), threads).map_err(|e| e.to_string())?;
        for (_, p, _) in &files {
            cw.add_content(&mut File::open(p).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
        }
        cw.finalize().map_err(|e| e.to_string())?;
        let _ = fs::remove_file(&tmp);
    }
    f.flush().map_err(|e| e.to_string())?;
    Ok(())
}

fn prim(p: &StonePayloadMetaPrimitive) -> String {
    match p {
        StonePayloadMetaPrimitive::String(s) => s.clone(),
        StonePayloadMetaPrimitive::Uint64(n) => n.to_string(),
        StonePayloadMetaPrimitive::Int64(n) => n.to_string(),
        StonePayloadMetaPrimitive::Uint32(n) => n.to_string(),
        StonePayloadMetaPrimitive::Dependency(k, n) | StonePayloadMetaPrimitive::Provider(k, n) => {
            if *k == StonePayloadMetaDependency::PackageName { n.clone() } else { format!("{k}({n})") }
        }
        other => format!("{other:?}"),
    }
}

/// --stone-info <file>: just the metadata (key = value), nothing unpacked; --stone-unpack <file> <dir>: and the files
pub fn unpack(args: &[String]) -> Result<(), String> {
    if args.is_empty() {
        return Err("usage: gurt-app --stone-unpack <file.stone> <dir>  /  --stone-info <file.stone>".into());
    }
    let file = Path::new(&args[0]);
    let mut r = stone::read(File::open(file).map_err(|e| format!("couldn't open {}: {e}", file.display()))?).map_err(|e| format!("not a .stone package: {e}"))?;
    let payloads: Vec<StoneDecodedPayload> = r.payloads().map_err(|e| e.to_string())?.collect::<Result<_, _>>().map_err(|e| format!("a broken .stone: {e}"))?;
    let mut out = io::stdout().lock();
    for p in payloads.iter().filter_map(StoneDecodedPayload::meta) {
        for m in &p.body {
            let _ = writeln!(out, "{} = {}", m.tag, prim(&m.primitive));
        }
    }
    let Some(dir) = args.get(1).map(Path::new) else { return Ok(()) };
    let usr = dir.join("usr");
    fs::create_dir_all(&usr).map_err(|e| e.to_string())?;
    // the content: all files back to back; the index says where each one (by hash) starts and ends
    let mut blobs: HashMap<u128, (u64, u64)> = HashMap::new();
    let tmp = dir.join(".stone-content");
    if let Some(content) = payloads.iter().find_map(StoneDecodedPayload::content) {
        let mut c = File::options().read(true).write(true).create(true).truncate(true).open(&tmp).map_err(|e| e.to_string())?;
        r.unpack_content(content, &mut c).map_err(|e| format!("its content doesn't check out: {e}"))?;
        for idx in payloads.iter().filter_map(StoneDecodedPayload::index).flat_map(|p| p.body.iter()) {
            blobs.insert(idx.digest, (idx.start, idx.end));
        }
    }
    let mut content = File::open(&tmp).ok();
    for rec in payloads.iter().filter_map(StoneDecodedPayload::layout).flat_map(|p| p.body.iter()) {
        let rel = rec.file.target().trim_start_matches('/');
        if rel.split('/').any(|c| c == "..") {
            return Err(format!("🚩 {} tries to write outside /usr", rec.file.target()));
        }
        let dest = usr.join(rel);
        if let Some(parent) = dest.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
        match &rec.file {
            StonePayloadLayoutFile::Directory(_) => {
                fs::create_dir_all(&dest).map_err(|e| e.to_string())?;
                let _ = fs::set_permissions(&dest, fs::Permissions::from_mode(rec.mode & 0o7777));
            }
            StonePayloadLayoutFile::Symlink(src, _) => {
                let _ = fs::remove_file(&dest);
                std::os::unix::fs::symlink(src.as_ref() as &str, &dest).map_err(|e| e.to_string())?;
            }
            StonePayloadLayoutFile::Regular(h, _) => {
                let (start, end) = *blobs.get(h).ok_or_else(|| format!("{} has no content in the package", rec.file.target()))?;
                let c = content.as_mut().ok_or("the package has files but no content")?;
                c.seek(SeekFrom::Start(start)).map_err(|e| e.to_string())?;
                let mut o = File::create(&dest).map_err(|e| e.to_string())?;
                io::copy(&mut c.take(end - start), &mut o).map_err(|e| e.to_string())?;
                fs::set_permissions(&dest, fs::Permissions::from_mode(rec.mode & 0o7777)).map_err(|e| e.to_string())?;
            }
            _ => {}
        }
    }
    let _ = fs::remove_file(&tmp);
    Ok(())
}
