class_name Brood extends Part
## Serpents that carry people: whoever has overcome the crooked one is answered by its brood. Numbers in Data.BROOD.

var folk := {}                    ## name -> what theirs is called, for whoever laid a hand on the crooked one
var open := false                 ## a world from before, where somebody has ridden: it comes to anybody with a crook

## The crooked serpent has bowed to these.
func tamed(names: Array) -> void: for n: String in names: folk[n] = Data.BROOD.names[hash(n) % Data.BROOD.names.size()]
## May a serpent carry them at all?
func may(p: Sim.P) -> bool: return open or folk.has(p.name)
