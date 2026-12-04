use crate::Result;
use encoding_rs::{DecoderResult, GB18030};
use serde_json::{json, Value};
use std::{borrow::Cow, fs, path::Path};

pub(super) fn decode_delimited(bytes: &[u8], truncated: bool) -> Cow<'_, str> {
    match std::str::from_utf8(bytes) {
        Ok(text) => return Cow::Borrowed(text),
        Err(error) if truncated && error.error_len().is_none() => {
            // The byte limit can split the last character in an otherwise valid UTF-8 prefix.
            return String::from_utf8_lossy(&bytes[..error.valid_up_to()]);
        }
        Err(_) if bytes.starts_with(b"\xef\xbb\xbf") => return String::from_utf8_lossy(bytes),
        Err(_) => {}
    }

    let mut decoder = GB18030.new_decoder_without_bom_handling();
    let Some(capacity) = decoder.max_utf8_buffer_length_without_replacement(bytes.len()) else {
        return String::from_utf8_lossy(bytes);
    };
    let mut text = String::with_capacity(capacity);
    // Leave an incomplete final character pending when the preview was capped.
    let (result, _) = decoder.decode_to_string_without_replacement(bytes, &mut text, !truncated);
    if result == DecoderResult::InputEmpty {
        Cow::Owned(text)
    } else {
        String::from_utf8_lossy(bytes)
    }
}

pub fn zip(path: &Path) -> Result<Value> {
    let mut archive = zip::ZipArchive::new(fs::File::open(path)?)?;
    let mut items = Vec::new();
    let mut size = 0u64;
    for i in 0..archive.len() {
        let e = archive.by_index_raw(i)?;
        size = size.saturating_add(e.size());
        if i < 1000 {
            // Some ZIP writers store UTF-8 names without setting the encoding flag.
            let name = std::str::from_utf8(e.name_raw()).unwrap_or(e.name());
            items.push(json!({"name":name,"size":e.size(),"directory":e.is_dir()}));
        }
    }
    Ok(json!({"total":archive.len(),"size":size,"items":items}))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::{Cursor, Write};
    use zip::{write::SimpleFileOptions, ZipArchive, ZipWriter};

    #[test]
    fn previews_utf8_names_with_or_without_the_flag_and_keeps_cp437_names() {
        let mut writer = ZipWriter::new(Cursor::new(Vec::new()));
        let options = SimpleFileOptions::default();
        writer.add_directory("中文目录/", options).unwrap();
        writer.start_file("中文目录/发票.txt", options).unwrap();
        writer.write_all(b"sample").unwrap();
        writer.start_file("标准.txt", options).unwrap();
        writer.start_file("e.txt", options).unwrap();
        let mut bytes = writer.finish().unwrap().into_inner();
        let headers = {
            let mut archive = ZipArchive::new(Cursor::new(&bytes)).unwrap();
            [0, 1, 3].map(|index| {
                let entry = archive.by_index_raw(index).unwrap();
                (
                    entry.header_start() as usize,
                    entry.central_header_start() as usize,
                )
            })
        };
        // Clear the UTF-8 flag in both headers for the first two entries.
        for (local, central) in &headers[..2] {
            bytes[local + 7] &= !0x08;
            bytes[central + 9] &= !0x08;
        }
        // Replace the first byte of the last name with the CP437 encoding of é.
        let (local, central) = headers[2];
        bytes[local + 30] = 0x82;
        bytes[central + 46] = 0x82;

        let fixture = tempfile::NamedTempFile::new().unwrap();
        fs::write(fixture.path(), bytes).unwrap();
        assert_eq!(
            zip(fixture.path()).unwrap(),
            json!({"total": 4, "size": 6, "items": [
                {"name": "中文目录/", "size": 0, "directory": true},
                {"name": "中文目录/发票.txt", "size": 6, "directory": false},
                {"name": "标准.txt", "size": 0, "directory": false},
                {"name": "é.txt", "size": 0, "directory": false}
            ]})
        );
    }
}
