use portable_pty::{native_pty_system, ChildKiller, CommandBuilder, MasterPty, PtySize};
use std::{
    io::{Read, Write},
    path::Path,
};

pub struct Terminal {
    master: Box<dyn MasterPty + Send>,
    writer: Box<dyn Write + Send>,
    killer: Box<dyn ChildKiller + Send + Sync>,
}
impl Terminal {
    pub fn start(
        cwd: &Path,
        cols: u16,
        rows: u16,
        send: impl Fn(Option<&[u8]>) -> bool + Send + 'static,
    ) -> Result<Self, String> {
        let pair = native_pty_system()
            .openpty(size(cols, rows))
            .map_err(|e| e.to_string())?;
        #[cfg(unix)]
        let mut cmd =
            CommandBuilder::new(std::env::var("SHELL").unwrap_or_else(|_| "/bin/sh".into()));
        #[cfg(unix)]
        cmd.arg("-l");
        #[cfg(windows)]
        let mut cmd = CommandBuilder::new("powershell.exe");
        cmd.cwd(cwd);
        cmd.env("TERM", "xterm-256color");
        if let Some(bin) = opentool_directory() {
            if let Ok(value) = std::env::join_paths(std::iter::once(bin).chain(
                std::env::split_paths(&std::env::var_os("PATH").unwrap_or_default()),
            )) {
                cmd.env("PATH", value);
            }
        }
        let mut reader = pair.master.try_clone_reader().map_err(|e| e.to_string())?;
        let writer = pair.master.take_writer().map_err(|e| e.to_string())?;
        let mut child = pair.slave.spawn_command(cmd).map_err(|e| e.to_string())?;
        drop(pair.slave);
        let killer = child.clone_killer();
        std::thread::spawn(move || {
            let mut buf = [0; 16384];
            while let Ok(n) = reader.read(&mut buf) {
                if n == 0 || !send(Some(&buf[..n])) {
                    break;
                }
            }
            let _ = child.wait();
            send(None);
        });
        Ok(Self {
            master: pair.master,
            writer,
            killer,
        })
    }
    pub fn write(&mut self, data: &str) -> Result<(), String> {
        self.writer
            .write_all(data.as_bytes())
            .and_then(|()| self.writer.flush())
            .map_err(|e| e.to_string())
    }
    pub fn resize(&self, cols: u16, rows: u16) -> Result<(), String> {
        self.master
            .resize(size(cols, rows))
            .map_err(|e| e.to_string())
    }
}
impl Drop for Terminal {
    fn drop(&mut self) {
        let _ = self.killer.kill();
    }
}
fn size(cols: u16, rows: u16) -> PtySize {
    PtySize {
        rows: rows.max(1),
        cols: cols.max(1),
        pixel_width: 0,
        pixel_height: 0,
    }
}
fn opentool_directory() -> Option<std::path::PathBuf> {
    let arch = if cfg!(target_arch = "aarch64") {
        "arm64"
    } else {
        "x64"
    };
    let platform = if cfg!(target_os = "macos") {
        "darwin"
    } else if cfg!(windows) {
        "windows"
    } else {
        "linux"
    };
    let relative = format!("bin/opentool-cli/{platform}-{arch}");
    let exe = std::env::current_exe().ok()?;
    let parent = exe.parent()?;
    let mut dirs = vec![
        parent.join(&relative),
        parent.join("../Resources").join(&relative),
        parent.join("data").join(&relative),
    ];
    if cfg!(target_os = "macos") {
        for root in [
            std::path::PathBuf::from("/Applications"),
            dirs::home_dir()?.join("Applications"),
        ] {
            dirs.push(
                root.join("AgentOS Desktop.app/Contents/Resources")
                    .join(&relative),
            );
        }
    }
    dirs.into_iter().find(|p| {
        p.join(if cfg!(windows) {
            "opentool.exe"
        } else {
            "opentool"
        })
        .is_file()
    })
}
