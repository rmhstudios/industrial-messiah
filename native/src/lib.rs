//! Native hot paths for Industrial Messiah. Rule of thumb: if it runs per tile, per cell, per texel or
//! per item, it lives here. Decisions that happen once a second stay in GDScript.
use godot::prelude::*;

mod arms;
mod belts;
mod captain;
mod caverns;
mod clay;
mod cloth;
mod clouds;
mod crooked;
mod crowd;
mod dice;
mod discord;
mod factory;
mod faults;
mod fertile;
mod figures;
mod fish;
mod foes;
mod fort;
mod gait;
mod garden;
mod herd;
mod ice;
mod imbue;
mod install;
mod keep;
mod land;
mod leaves;
mod ledger;
mod levels;
mod mac_rays;
mod mic;
mod noise;
mod rails;
mod ride;
mod roads;
mod rooms;
mod sand;
mod saves;
mod solid;
mod spice;
mod strokes;
mod swift;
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
unsafe impl ExtensionLibrary for Messiah {
    // No min_level() for this: the engine calls every stage in a normal start, and a library that asks for an early one cannot be reloaded.
    fn on_stage_init(stage: InitStage) {
        if stage == InitStage::Servers {
            faults::enter();
            swift::enter();
        }
    }
    fn on_stage_deinit(stage: InitStage) {
        if stage == InitStage::Servers {
            swift::leave();
            faults::leave();
        }
    }
}
