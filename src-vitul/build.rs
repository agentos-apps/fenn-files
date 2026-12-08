use serde_json::Value;
use std::{fs, path::Path};

fn main() {
    let root_config = Path::new("../vitul.conf.json");
    println!("cargo:rerun-if-changed={}", root_config.display());
    let mut runtime: Value =
        serde_json::from_slice(&fs::read(root_config).expect("Read Vitul config"))
            .expect("Parse Vitul config");
    let config = runtime.as_object_mut().unwrap();
    config.remove("schemaVersion");
    config.remove("agentos");
    if let Some(dist) = runtime["build"]["frontendDist"].as_str() {
        runtime["build"]["frontendDist"] = format!("../{dist}").into();
    }
    if let Some(icons) = runtime["bundle"]["icon"].as_array_mut() {
        for icon in icons {
            if let Some(path) = icon
                .as_str()
                .and_then(|name| name.strip_prefix("src-vitul/"))
            {
                *icon = path.to_owned().into();
            }
        }
    }
    let runtime_path = "tauri.conf.json";
    let generated = serde_json::to_vec_pretty(&runtime).expect("Render desktop config");
    if fs::read(runtime_path).ok().as_deref() != Some(&generated) {
        fs::write(runtime_path, generated).expect("Prepare the desktop build config");
    }
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("macos") {
        println!("cargo:rerun-if-changed=src/macos.m");
        cc::Build::new()
            .file("src/macos.m")
            .flag("-fobjc-arc")
            .compile("fenn_macos");
        println!("cargo:rustc-link-lib=framework=AppKit");
    }
    vitul_build::build();
}
