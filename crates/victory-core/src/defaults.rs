//! This fork's defaults (superbodik/cool_fox): switches the repository's
//! launchers set, applied by `victory` itself to every one the environment
//! leaves unset, so that a run started some other way (a third-party
//! launcher, `victory run` typed by hand) has them too.
//!
//! A value the environment already has always wins, and
//! `VICTORY_FORK_DEFAULTS=0` applies none of them.

use std::ffi::OsString;

/// A switch this fork sets when the environment does not.
#[derive(Debug, PartialEq, Eq)]
pub struct ForkDefault {
    pub name: &'static str,
    pub value: &'static str,
    /// Why, for the log.
    pub why: &'static str,
}

/// The switches, in the order they are set.
pub const DEFAULTS: &[ForkDefault] = &[
    // Grand Theft Auto VI ends itself with a write to 0 at +0x23cf683 when
    // its main loop has not ticked for 30 s, as while its first world frames
    // wait for their pipelines (#80, #154). Its watchdog starts over while
    // bit 0 of title+0x71b6330 is set: written twice a second, and only into
    // the build whose image hash starts with b99f876b74d4a77f.
    ForkDefault {
        name: "VICTORY_POKE",
        value: "b99f876b74d4a77f@71b6330:1",
        why: "holds the title's 30 s watchdog (its write to 0 at +0x23cf683)",
    },
    // The title's own upscaler (6) in place of AMD FidelityFX FSR4 (7), the
    // title's pick on Series S: FSR4's pipelines are not made here
    // (DeserializeComputePipelineStateX answers E_NOTIMPL), its NewBE
    // fallback ends the run at +0x23cf683, and on NVIDIA its network took
    // 120 of an RTX 5060's 200 ms a frame (scripts/play-proton.sh).
    ForkDefault {
        name: "VICTORY_UPSCALER",
        value: "6",
        why: "the title's own upscaler, not FSR4 (no NewBE fallback crash, faster on NVIDIA)",
    },
    // A last try, with the wave-wide form, for compute programs every other
    // form refuses on a GPU of 32-lane waves (NVIDIA): their dispatches are
    // dropped otherwise, and a dropped dispatch the title waits for is what
    // stalled it into its watchdog (#86, #96). Only programs refused anyway
    // are touched; part of the shader cache's key.
    ForkDefault {
        name: "VICTORY_WAVE_WIDE",
        value: "last",
        why: "translates compute shaders 32-lane GPUs refuse otherwise",
    },
];

/// The defaults `get` (the environment's lookup) leaves unset or empty (as
/// [`crate::config`] takes an empty value); none if `VICTORY_FORK_DEFAULTS`
/// is `0`.
pub fn missing(get: impl Fn(&str) -> Option<OsString>) -> Vec<&'static ForkDefault> {
    if get("VICTORY_FORK_DEFAULTS").is_some_and(|v| v.to_str().is_some_and(|v| v.trim() == "0")) {
        return Vec::new();
    }
    DEFAULTS
        .iter()
        .filter(|d| get(d.name).is_none_or(|v| v.is_empty()))
        .collect()
}

/// Sets every one of [`missing`] in this process's environment and returns
/// them, for the log once there is one.
///
/// # Safety
/// No other thread may run yet (nor read the environment): call it first
/// thing in `main`.
pub unsafe fn apply() -> Vec<&'static ForkDefault> {
    let missing = missing(|name| std::env::var_os(name));
    for d in &missing {
        // SAFETY: the caller's promise: this is the only thread.
        unsafe { std::env::set_var(d.name, d.value) };
    }
    missing
}

#[cfg(test)]
mod tests {
    use super::*;

    fn env(set: &[(&str, &str)]) -> impl Fn(&str) -> Option<OsString> {
        let set: Vec<(String, String)> = set
            .iter()
            .map(|(k, v)| (k.to_string(), v.to_string()))
            .collect();
        move |name| {
            set.iter()
                .find(|(k, _)| k == name)
                .map(|(_, v)| OsString::from(v))
        }
    }

    fn names(found: &[&ForkDefault]) -> Vec<&'static str> {
        found.iter().map(|d| d.name).collect()
    }

    #[test]
    fn all_when_nothing_is_set() {
        assert_eq!(
            names(&missing(env(&[]))),
            ["VICTORY_POKE", "VICTORY_UPSCALER", "VICTORY_WAVE_WIDE"]
        );
    }

    #[test]
    fn a_value_already_set_wins() {
        // A launcher that asks for FSR4, or turns the watchdog hold off.
        let found = missing(env(&[("VICTORY_UPSCALER", "7"), ("VICTORY_POKE", "off")]));
        assert_eq!(names(&found), ["VICTORY_WAVE_WIDE"]);
    }

    #[test]
    fn an_empty_value_is_taken_as_unset() {
        let found = missing(env(&[("VICTORY_UPSCALER", ""), ("VICTORY_POKE", "off")]));
        assert_eq!(names(&found), ["VICTORY_UPSCALER", "VICTORY_WAVE_WIDE"]);
    }

    #[test]
    fn none_when_switched_off() {
        assert!(missing(env(&[("VICTORY_FORK_DEFAULTS", "0")])).is_empty());
        assert!(missing(env(&[("VICTORY_FORK_DEFAULTS", " 0 ")])).is_empty());
        assert_eq!(
            missing(env(&[("VICTORY_FORK_DEFAULTS", "1")])).len(),
            DEFAULTS.len()
        );
    }

    #[test]
    fn the_values_are_ones_the_readers_take() {
        let value = |name: &str| DEFAULTS.iter().find(|d| d.name == name).map(|d| d.value);
        // `VICTORY_UPSCALER`: 6 or 7 (victory-loader's `asked_upscaler`).
        assert!(matches!(value("VICTORY_UPSCALER"), Some("6" | "7")));
        // `VICTORY_WAVE_WIDE=last`: the value victory-shader's emit compares with.
        assert_eq!(value("VICTORY_WAVE_WIDE"), Some("last"));
        // `VICTORY_POKE`: `<hash>@<rva>:<byte>`, hex, the hash the launchers use.
        let poke = value("VICTORY_POKE").unwrap();
        let (hash, rest) = poke.split_once('@').unwrap();
        let (rva, byte) = rest.split_once(':').unwrap();
        assert_eq!(hash, "b99f876b74d4a77f");
        assert!(usize::from_str_radix(rva, 16).is_ok() && u8::from_str_radix(byte, 16).is_ok());
    }
}
