fn main() {
    println!("cargo:rerun-if-changed=res");
    if std::env::var("CARGO_CFG_WINDOWS").is_ok() {
        let r = embed_resource::compile("res/app.rc", embed_resource::NONE).manifest_required();
        // a check from another system has no resource compiler and needs none; a build on Windows must have the manifest
        if cfg!(windows) { r.unwrap() } else if r.is_err() { println!("cargo:warning=no resource compiler: built without icon and manifest") }
    }
}
