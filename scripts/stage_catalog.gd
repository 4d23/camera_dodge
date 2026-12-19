class_name StageCatalog
extends RefCounted
## Defines the World Museum Tour stages (Paris, Los Angeles, New York),
## their custom exhibits, sequential unlock persistence, and Collection Gallery archive.

const DEFAULT_SAVE_PATH := "user://stage_progress.json"

## Active stage selected from the globe menu. When empty (e.g. direct main.tscn
## launch in legacy unit tests), main.gd runs the default 2-floor Louvre layout.
static var selected_stage_id := ""
static var save_path_override := ""

const STAGES := [
	{
		"id": "stage_1",
		"index": 0,
		"numeral": "STAGE I",
		"city": "Paris",
		"short_pin": "Paris · The Louvre",
		"coords_label": "48.86° N, 2.34° E  ·  PARIS, FRANCE",
		"lat": 48.86,
		"lon": 2.34,
		"title": "Musée du Louvre",
		"subtitle": "Cour Carrée Antiquities & Denon Wing",
		"galleries_label": "2 Floors  ·  Sully & Denon (10)",
		"crowd_label": "Parisian Connoisseurs & Tour Flags",
		"description": "Navigate the Cour Carrée antiquities courtyard, climb the Daru Staircase, and slip past the Mona Lisa partition crowd in Salle des États.",
		"artwork_path": "res://assets/artworks/mona_lisa.jpg",
		"landmark_path": "res://assets/globe/landmark_paris.png",
		"theme_id": "louvre",
		"museum_tag": "louvre",
		"outfit_set": "paris",
		"level_scenes": [
			"res://levels/louvre_sully_0.tscn",
			"res://levels/louvre_denon_1.tscn",
		],
		"allowed_floors": [0, 1],
		"start_floor": 0,
		"density_multiplier": 0.85,
		"starting_coins": 3,
		"type_weights": {
			"regular": 0.54,
			"kid": 0.14,
			"influencer": 0.10,
			"elderly": 0.22,
		},
		"custom_exhibits": [],
	},
	{
		"id": "stage_2",
		"index": 1,
		"numeral": "STAGE II",
		"city": "Los Angeles",
		"short_pin": "LA · The Broad",
		"coords_label": "34.05° N, 118.25° W  ·  LOS ANGELES, USA",
		"lat": 34.05,
		"lon": -118.25,
		"title": "The Broad",
		"subtitle": "Skylit Veil Pavilion & Infinity Mirror Room",
		"galleries_label": "3F Veil Gallery  ·  6 Installations",
		"crowd_label": "DTLA Gimbal Livestreamers",
		"description": "Arrive via the Oculus core into open-plan concrete galleries, dodge gimbal vloggers in the Pop Plaza, and brave the single-door Infinity Mirror Room.",
		"artwork_path": "res://assets/globe/preview_la.png",
		"landmark_path": "res://assets/globe/landmark_la.png",
		"theme_id": "la_modern",
		"museum_tag": "la_modern",
		"outfit_set": "la",
		"level_scenes": [
			"res://levels/broad_veil_0.tscn",
		],
		"allowed_floors": [0],
		"start_floor": 0,
		"density_multiplier": 1.05,
		"starting_coins": 3,
		"type_weights": {
			"regular": 0.36,
			"kid": 0.16,
			"influencer": 0.30,
			"elderly": 0.18,
		},
		"custom_exhibits": [],
	},
	{
		"id": "stage_3",
		"index": 2,
		"numeral": "STAGE III",
		"city": "New York",
		"short_pin": "New York · Natural History",
		"coords_label": "40.78° N, 73.97° W  ·  NEW YORK CITY, USA",
		"lat": 40.78,
		"lon": -73.97,
		"title": "Natural History Museum",
		"subtitle": "Ocean Life Hall, Diorama Alcoves & 4F Fossil Loop",
		"galleries_label": "2 Floors  ·  1F Ocean & 4F Dino Loop",
		"crowd_label": "Field-Trip Kid Packs & Flash Rush",
		"description": "Duck into darkened 3-sided forest diorama alcoves beneath the Blue Whale, then climb to the 4th-floor oval Dinosaur Loop where school-trip kids sprint laps.",
		"artwork_path": "res://assets/globe/preview_ny.png",
		"landmark_path": "res://assets/globe/landmark_ny.png",
		"theme_id": "ny_natural_history",
		"museum_tag": "ny_natural_history",
		"outfit_set": "ny",
		"level_scenes": [
			"res://levels/amnh_ocean_0.tscn",
			"res://levels/amnh_fossils_1.tscn",
		],
		"allowed_floors": [0, 1],
		"start_floor": 0,
		"density_multiplier": 1.22,
		"starting_coins": 4,
		"type_weights": {
			"regular": 0.40,
			"kid": 0.30,
			"influencer": 0.12,
			"elderly": 0.18,
		},
		"custom_exhibits": [],
	},
	{
		"id": "stage_4",
		"index": 3,
		"numeral": "STAGE IV",
		"city": "North Pole",
		"short_pin": "North Pole · Ice Cave",
		"coords_label": "90.00° N, 0.00° E  ·  HIGH ARCTIC ICE CAP",
		"lat": 88.0,
		"lon": -28.0,
		"title": "Arctic Ice Cave",
		"subtitle": "Slippery Glacier Grottoes & Permafrost Anomalies",
		"galleries_label": "Sub-Glacial Cavern  ·  6 Exhibits",
		"crowd_label": "Bigfoot, Polar Bears, Tipsy Orcas & Walruses",
		"description": "Bundle into your Arctic snow parka and glide across slippery glacier floors—dodge towering Polar Bears and Bigfoot vloggers, weave past tipsy Orca hangouts, and slip around senior Walrus herds.",
		"artwork_path": "res://assets/globe/preview_north_pole.png",
		"landmark_path": "res://assets/globe/landmark_north_pole.png",
		"theme_id": "north_pole_ice_cave",
		"museum_tag": "north_pole",
		"outfit_set": "north_pole",
		"player_outfit": "arctic",
		"slippery_ice": true,
		"no_tour_guide": true,
		"level_scenes": [
			"res://levels/north_pole_cave_0.tscn",
		],
		"allowed_floors": [0],
		"start_floor": 0,
		"density_multiplier": 1.12,
		"starting_coins": 4,
		"type_weights": {
			"regular": 0.28,
			"kid": 0.14,
			"influencer": 0.18,
			"drunk_orca": 0.22,
			"elderly": 0.18,
		},
		"custom_exhibits": [],
	},
	{
		"id": "stage_5",
		"index": 4,
		"numeral": "STAGE V",
		"city": "Hawaii",
		"short_pin": "Hawaii · Rainforest Trail",
		"coords_label": "21.33° N, 157.80° W  ·  MĀNOA VALLEY, HONOLULU",
		"lat": 21.33,
		"lon": -157.80,
		"title": "Mānoa Rainforest Trail",
		"subtitle": "Side-Scrolling Banyan Path, Rope Bridge & Twin Falls",
		"galleries_label": "Sideways Trail  ·  6 Viewpoints",
		"crowd_label": "Trail Sprinters, Aloha Lenses & Rangers",
		"description": "Hike a fixed side-scrolling rainforest path from the Banyan Trailhead to Mānoa Twin Falls—duck behind mossy boulders, time your dash across the single-file rope bridge, and hop creek stepping-stones past hiking groups.",
		"artwork_path": "res://assets/globe/preview_hawaii.png",
		"landmark_path": "res://assets/globe/landmark_hawaii.png",
		"theme_id": "hawaii_rainforest",
		"museum_tag": "hawaii_rainforest",
		"outfit_set": "hawaii",
		"player_outfit": "hawaii",
		"world_size": Vector2(4800.0, 900.0),
		"movement_area": Rect2(80.0, 108.0, 4640.0, 684.0),
		"level_scenes": [
			"res://levels/hawaii_forest_0.tscn",
		],
		"allowed_floors": [0],
		"start_floor": 0,
		"density_multiplier": 1.38,
		"starting_coins": 4,
		"type_weights": {
			"regular": 0.34,
			"kid": 0.26,
			"influencer": 0.22,
			"elderly": 0.18,
		},
		"custom_exhibits": [],
	},
]

