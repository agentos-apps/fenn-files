use crate::{platform, Explorer};
use fenn_core::tools::{
    directory,
    operations::{preview_changes, Mutation},
    search,
};
use fenn_core::{tools::storage::Database, Result};
use serde_json::{json, Value};
use std::{
    fs,
    io::Read,
    path::{Component, Path, PathBuf},
    process::{Command, Stdio},
    time::{Duration, Instant},
};
use tauri::AppHandle;

fn scoped(root: &Path, cwd: &Path, raw: &str, outside: bool, db: &Database) -> Result<PathBuf> {
    let mut target = PathBuf::new();
    for c in search::resolve(cwd, raw).components() {
        match c {
            Component::CurDir => {}
            Component::ParentDir => {
                target.pop();
            }
            other => target.push(other.as_os_str()),
        }
    }
    let ancestor = target
        .ancestors()
        .find(|p| fs::symlink_metadata(p).is_ok())
        .ok_or("Path unavailable")?;
    let actual = dunce::canonicalize(ancestor)?;
    if [&actual, &target]
        .into_iter()
        .any(|p| p.components().any(|c| c.as_os_str() == ".fenn") || db.is_database_file(p))
    {
        return Err("Private Fenn metadata".into());
    }
    if !outside && !actual.starts_with(root) {
        return Err("Access outside the active folder requires approval".into());
    }
    Ok(target)
}
pub fn call(app: &AppHandle, state: &Explorer, request: &Value) -> Result<Value> {
    let root = dunce::canonicalize(request["root"].as_str().ok_or("Missing active folder")?)?;
    let outside = request["outside"].as_bool().unwrap_or(false);
    let cwd = scoped(
        &root,
        &root,
        request["cwd"].as_str().unwrap_or(""),
        outside,
        &state.database,
    )?;
    let name = request["name"].as_str().ok_or("Missing operation")?;
    let args = &request["params"];
    let required = |key: &str| -> Result<&str> {
        args[key]
            .as_str()
            .filter(|p| !p.is_empty())
            .ok_or_else(|| format!("Missing {key}").into())
    };
    let resolve = |raw: &str| scoped(&root, &cwd, raw, outside, &state.database);
    match name {
        "pwd" => return Ok(json!({"cwd":cwd})),
        "ls" | "tree" | "find" | "glob" => {
            let path = resolve(args["path"].as_str().unwrap_or(""))?;
            let mut q = args.clone();
            // Validate the actual target while preserving relative-path result semantics.
            if q["path"].as_str().is_some_and(|s| s.starts_with('~')) {
                q["path"] = json!(path)
            }
            return search::listing(name, &cwd, &q);
        }
        "read_file" => return search::read_file(&resolve(required("path")?)?, args),
        "file_stat" => {
            let p = resolve(required("path")?)?;
            let e = directory::entry(&p)?;
            let mut info = json!({"path":p,"bytes":e.2,"mtime":search::iso_time(e.4)});
            if e.is_dir() {
                info["is_dir"] = json!(true)
            }
            return Ok(info);
        }
        "cd" => {
            let p = resolve(required("path")?)?;
            if !p.is_dir() {
                return Err("Expected a directory".into());
            }
            return Ok(json!({"cwd":p}));
        }
        "search_files_indexed" => {
            let path = resolve(args["folder_path"].as_str().unwrap_or(""))?;
            return state.index.query(&path, args.clone());
        }
        "preview_file_changes" => {
            let sources = args["source_paths"]
                .as_array()
                .filter(|v| !v.is_empty())
                .ok_or("Select files first")?;
            let names = args["new_names"].as_array();
            let folder = args["destination_folder"]
                .as_str()
                .map(resolve)
                .transpose()?;
            let exact = args["destination_path"].as_str().map(resolve).transpose()?;
            let find = args["find_text"].as_str().filter(|s| !s.is_empty());
            if [
                names.is_some(),
                folder.is_some(),
                exact.is_some(),
                find.is_some(),
            ]
            .into_iter()
            .filter(|b| *b)
            .count()
                != 1
            {
                return Err("Choose new_names, find_text, or a destination folder".into());
            }
            if names.is_some_and(|v| v.len() != sources.len()) {
                return Err("Provide one new name per source file".into());
            }
            let mut pairs = Vec::with_capacity(sources.len());
            for (i, raw) in sources.iter().enumerate() {
                let source = resolve(raw.as_str().ok_or("Invalid source file")?)?;
                let name = source
                    .file_name()
                    .and_then(|s| s.to_str())
                    .ok_or("Invalid file name")?;
                if source == root {
                    return Err("Cannot change the active folder".into());
                }
                let destination = if let Some(dir) = &folder {
                    directory::child(dir, name)?
                } else if let Some(target) = &exact {
                    if target.is_dir() || sources.len() > 1 {
                        directory::child(target, name)?
                    } else {
                        target.clone()
                    }
                } else {
                    let new_name = if let Some(names) = names {
                        names[i].as_str().ok_or("Invalid new name")?.to_owned()
                    } else {
                        name.replace(find.unwrap(), args["replace_text"].as_str().unwrap_or(""))
                    };
                    directory::child(source.parent().ok_or("Missing parent")?, &new_name)?
                };
                let destination = resolve(destination.to_str().ok_or("Invalid destination")?)?;
                pairs.push((source, destination));
            }
            return Ok(json!({"changes":preview_changes(pairs)}));
        }
        "open_file" | "list_open_with_apps" | "open_with" | "open_in_terminal" => {
            let p = resolve(required(if name == "open_in_terminal" {
                "directory_path"
            } else {
                "path"
            })?)?;
            if name == "open_file" && p.is_dir() {
                return Ok(json!({"openDirectory":p,"path":p,"opened":true,"success":true}));
            }
            let application = args["app_path"].as_str();
            let value = platform::system(app, name, &p, application)?;
            return Ok(match name {
                "list_open_with_apps" => {
                    let apps = value
                        .as_array()
                        .into_iter()
                        .flatten()
                        .map(|a| {
                            let mut item = json!({"name":a["name"],"path":a["path"]});
                            if a["isDefault"] == true {
                                item["is_default"] = json!(true)
                            }
                            item
                        })
                        .collect::<Vec<_>>();
                    json!({"path":p,"apps":apps})
                }
                "open_with" => json!({"path":p,"app_path":application,"opened":true}),
                "open_in_terminal" => {
                    json!({"directory_path":p,"app_path":application.unwrap_or(platform::terminal_app()),"opened":true})
                }
                _ => json!({"path":p,"opened":true}),
            });
        }
        "run_safe_command" => {
            return run_command(
                &root,
                &resolve(args["cwd"].as_str().unwrap_or(""))?,
                args,
                &state.database,
            )
        }
        _ => {}
    }
    let mut mutation = Mutation {
        action: String::new(),
        paths: vec![],
        directory: None,
        name: None,
        destination: None,
    };
    match name {
        "mkdir" | "create_file" => {
            let p = resolve(required("path")?)?;
            if name == "mkdir" && p.is_dir() {
                return Ok(json!({"path":p,"created":true,"success":true}));
            }
            let parent = p.parent().ok_or("Missing parent")?;
            if args["recursive"].as_bool().unwrap_or(true) {
                fs::create_dir_all(parent)?
            }
            mutation.action = if name == "mkdir" { "mkdir" } else { "create" }.into();
            mutation.directory = Some(parent.into());
            mutation.name = Some(
                p.file_name()
                    .and_then(|s| s.to_str())
                    .ok_or("Missing name")?
                    .into(),
            );
        }
        "cp" | "cp_many" | "mv" | "mv_many" | "rm" | "rm_many" => {
            let rm = name.starts_with("rm");
            mutation.action = if rm {
                "trash"
            } else if name.starts_with("cp") {
                "copy"
            } else {
                "move"
            }
            .into();
            mutation.paths = if name.ends_with("_many") {
                args[if rm { "paths" } else { "source_paths" }]
                    .as_array()
                    .ok_or("Missing paths")?
                    .iter()
                    .map(|v| resolve(v.as_str().ok_or("Invalid source")?))
                    .collect::<Result<Vec<_>>>()?
            } else {
                vec![resolve(required(if rm { "path" } else { "source_path" })?)?]
            };
            if mutation.paths.iter().any(|p| p == &root) {
                return Err("Cannot move or remove the active folder".into());
            }
            if !rm {
                let dest = resolve(required("destination_path")?)?;
                if mutation.paths.len() > 1 && !dest.exists() {
                    fs::create_dir_all(&dest)?
                }
                if dest.is_dir() {
                    mutation.directory = Some(dest)
                } else {
                    if mutation.paths.len() > 1 {
                        return Err("Multiple sources require a destination folder".into());
                    }
                    if let Some(parent) = dest.parent() {
                        fs::create_dir_all(parent)?
                    }
                    mutation.destination = Some(dest)
                }
            }
        }
        _ => return Err("Unknown Fenn tool".into()),
    }
    let out = state.operations.lock().unwrap().run(&mutation, "agent");
    let mut items=out.items.into_iter().map(|item|{
        if let Some(message)=item.error{return json!({"success":false,"error":{"code":format!("{name}_failed"),"message":message}})}
        match name {
            "mkdir"|"create_file"=>json!({"success":true,"created":true,"path":item.destination}),
            "rm"|"rm_many"=>json!({"success":true,"path":item.source,"trashed_path":item.destination}),
            _=>json!({"success":true,"source_path":item.source,"destination_path":item.destination})
        }
    }).collect::<Vec<_>>();
    let mut result = if name.ends_with("_many") {
        json!({"success":out.errors.is_empty(),"count":items.len(),"items":items})
    } else {
        items
            .pop()
            .unwrap_or_else(|| json!({"success":false,"error":{"message":out.errors.join(", ")}}))
    };
    if !out.errors.is_empty() {
        result["errors"] = json!(out.errors);
    }
    result["canUndo"] = json!(out.can_undo);
    Ok(result)
}

