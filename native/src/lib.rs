//! Native hot paths for Industrial Messiah. Rule of thumb: if it runs per tile, per cell, per texel or
//! per item, it lives here. Decisions that happen once a second stay in GDScript.
use godot::prelude::*;

mod belts;
mod cloth;
mod discord;
mod factory;
mod figures;
mod mac_rays;
mod mic;
mod noise;
mod ride;
mod sand;
mod saves;
mod spice;
mod terrain;
mod tongue;
mod tree;
mod voice;
mod worm;

struct Messiah;

#[gdextension]
unsafe impl ExtensionLibrary for Messiah {}