const GALLERY_ENTRIES := [
	# --- Paris · Musée du Louvre (10) ---
	{
		"id": "CODE OF HAMMURABI",
		"kind": "artwork",
		"museum": "louvre",
		"title": "Code of Hammurabi",
		"attribution": "Babylonian Workshop  ·  c. 1750 BC",
		"location": "Paris  ·  Louvre Sully 227",
		"texture_path": "res://assets/artworks/code_of_hammurabi.jpg",
		"is_prop": false,
		"note": "Carved into a towering black basalt stele, 282 laws lie inscribed in cuneiform beneath King Hammurabi. Fortunately, none of the 282 clauses mandate posing for tourist snapshots.",
		"hint": "Visit Sully 227 on Level 0 of the Louvre (Paris).",
	},
	{
		"id": "THE SEATED SCRIBE",
		"kind": "artwork",
		"museum": "louvre",
		"title": "The Seated Scribe",
		"attribution": "Old Kingdom, Saqqara  ·  c. 2600–2350 BC",
		"location": "Paris  ·  Louvre Sully 321",
		"texture_path": "res://assets/artworks/seated_scribe.jpg",
		"is_prop": false,
		"note": "Painted limestone with inlaid rock-crystal eyes that still seem alert after four millennia, quietly observing gallery traffic without raising a lens.",
		"hint": "Visit Sully 321 in the lower-west corner of the Louvre (Paris).",
	},
	{
		"id": "DYING SLAVE",
		"kind": "artwork",
		"museum": "louvre",
		"title": "Dying Slave",
		"attribution": "Michelangelo Buonarroti  ·  c. 1513–1516",
		"location": "Paris  ·  Louvre Denon 403",
		"texture_path": "res://assets/artworks/dying_slave.jpg",
		"is_prop": false,
		"note": "Hewn from Carrara marble for the tomb of Pope Julius II, capturing a languid pause between waking tension and surrender.",
		"hint": "Visit Denon 403 in the north-central hall of the Louvre (Paris).",
	},
	{
		"id": "VENUS DE MILO",
		"kind": "artwork",
		"museum": "louvre",
		"title": "Venus de Milo",
		"attribution": "Alexandros of Antioch  ·  c. 130–100 BC",
		"location": "Paris  ·  Louvre Sully 345",
		"texture_path": "res://assets/artworks/venus_de_milo.jpg",
		"is_prop": false,
		"note": "Discovered on the Aegean island of Melos in 1820, her spiral Hellenistic drapery draws one of the densest rings of cameras on the ground floor.",
		"hint": "Visit Sully 345 in the north-east parquet wing of the Louvre (Paris).",
	},
	{
		"id": "GREAT SPHINX OF TANIS",
		"kind": "artwork",
		"museum": "louvre",
		"title": "Great Sphinx of Tanis",
		"attribution": "Egyptian, Old or Middle Kingdom  ·  c. 2600 BC",
		"location": "Paris  ·  Louvre Sully 345",
		"texture_path": "res://assets/artworks/great_sphinx_of_tanis.jpg",
		"is_prop": false,
		"note": "One of the largest sphinxes outside Egypt, sculpted in luminous pink granite and inscribed by pharaohs across centuries.",
		"hint": "Visit the south-east corner of Level 0 in the Louvre (Paris).",
	},
	{
		"id": "MONA LISA",
		"kind": "artwork",
		"museum": "louvre",
		"title": "Mona Lisa",
		"attribution": "Leonardo da Vinci  ·  c. 1503–1519",
		"location": "Paris  ·  Louvre Denon 711",
		"texture_path": "res://assets/artworks/mona_lisa.jpg",
		"is_prop": false,
		"note": "Delicate sfumato glazes on Lombardy poplar lend Lisa Gherardini her elusive half-smile—ringed by the museum’s fiercest thicket of lenses.",
		"hint": "Climb to Level 1 in the Louvre (Paris) and visit Denon 711.",
	},
	{
		"id": "LIBERTY LEADING THE PEOPLE",
		"kind": "artwork",
		"museum": "louvre",
		"title": "Liberty Leading the People",
		"attribution": "Eugène Delacroix  ·  1830",
		"location": "Paris  ·  Louvre Denon 700",
		"texture_path": "res://assets/artworks/liberty_leading_the_people.jpg",
		"is_prop": false,
		"note": "Painted after the July Revolution of 1830, its pyramidal surge of smoke and tricolour commands the south end of the French Romantic rooms.",
		"hint": "Climb to Level 1 in the Louvre (Paris) and visit Denon 700.",
	},
	{
		"id": "WINGED VICTORY",
		"kind": "artwork",
		"museum": "louvre",
		"title": "Winged Victory of Samothrace",
		"attribution": "Hellenistic Greek  ·  c. 190 BC",
		"location": "Paris  ·  Louvre Denon 703",
		"texture_path": "res://assets/artworks/winged_victory.jpg",
		"is_prop": false,
		"note": "Alighting on the stone prow of a warship against sea wind, Nike’s wet-drapery folds crown the upper Daru hall.",
		"hint": "Climb to Level 1 in the Louvre (Paris) and visit Denon 703.",
	},
	{
		"id": "CORONATION OF NAPOLEON",
		"kind": "artwork",
		"museum": "louvre",
		"title": "The Coronation of Napoleon",
		"attribution": "Jacques-Louis David  ·  1807",
		"location": "Paris  ·  Louvre Denon 702",
		"texture_path": "res://assets/artworks/coronation_of_napoleon.jpg",
		"is_prop": false,
		"note": "Nearly ten metres wide in life, David’s ceremonial canvas stages over two hundred attendants inside Notre-Dame.",
		"hint": "Climb to Level 1 in the Louvre (Paris) and visit Denon 702.",
	},
	{
		"id": "RAFT OF THE MEDUSA",
		"kind": "artwork",
		"museum": "louvre",
		"title": "The Raft of the Medusa",
		"attribution": "Théodore Géricault  ·  1818–1819",
		"location": "Paris  ·  Louvre Denon 700B",
		"texture_path": "res://assets/artworks/raft_of_the_medusa.jpg",
		"is_prop": false,
		"note": "Completed when Géricault was twenty-seven, its dramatic diagonal rises toward a distant rescue sail on the horizon.",
		"hint": "Climb to Level 1 in the Louvre (Paris) and visit Denon 700B.",
	},

	# --- Los Angeles · Modern Art Museum (6) ---
	{
		"id": "SUNSET COLOR FIELD",
		"kind": "artwork",
		"museum": "la_modern",
		"title": "Sunset Color Field",
		"attribution": "California Color School  ·  1968",
		"location": "Los Angeles  ·  West Pavilion 01",
		"texture_path": "res://assets/artworks/world/la_color_field.png",
		"is_prop": false,
		"note": "Luminous stacked washes of Pacific persimmon, saffron ochre, and twilight slate breathe softly across unprimed raw canvas.",
		"hint": "Stand inside the floor-tape zone in West Pavilion 01 (Los Angeles).",
	},
	{
		"id": "PACIFIC SWIMMING POOL",
		"kind": "artwork",
		"museum": "la_modern",
		"title": "Pacific Swimming Pool",
		"attribution": "SoCal Pop Modernism  ·  1971",
		"location": "Los Angeles  ·  Courtyard 02",
		"texture_path": "res://assets/artworks/world/la_pacific_pool.png",
		"is_prop": false,
		"note": "Crisp midday California sunlight fractures into turquoise pool caustics beneath a stark white diving board and palm shadow.",
		"hint": "Visit Courtyard Gallery 02 in the LA Modern Art Museum.",
	},
	{
		"id": "PRIMARY GRID NO. 7",
		"kind": "artwork",
		"museum": "la_modern",
		"title": "Primary Grid No. 7",
		"attribution": "Neo-Plasticist Collection  ·  1936",
		"location": "Los Angeles  ·  North Skylight 03",
		"texture_path": "res://assets/artworks/world/la_primary_grid.png",
		"is_prop": false,
		"note": "Asymmetric black architectural bars lock primary red, cobalt, and cadmium yellow into dynamic equilibrium—a favourite backdrop for LA outfit photos.",
		"hint": "Visit North Skylight 03 in the LA Modern Art Museum.",
	},
	{
		"id": "INFINITY MIRROR LANTERNS",
		"kind": "artwork",
		"museum": "la_modern",
		"title": "Infinity Mirror Lanterns",
		"attribution": "Contemporary Light Installation  ·  2013",
		"location": "Los Angeles  ·  East Oak Wing 04",
		"texture_path": "res://assets/artworks/world/la_infinity_lanterns.png",
		"is_prop": false,
		"note": "Warm amber orbs multiply infinitely across mirrored walls—drawing queues of livestreamers trying to film without catching anyone else in the reflection.",
		"hint": "Visit East Oak Wing 04 in the LA Modern Art Museum.",
	},
	{
		"id": "KINETIC RED MOBILE",
		"kind": "artwork",
		"museum": "la_modern",
		"title": "Kinetic Red Mobile",
		"attribution": "Mid-Century Kinetic Sculpture  ·  1954",
		"location": "Los Angeles  ·  Terrace 05",
		"texture_path": "res://assets/artworks/world/la_kinetic_mobile.png",
		"is_prop": false,
		"note": "Counterweighted vermilion and charcoal steel petals drift silently on gallery air currents whenever a visitor dashes past.",
		"hint": "Visit Sculpture Terrace 05 in the LA Modern Art Museum.",
	},
	{
		"id": "BALLOON HOUND (TANGERINE)",
		"kind": "artwork",
		"museum": "la_modern",
		"title": "Balloon Hound (Tangerine)",
		"attribution": "Pop Monumental Steel  ·  1999",
		"location": "Los Angeles  ·  Central Atrium 06",
		"texture_path": "res://assets/artworks/world/la_balloon_hound.png",
		"is_prop": false,
		"note": "Mirror-polished tangerine stainless steel mimicking weightless twisted party latex—easily the single riskiest selfie magnet on the West Coast.",
		"hint": "Visit Central Atrium 06 in the LA Modern Art Museum.",
	},

	# --- New York · Natural History Museum (6) ---
	{
		"id": "WILLAMETTE METEORITE",
		"kind": "artwork",
		"museum": "ny_natural_history",
		"title": "Willamette Meteorite",
		"attribution": "Iron-Nickel Planetary Core  ·  4.5 Billion Years",
		"location": "New York  ·  Planetary Hall 101",
		"texture_path": "res://assets/artworks/world/ny_meteorite.png",
		"is_prop": false,
		"note": "Fifteen tons of sculpted iron-nickel forged in the core of a shattered protoplanet and pitted by atmospheric entry.",
		"hint": "Visit Planetary Hall 101 in the NY Natural History Museum.",
	},
	{
		"id": "REDWOOD FOREST DIORAMA",
		"kind": "artwork",
		"museum": "ny_natural_history",
		"title": "Redwood Forest Diorama",
		"attribution": "Akeley Habitat Painters  ·  1952",
		"location": "New York  ·  North American 102",
		"texture_path": "res://assets/artworks/world/ny_redwood_diorama.png",
		"is_prop": false,
		"note": "Seamless curved background painting merges into foreground fern specimens, transporting Manhattan visitors into misty coastal sequoias.",
		"hint": "Visit North American Wing 102 in the NY Natural History Museum.",
	},
	{
		"id": "GREAT BLUE WHALE",
		"kind": "artwork",
		"museum": "ny_natural_history",
		"title": "Great Blue Whale",
		"attribution": "Milstein Ocean Dome  ·  94-Foot Fiberglass Cast",
		"location": "New York  ·  Ocean Dome 103",
		"texture_path": "res://assets/artworks/world/ny_blue_whale.png",
		"is_prop": false,
		"note": "Suspended mid-dive beneath a cerulean vaulted ceiling, twenty-one thousand pounds of sculpted whale hush even the rowdiest school groups—briefly.",
		"hint": "Visit Ocean Life Dome 103 in the NY Natural History Museum.",
	},
	{
		"id": "TRICERATOPS HORRIDUS",
		"kind": "artwork",
		"museum": "ny_natural_history",
		"title": "Triceratops Horridus",
		"attribution": "Late Cretaceous, Montana  ·  68 Million Years",
		"location": "New York  ·  Cretaceous 104",
		"texture_path": "res://assets/artworks/world/ny_triceratops.png",
		"is_prop": false,
		"note": "A seven-foot fossilized brow-horn and bone-shield frill recovered from the Hell Creek Formation, mounted on wrought-iron armatures.",
		"hint": "Visit Cretaceous Gallery 104 in the NY Natural History Museum.",
	},
	{
		"id": "EMPRESS AMETHYST GEODE",
		"kind": "artwork",
		"museum": "ny_natural_history",
		"title": "Empress Amethyst Geode",
		"attribution": "Basalt Cavity, Uruguay  ·  130 Million Years",
		"location": "New York  ·  Hall of Gems 105",
		"texture_path": "res://assets/artworks/world/ny_amethyst_geode.png",
		"is_prop": false,
		"note": "Countless deep-violet quartz pyramids crystallized inside an ancient volcanic gas bubble, catching every stray camera flash in the hall.",
		"hint": "Visit Hall of Gems 105 in the NY Natural History Museum.",
	},
	{
		"id": "TYRANNOSAURUS REX",
		"kind": "artwork",
		"museum": "ny_natural_history",
		"title": "Tyrannosaurus Rex",
		"attribution": "Hell Creek Formation  ·  66 Million Years",
		"location": "New York  ·  Fossil Rotunda 106",
		"texture_path": "res://assets/artworks/world/ny_trex_fossil.png",
		"is_prop": false,
		"note": "Poised low in a horizontal stalking stride across the rotunda podium—ringed constantly by excited kids in backwards caps.",
		"hint": "Visit Fossil Rotunda 106 in the NY Natural History Museum.",
	},

	# --- North Pole · Arctic Ice Cave (6) ---
	{
		"id": "ANCIENT ARCTIC SKELETON",
		"kind": "artwork",
		"museum": "north_pole",
		"title": "Ancient Arctic Skeleton",
		"attribution": "Pleistocene Permafrost Seam  ·  c. 42,000 BC",
		"location": "North Pole  ·  Skeleton Cavern",
		"texture_path": "res://assets/artworks/world/np_skeleton.png",
		"is_prop": false,
		"note": "A complete saber-toothed cave predator articulated inside translucent blue glacier ice—carefully brake your boots before sliding past the Polar Bear lenses.",
		"hint": "Glide into the south-west Skeleton Cavern in the North Pole Ice Cave.",
	},
	{
		"id": "POLAR CRATER METEORITE",
		"kind": "artwork",
		"museum": "north_pole",
		"title": "Polar Crater Meteorite",
		"attribution": "High-Latitude Chondrite Impact  ·  Sub-Zero Melt Pool",
		"location": "North Pole  ·  Crater Vault",
		"texture_path": "res://assets/artworks/world/np_meteorite.png",
		"is_prop": false,
		"note": "Pitted cosmic iron-nickel resting in a ringed fracture crater where geothermal warmth keeps a crystal ring of meltwater unfrozen.",
		"hint": "Visit the north-west Crater Vault in the North Pole Ice Cave.",
	},
	{
		"id": "PERMAFROST WOOLLY MAMMOTH",
		"kind": "artwork",
		"museum": "north_pole",
		"title": "Permafrost Woolly Mammoth",
		"attribution": "Glacial Core Monolith  ·  Mammuthus Primigenius",
		"location": "North Pole  ·  Mammoth Rotunda",
		"texture_path": "res://assets/artworks/world/np_mammoth.png",
		"is_prop": false,
		"note": "Encased chestnut fur and sweeping ivory tusks suspended inside a faceted ice monolith at the heart of the cavern, where senior Walruses love to compare tusks.",
		"hint": "Slide between the ice stalagmites in the central Mammoth Rotunda (North Pole).",
	},
	{
		"id": "FROZEN ALIEN SPECIMEN",
		"kind": "artwork",
		"museum": "north_pole",
		"title": "Frozen Alien Specimen",
		"attribution": "Unclassified Sub-Glacial Specimen  ·  Sector 90°N",
		"location": "North Pole  ·  Alien Grotto",
		"texture_path": "res://assets/artworks/world/np_alien.png",
		"is_prop": false,
		"note": "Caught mid-wave inside a bioluminescent cube of deep-core ice—easily Bigfoot’s favourite livestream backdrop in the High Arctic.",
		"hint": "Slip through the single archway into the north-east Alien Grotto (North Pole).",
	},
	{
		"id": "SCIENCE TEAM EQUIPMENT",
		"kind": "artwork",
		"museum": "north_pole",
		"title": "Science Team Equipment",
		"attribution": "Abandoned Polar Research Station  ·  1974 Expedition",
		"location": "North Pole  ·  Science Camp",
		"texture_path": "res://assets/artworks/world/np_science_rig.png",
		"is_prop": false,
		"note": "An anemometer, paper-drum seismograph, reel-to-reel magnetic tape recorder, and hand ice auger left still humming beside the exit tunnel.",
		"hint": "Visit the south-east Abandoned Science Team Camp in the North Pole Ice Cave.",
	},
	{
		"id": "SUNKEN SAUCER BEACON",
		"kind": "artwork",
		"museum": "north_pole",
		"title": "Sunken Saucer Beacon",
		"attribution": "Sub-Glacial Anomaly  ·  Amber Dome Signal",
		"location": "North Pole  ·  Sub-Glacial Trench",
		"texture_path": "res://assets/artworks/world/np_saucer_beacon.png",
		"is_prop": false,
		"note": "Tilted in packed firn beneath a fractured ice arch, its warm amber dome beacon still pulses softly while nearby Orca pods clink frosty mugs.",
		"hint": "Visit the east Sub-Glacial Trench in the North Pole Ice Cave.",
	},

	# --- Hawaii · Mānoa Rainforest Trail (6) ---
	{
		"id": "GIANT BANYAN ARCH",
		"kind": "artwork",
		"museum": "hawaii_rainforest",
		"title": "Giant Banyan Arch",
		"attribution": "Ficus macrophylla  ·  Aerial Root Cathedral",
		"location": "Hawaii  ·  Banyan Trailhead",
		"texture_path": "res://assets/artworks/world/hw_banyan_arch.png",
		"is_prop": false,
		"note": "Centuries-old aerial banyan roots braid overhead into a living wooden archway at the Mānoa trailhead—a natural hideout from early-morning Aloha-shirt photographers.",
		"hint": "Visit the north Banyan Alcove near the start of the Hawaii Rainforest Trail.",
	},
	{
		"id": "BAMBOO CATHEDRAL",
		"kind": "artwork",
		"museum": "hawaii_rainforest",
		"title": "Bamboo Cathedral",
		"attribution": "Schizostachyum glaucifolium  ·  Polynesian Grove",
		"location": "Hawaii  ·  Emerald Stalk Tunnel",
		"texture_path": "res://assets/artworks/world/hw_bamboo_cathedral.png",
		"is_prop": false,
		"note": "Towering emerald stalks clatter softly in the trade winds, filtering tropical sunbeams onto the narrow dirt corridor where downhill trail runners love to sprint.",
		"hint": "Hike into the Bamboo Tunnel in Zone 2 of the Hawaii Rainforest Trail.",
	},
	{
		"id": "MOSSY PETROGLYPHS",
		"kind": "artwork",
		"museum": "hawaii_rainforest",
		"title": "Mossy Petroglyphs",
		"attribution": "Ancient Hawaiian Kiʻi Pōhaku  ·  Volcanic Basalt",
		"location": "Hawaii  ·  Basalt Clearing",
		"texture_path": "res://assets/artworks/world/hw_mossy_petroglyphs.png",
		"is_prop": false,
		"note": "Weathered honu sea-turtle and voyager petroglyphs pecked into mossy lava stone beside a carved tiki guardian, tucked just south of the Coconut Water and Shave Ice huts.",
		"hint": "Check the south Basalt Clearing before the Rope Bridge on the Hawaii Rainforest Trail.",
	},
	{
		"id": "ORCHID & PARROT GROVE",
		"kind": "artwork",
		"museum": "hawaii_rainforest",
		"title": "Orchid & Parrot Grove",
		"attribution": "Tropical Canopy Flora & Avifauna  ·  Oʻahu",
		"location": "Hawaii  ·  Canopy Boardwalk",
		"texture_path": "res://assets/artworks/world/hw_orchid_grove.png",
		"is_prop": false,
		"note": "Wild orchids, birds-of-paradise blooms, and bright plumage perched above the elevated koa-wood boardwalk—often crowded with ranger-led sun-hat hiking groups.",
		"hint": "Take the upper Canopy Wooden Boardwalk past the Rope Bridge in Hawaii.",
	},
	{
		"id": "ROPE BRIDGE RAVINE",
		"kind": "artwork",
		"museum": "hawaii_rainforest",
		"title": "Rope Bridge Ravine",
		"attribution": "Single-File Suspension Crossing  ·  Mānoa Gorge",
		"location": "Hawaii  ·  Suspension Gorge",
		"texture_path": "res://assets/artworks/world/hw_rope_bridge.png",
		"is_prop": false,
		"note": "Swinging wooden planks and braided hemp cables span a misty waterfall gorge with zero side cover—one mistimed dash past a selfie gimbal can splash you into the stream.",
		"hint": "Cross the single-file Rope Suspension Bridge in the middle of the Hawaii Rainforest Trail.",
	},
	{
		"id": "MANOA TWIN FALLS",
		"kind": "artwork",
		"museum": "hawaii_rainforest",
		"title": "Mānoa Twin Falls",
		"attribution": "150-ft Volcanic Cascade  ·  Koʻolau Summit",
		"location": "Hawaii  ·  Summit Lagoon",
		"texture_path": "res://assets/artworks/world/hw_manoa_falls.png",
		"is_prop": false,
		"note": "Twin white ribbons plunge down fern-draped basalt cliffs into an emerald plunge lagoon at the end of the trail—every hiker’s dream backdrop, and the ultimate camera gauntlet.",
		"hint": "Reach the Summit Lagoon at the far east end of the Hawaii Rainforest Trail.",
	},

	# --- Museum Visitor Spots (5) ---
	{
		"id": "SPOT_REGISTRATION_DESK",
		"kind": "spot",
		"museum": "spot",
		"title": "Reception & Brochure Desk",
		"attribution": "Museum Visitor Spot  ·  Walnut Counter",
		"location": "Entrance Hall  ·  Reception",
		"texture_path": "res://assets/scene/props/registration_desk.png",
		"is_prop": true,
		"note": "Polished reception counter stocked with trifold floor plans. Picking up a brochure unlocks your live architectural minimap—and gives a shy visitor something handy to hide behind.",
		"hint": "Walk up to the walnut Reception Desk near a museum entrance.",
	},
	{
		"id": "SPOT_INFO_KIOSK",
		"kind": "spot",
		"museum": "spot",
		"title": "Gallery Information Kiosk",
		"attribution": "Museum Visitor Spot  ·  Wayfinding Pedestal",
		"location": "Central Hall  ·  Wayfinding",
		"texture_path": "res://assets/scene/props/info_kiosk.png",
		"is_prop": true,
		"note": "Wayfinding pedestal in the central gallery concourse. Provides floor orientation maps and doubles as reliable waist-high cover against stray lenses.",
		"hint": "Approach the 'i' Information Kiosk in the central hall.",
	},
	{
		"id": "SPOT_WATER_CART",
		"kind": "spot",
		"museum": "spot",
		"title": "Refreshment Water Cart",
		"attribution": "Museum Visitor Spot  ·  Chilled Mineral Water",
		"location": "Gallery  ·  Promenade",
		"texture_path": "res://assets/scene/props/water_cart.png",
		"is_prop": true,
		"note": "A striped slate-teal cart serving chilled bottles from an ice tub. A brief pause here replenishes dash energy after sprinting around overzealous photographers.",
		"hint": "Purchase a bottle of water (1 coin) at a gallery Water Cart.",
	},
	{
		"id": "SPOT_ICE_CREAM_CART",
		"kind": "spot",
		"museum": "spot",
		"title": "Gallery Gelato Cart",
		"attribution": "Museum Visitor Spot  ·  Artisanal Sorbet & Cream",
		"location": "Concourse  ·  Refreshments",
		"texture_path": "res://assets/scene/props/ice_cream_cart.png",
		"is_prop": true,
		"note": "Under a dusty-rose striped awning, brass lids keep pistachio and raspberry scoops cold—the fastest remedy anywhere for camera-flash fatigue.",
		"hint": "Purchase an ice cream (1 coin) at a museum Gelato Cart.",
	},
	{
		"id": "SPOT_GRAND_STAIRCASE",
		"kind": "spot",
		"museum": "spot",
		"title": "Grand Marble Staircase",
		"attribution": "Museum Architectural Spot  ·  Limestone Balustrade",
		"location": "Paris  ·  Louvre Daru Landing",
		"texture_path": "res://assets/scene/props/stairs_up.png",
		"is_prop": true,
		"note": "Broad French limestone treads and classical balusters linking the Louvre’s ground-floor sculpture courts with its upper painting galleries.",
		"hint": "Climb the Grand Marble Staircase in the Louvre (Paris).",
	},
]

