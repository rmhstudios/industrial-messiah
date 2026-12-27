//! Native hot paths for Industrial Messiah. Rule of thumb: if it runs per tile, per cell, per texel or
//! per item, it lives here. Decisions that happen once a second stay in GDScript.
use godot::prelude::*;

mod belts;
mod cloth;
mod discord;
mod factory;
mod figures;
mod foes;
mod garden;
mod leaves;
mod mac_rays;
mod mic;
mod noise;
mod rails;
mod ride;
mod sand;
mod saves;
mod spice;
mod strokes;
mod tempo;
mod terrain;
mod tongue;
mod track;
mod tree;
mod voice;
mod water;
mod worm;

struct Messiah;

#[gdextension]
unsafe impl ExtensionLibrary for Messiah {}