fn run_command(root: &Path, cwd: &Path, q: &Value, db: &Database) -> Result<Value> {
    let command = q["command"].as_str().ok_or("Missing command")?;
    let flags: &[&str] = match command {
        "pwd" | "which" | "realpath" | "dirname" | "basename" => &[],
        "ls" => &[
            "-a", "-A", "-l", "-h", "-t", "-r", "-S", "-d", "-1", "-la", "-lh",
        ],
        "tree" => &["-a", "-d", "-L", "-I", "-f", "--dirsfirst"],
        "cat" => &["-n", "-b", "-s"],
        "rg" => &[
            "-n",
            "-i",
            "-l",
            "-F",
            "-e",
            "-g",
            "-t",
            "-A",
            "-B",
            "-C",
            "--files",
            "--hidden",
            "--max-count",
            "--max-depth",
            "--line-number",
            "--ignore-case",
        ],
        "head" | "tail" => &["-n", "-c"],
        "wc" => &["-l", "-w", "-c", "-m"],
        "stat" => &["-f", "-c", "-x"],
        "file" => &["-b", "-I", "-i"],
        "mdls" => &["-name", "-raw"],
        "du" => &["-h", "-s", "-a", "-k", "-m", "-d", "--max-depth"],
        "xattr" => &["-l"],
        "find" => &[
            "-name",
            "-iname",
            "-path",
            "-ipath",
            "-type",
            "-maxdepth",
            "-mindepth",
            "-size",
            "-mtime",
            "-atime",
            "-ctime",
            "-user",
            "-group",
            "-perm",
            "-print",
        ],
        "sed" => &["-n"],
        _ => return Err("Command is not allowed".into()),
    };
    let args: Vec<&str> = q["args"]
        .as_array()
        .into_iter()
        .flatten()
        .map(|v| v.as_str().ok_or("Invalid command argument"))
        .collect::<std::result::Result<_, _>>()?;
    if command == "sed"
        && !(args.len() >= 2
            && args[0] == "-n"
            && args[1].ends_with('p')
            && args[1]
                .trim_end_matches('p')
                .chars()
                .all(|c| c.is_ascii_digit() || c == ',' || c == '$'))
    {
        return Err("Use sed -n with a print range".into());
    }
    for arg in &args {
        if arg.starts_with('-') && *arg != "--" && !flags.contains(arg) {
            return Err(format!("Unsupported {command} option: {arg}").into());
        }
        if !arg.starts_with('-')
            && (Path::new(arg).is_absolute() || cwd.join(arg).exists() || arg.contains(".."))
        {
            scoped(root, cwd, arg, false, db)?;
        }
    }
    let mut child = Command::new(command)
        .args(&args)
        .current_dir(cwd)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()?;
    fn capture(mut r: impl Read + Send + 'static) -> std::thread::JoinHandle<(String, bool)> {
        std::thread::spawn(move || {
            let mut bytes = Vec::new();
            let _ = r.by_ref().take(65537).read_to_end(&mut bytes);
            let _ = std::io::copy(&mut r, &mut std::io::sink());
            (
                String::from_utf8_lossy(&bytes[..bytes.len().min(65536)]).into_owned(),
                bytes.len() > 65536,
            )
        })
    }
    let out = capture(child.stdout.take().unwrap());
    let err = capture(child.stderr.take().unwrap());
    let start = Instant::now();
    let status = loop {
        if let Some(s) = child.try_wait()? {
            break s;
        }
        if start.elapsed() > Duration::from_secs(30) {
            let _ = child.kill();
            let _ = child.wait();
            return Err("Command timed out after 30 seconds".into());
        }
        std::thread::sleep(Duration::from_millis(15));
    };
    let (stdout, out_truncated) = out.join().unwrap_or_default();
    let (stderr, err_truncated) = err.join().unwrap_or_default();
    Ok(
        json!({"command":command,"args":args,"cwd":cwd,"exit_code":status.code(),"stdout":stdout,"stderr":stderr,"truncated":out_truncated||err_truncated}),
    )
}