static var _stage_by_id: Dictionary = {}
static var _entry_by_id: Dictionary = {}
static var _entries_by_filter: Dictionary = {}
static var _cached_progress: Dictionary = {}
static var _cached_progress_path := ""

static func _ensure_indexes() -> void:
	if not _stage_by_id.is_empty():
		return
	for stage in STAGES:
		_stage_by_id[stage.id] = stage
	for entry in GALLERY_ENTRIES:
		_entry_by_id[entry.id] = entry

static func _active_save_path() -> String:
	return save_path_override if save_path_override != "" else DEFAULT_SAVE_PATH

static func stage_count() -> int:
	return STAGES.size()

static func get_stage(stage_id: String) -> Dictionary:
	_ensure_indexes()
	return _stage_by_id.get(stage_id, {})

static func get_stage_by_index(index: int) -> Dictionary:
	if index < 0 or index >= STAGES.size():
		return {}
	return STAGES[index]

static func next_stage_id(stage_id: String) -> String:
	var current := get_stage(stage_id)
	if current.is_empty():
		return ""
	var next_idx := int(current.index) + 1
	if next_idx >= STAGES.size():
		return ""
	return String(STAGES[next_idx].id)

static func default_progress() -> Dictionary:
	return {
		"unlocked_index": STAGES.size() - 1,
		"records": {},
		"discovered": {},
	}

static func _load_progress_cached() -> Dictionary:
	var path := _active_save_path()
	if not FileAccess.file_exists(path):
		_cached_progress_path = path
		_cached_progress = default_progress()
		return _cached_progress
	if _cached_progress_path == path and not _cached_progress.is_empty():
		return _cached_progress
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_cached_progress_path = ""
		_cached_progress = {}
		return default_progress()
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		_cached_progress_path = ""
		_cached_progress = {}
		return default_progress()
	var data: Dictionary = parsed
	_cached_progress_path = path
	_cached_progress = {
		"unlocked_index": STAGES.size() - 1,
		"records": (data.get("records", {}) as Dictionary).duplicate(true) if data.get("records") is Dictionary else {},
		"discovered": (data.get("discovered", {}) as Dictionary).duplicate(true) if data.get("discovered") is Dictionary else {},
	}
	return _cached_progress

static func load_progress() -> Dictionary:
	return _load_progress_cached().duplicate(true)

static func save_progress(progress: Dictionary) -> void:
	var path := _active_save_path()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(progress, "\t"))
	_cached_progress_path = path
	_cached_progress = progress.duplicate(true)

static func reset_progress() -> void:
	save_progress(default_progress())

static func is_stage_unlocked(index: int, _progress: Dictionary = {}) -> bool:
	return index >= 0 and index < STAGES.size()

static func record_stage_completion(stage_id: String, art_visited: int, art_total: int, exposures: int) -> bool:
	var stage := get_stage(stage_id)
	if stage.is_empty():
		return false
	var progress := load_progress()
	var previous_unlocked := int(progress.get("unlocked_index", 0))
	var target_unlock := mini(int(stage.index) + 1, STAGES.size() - 1)
	progress["unlocked_index"] = maxi(previous_unlocked, target_unlock)

	var records: Dictionary = progress.get("records", {})
	var existing: Dictionary = records.get(stage_id, {}) if records.get(stage_id) is Dictionary else {}
	var best_art := maxi(int(existing.get("best_art", 0)), art_visited)
	var min_exposures := exposures
	if existing.has("min_exposures"):
		min_exposures = mini(int(existing.get("min_exposures", exposures)), exposures)
	records[stage_id] = {
		"completed": true,
		"best_art": best_art,
		"art_total": art_total,
		"min_exposures": min_exposures,
	}
	progress["records"] = records
	save_progress(progress)
	return int(progress["unlocked_index"]) > previous_unlocked

static func _matches_filter(entry: Dictionary, filter_key: String) -> bool:
	if filter_key == "all":
		return true
	if filter_key == "artwork" or filter_key == "spot":
		return entry.kind == filter_key
	return entry.get("museum", "") == filter_key

static func gallery_entries(filter_key := "all") -> Array[Dictionary]:
	if not _entries_by_filter.has(filter_key):
		var filtered: Array[Dictionary] = []
		for entry in GALLERY_ENTRIES:
			if _matches_filter(entry, filter_key):
				filtered.append(entry)
		_entries_by_filter[filter_key] = filtered
	var cached: Array[Dictionary] = _entries_by_filter[filter_key]
	return cached

static func get_gallery_entry(entry_id: String) -> Dictionary:
	_ensure_indexes()
	return _entry_by_id.get(entry_id, {})

static func record_discovery(entry_id: String) -> bool:
	if get_gallery_entry(entry_id).is_empty():
		return false
	var cached := _load_progress_cached()
	var cached_discovered: Dictionary = cached.get("discovered", {})
	if bool(cached_discovered.get(entry_id, false)):
		return false
	var progress := cached.duplicate(true)
	var discovered: Dictionary = progress.get("discovered", {})
	discovered[entry_id] = true
	progress["discovered"] = discovered
	save_progress(progress)
	return true

static func is_discovered(entry_id: String, progress: Dictionary = {}) -> bool:
	var data := _load_progress_cached() if progress.is_empty() else progress
	var discovered: Dictionary = data.get("discovered", {})
	return bool(discovered.get(entry_id, false))

static func discovered_count(filter_key := "all", progress: Dictionary = {}) -> int:
	var data := _load_progress_cached() if progress.is_empty() else progress
	var discovered: Dictionary = data.get("discovered", {})
	var count := 0
	for entry in gallery_entries(filter_key):
		if bool(discovered.get(String(entry.id), false)):
			count += 1
	return count
