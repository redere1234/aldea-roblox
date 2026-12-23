-- VfxKit: the pieces a library effect is made of (emitters, beams, mesh shapes, lights, tweens) and the one way an
-- effect plays (Kit.play). An effect is a ModuleScript returning
--   { name = string, kind = "burst" | "ability" | "loop", seconds = number, camera = "wide" | "close" | "top"?,
--     caster = boolean?, travels = boolean?, play = function(ctx) }
-- One that travels (travels = true) flies from ctx.from to ctx.to once per play, falling back to caster/targets/cf
-- without them, and is three parts (its start flash, its flight, its hit): it draws only those ctx.plays(part) allows.
-- Textures and meshes are named, never ids: Kit.tex / Kit.mesh resolve a name through Kit.ASSETS (a game's uploaded
-- ids) or, on the VFX stage only, under Kit.BASE (the stage Studio's local rbxasset folder).
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Kit = {}

Kit.BASE = nil :: string?
Kit.ASSETS = {
	["centre/bolt"] = "0,0,-0.09072",
	["centre/cone"] = "0,0.5,0",
	["centre/crescent"] = "0,0,-0.20659",
	["centre/disc"] = "0,0,0",
	["centre/hoop"] = "0,0,0",
	["centre/ring"] = "0,0,0",
	["centre/rock"] = "0.01656,0.00223,0.04705",
	["centre/shard"] = "-0.00209,0,0.01443",
	["centre/sphere"] = "0,0,0",
	["centre/spike"] = "0.01225,0.5,0.00379",
	["centre/spikes"] = "-0.00352,0.5,0.04465",
	["centre/tendril"] = "0.01891,0.16332,-0.50037",
	["centre/tornado"] = "0.00673,0.5,-0.04617",
	["centre/vortex"] = "0,-0.06,0",
	["centre/wave"] = "0,0.1,0",
	["mesh/bolt"] = "rbxassetid://103125215496320",
	["mesh/cone"] = "rbxassetid://93232050408716",
	["mesh/crescent"] = "rbxassetid://95420200682206",
	["mesh/disc"] = "rbxassetid://123913929122730",
	["mesh/hoop"] = "rbxassetid://100857386845732",
	["mesh/ring"] = "rbxassetid://128753280819805",
	["mesh/rock"] = "rbxassetid://107492444353086",
	["mesh/shard"] = "rbxassetid://93612844628817",
	["mesh/sphere"] = "rbxassetid://106632788413134",
	["mesh/spike"] = "rbxassetid://84287772388234",
	["mesh/spikes"] = "rbxassetid://103501349122565",
	["mesh/tendril"] = "rbxassetid://95317161754534",
	["mesh/tornado"] = "rbxassetid://109857168861984",
	["mesh/vortex"] = "rbxassetid://99269823872190",
	["mesh/wave"] = "rbxassetid://92117484685735",
	["tex/band"] = "rbxassetid://113829678376191",
	["tex/beam"] = "rbxassetid://79652214879635",
	["tex/billowing-grey-cloud-77743f"] = "rbxassetid://139538083900722",
	["tex/billowing-grey-smoke-cloud-267140"] = "rbxassetid://134500303324157",
	["tex/bird-glyph-asterisk-45fb9a"] = "rbxassetid://100127153073605",
	["tex/black-ground-crack-1de99f"] = "rbxassetid://74577638993933",
	["tex/black-scorch-splatter-d22e4e"] = "rbxassetid://139194795824280",
	["tex/blobby-splash-flipbook-ab26bd"] = "rbxassetid://87828267659045",
	["tex/blue-ice-shard-cluster-9e309f"] = "rbxassetid://119090413030980",
	["tex/blue-lightning-crackle-flipbook-ede795"] = "rbxassetid://91590790330233",
	["tex/blue-liquid-drips-b2edc7"] = "rbxassetid://107961351071421",
	["tex/blurred-skull-silhouette-b918d1"] = "rbxassetid://124218078426835",
	["tex/blurry-grey-fog-patch-cee813"] = "rbxassetid://88592737899101",
	["tex/bolt"] = "rbxassetid://111519433613635",
	["tex/branching-crack-web-48ca3b"] = "rbxassetid://104861274569889",
	["tex/branching-ground-cracks-d76faf"] = "rbxassetid://78396691446190",
	["tex/branching-lightning-arc-bb4a37"] = "rbxassetid://94574075254101",
	["tex/branching-lightning-bolt-cea965"] = "rbxassetid://138131026723202",
	["tex/branching-lightning-cloud-45b5b2"] = "rbxassetid://99306805566740",
	["tex/branching-snowflake-crystal-c671a1"] = "rbxassetid://91172800918878",
	["tex/bright-runic-magic-circle-fe973c"] = "rbxassetid://82097906848912",
	["tex/bright-swirl-orb-82867d"] = "rbxassetid://134510088741061",
	["tex/broken-white-arc-ring-5a7c39"] = "rbxassetid://85346701159100",
	["tex/brown-dust-puff-flipbook-3cf858"] = "rbxassetid://139765723752175",
	["tex/bubble-cluster-pop-80ceb6"] = "rbxassetid://123057573813763",
	["tex/bubble-pop-flipbook-16af60"] = "rbxassetid://101488475664090",
	["tex/bubble-ring-flipbook-1ff380"] = "rbxassetid://87428343918466",
	["tex/c-crackglow"] = "rbxassetid://86379388526703",
	["tex/cherry-blossom-petal-5c8b31"] = "rbxassetid://98624397781293",
	["tex/colorful-firework-burst-flipbook-89eb04"] = "rbxassetid://73994142525703",
	["tex/concentric-ripple-rings-cfad55"] = "rbxassetid://98994569699650",
	["tex/crack"] = "rbxassetid://139980756451450",
	["tex/cracked-glow-sphere-4a197a"] = "rbxassetid://124489876025936",
	["tex/cracked-ground-debris-impact-3f6431"] = "rbxassetid://90239335158765",
	["tex/cracked-ground-veins-d1ab87"] = "rbxassetid://107803656058938",
	["tex/cracked-shard-burst-7343ea"] = "rbxassetid://136524626813262",
	["tex/crackling-arc-flipbook-4dc0de"] = "rbxassetid://90226213649048",
	["tex/crackling-plasma-orb-flipbook-ca49f8"] = "rbxassetid://76074281675185",
	["tex/curling-smoke-flipbook-aa85a0"] = "rbxassetid://132168538400534",
	["tex/curved-swoosh-streaks-19e0b7"] = "rbxassetid://77145043264007",
	["tex/dark-ember-smoke-burst-edd2d6"] = "rbxassetid://118983413737498",
	["tex/dark-red-blood-splatter-4e521f"] = "rbxassetid://95378531886737",
	["tex/dark-scorch-crater-42c09b"] = "rbxassetid://104690405676013",
	["tex/dark-smoke-burst-37252c"] = "rbxassetid://108044961382770",
	["tex/dark-smoke-dissipate-643c2c"] = "rbxassetid://82697939165178",
	["tex/dashed-white-ring-e1c9d2"] = "rbxassetid://131283242215065",
	["tex/dirt"] = "rbxassetid://99999782313396",
	["tex/dots"] = "rbxassetid://120441802815728",
	["tex/dotted-ring-particles-5b8daf"] = "rbxassetid://95978507353785",
	["tex/dripping-goo-shapes-1659ac"] = "rbxassetid://112190796531508",
	["tex/edgefade"] = "rbxassetid://120495988831601",
	["tex/electric-crackle-flipbook-0d2649"] = "rbxassetid://97826868432417",
	["tex/faceted-crystal-gem-caad6c"] = "rbxassetid://126654392488505",
	["tex/faceted-gem-sparkle-357e7f"] = "rbxassetid://108976190632811",
	["tex/fading-orb-ring-flipbook-3cd8e1"] = "rbxassetid://121324074177911",
	["tex/fading-spike-flash-3cc2cb"] = "rbxassetid://116269041657876",
	["tex/faint-glass-sphere-2b9a2a"] = "rbxassetid://109264096183286",
	["tex/faint-grey-mist-cloud-b6f3f1"] = "rbxassetid://126947487522594",
	["tex/faint-smoke-puff-flipbook-ba8a32"] = "rbxassetid://99259072448251",
	["tex/falling-rock-debris-flipbook-4e2b3b"] = "rbxassetid://116369459988216",
	["tex/feather-flutter-flipbook-d7b798"] = "rbxassetid://94259322561953",
	["tex/fire-burst-flipbook-57451b"] = "rbxassetid://122648243851789",
	["tex/fire-explosion-burst-flipbook-8ff80a"] = "rbxassetid://122005572761255",
	["tex/flame"] = "rbxassetid://101916201564950",
	["tex/flash"] = "rbxassetid://98743209339978",
	["tex/flashbook"] = "rbxassetid://86246327632059",
	["tex/flying-rock-shard-flipbook-d0f727"] = "rbxassetid://84393253642584",
	["tex/four-point-flare-burst-4141df"] = "rbxassetid://110315312348986",
	["tex/four-point-glint-star-fe3610"] = "rbxassetid://85470534100886",
	["tex/four-point-light-flare-de8dc0"] = "rbxassetid://130613193778709",
	["tex/fuzzy-ring-dissolve-b4a917"] = "rbxassetid://109109834322277",
	["tex/fuzzy-triple-arch-fog-c8e2a8"] = "rbxassetid://132573008630124",
	["tex/glint"] = "rbxassetid://135337580907754",
	["tex/glossy-bubble-sphere-5165eb"] = "rbxassetid://97829506729861",
	["tex/glossy-bubble-sphere-f0fa89"] = "rbxassetid://132327360718497",
	["tex/glossy-glass-bubble-e0c804"] = "rbxassetid://132182308561949",
	["tex/glossy-sphere-bubble-6a50ad"] = "rbxassetid://137833273836257",
	["tex/glow"] = "rbxassetid://108075399061695",
	["tex/glowing-core-orb-c3cc2d"] = "rbxassetid://127564647379703",
	["tex/glowing-lava-cracks-82c502"] = "rbxassetid://75528465949986",
	["tex/glowing-orb-flare-69f702"] = "rbxassetid://87427097679499",
	["tex/glowing-pentagram-circle-100a82"] = "rbxassetid://118855228465371",
	["tex/glowing-ring-expand-flipbook-9335dd"] = "rbxassetid://114240050694322",
	["tex/glowing-ring-shockwave-c12db2"] = "rbxassetid://103798426901734",
	["tex/glowing-snowflake-da8788"] = "rbxassetid://70552921974985",
	["tex/golden-sparkle-burst-flipbook-3f8cbe"] = "rbxassetid://106190962811957",
	["tex/gradient"] = "rbxassetid://138094446257518",
	["tex/green-slime-splat-flipbook-20608c"] = "rbxassetid://92175617371393",
	["tex/grey-debris-burst-0f8b29"] = "rbxassetid://87197568058135",
	["tex/grey-ghost-silhouette-c3b271"] = "rbxassetid://131960564762514",
	["tex/grey-leaf-flipbook-c29826"] = "rbxassetid://124655940127701",
	["tex/grey-puff-smoke-cloud-4f96c3"] = "rbxassetid://112627936711284",
	["tex/grey-rise-wisp-flipbook-4d677f"] = "rbxassetid://119918937889340",
	["tex/grey-smoke-cloud-74670b"] = "rbxassetid://110119231418139",
	["tex/grey-smoke-puff-1054c5"] = "rbxassetid://124220146762662",
	["tex/grey-smoke-puff-dissipate-32d369"] = "rbxassetid://106229359486155",
	["tex/grey-sphere-shield-064639"] = "rbxassetid://72699873044554",
	["tex/hex-grid-pulse-flipbook-42e09d"] = "rbxassetid://121094483283775",
	["tex/hex-sphere-wireframe-210ca0"] = "rbxassetid://111217824987236",
	["tex/hitbook"] = "rbxassetid://107405118220332",
	["tex/horizontal-glow-bar-7fee82"] = "rbxassetid://109208921770785",
	["tex/horizontal-jagged-crack-3d6016"] = "rbxassetid://130203602267468",
	["tex/horizontal-lens-flare-7453e0"] = "rbxassetid://128772481708185",
	["tex/horizontal-speed-streak-b47ef7"] = "rbxassetid://135632583254610",
	["tex/horizontal-streak-trails-b7ca3a"] = "rbxassetid://91764288180328",
	["tex/icy-star-burst-e26e5c"] = "rbxassetid://138117444868092",
	["tex/impactbook"] = "rbxassetid://127193131506032",
	["tex/jagged-debris-burst-flipbook-b0a0cb"] = "rbxassetid://125685284905670",
	["tex/molten-lava-rock-texture-3d5aac"] = "rbxassetid://93740706558113",
	["tex/muzzle"] = "rbxassetid://99266098481638",
	["tex/muzzlejet"] = "rbxassetid://109482239616072",
	["tex/orange-cartoon-star-7979d6"] = "rbxassetid://112831119955432",
	["tex/orange-ember-grid-flipbook-1b52a0"] = "rbxassetid://76159485435847",
	["tex/orange-fire-explosion-a632af"] = "rbxassetid://77297573177903",
	["tex/orange-fire-flame-flipbook-c497b9"] = "rbxassetid://130926658210853",
	["tex/orange-fire-flicker-35a471"] = "rbxassetid://87252574438451",
	["tex/orange-fire-flicker-flipbook-20507f"] = "rbxassetid://115016470824600",
	["tex/orange-fire-flicker-flipbook-5a6b92"] = "rbxassetid://85852821642991",
	["tex/orange-flame-flipbook-f14c6a"] = "rbxassetid://71249870159163",
	["tex/orange-flame-streak-395488"] = "rbxassetid://82525430047998",
	["tex/orange-spark-burst-flipbook-15f424"] = "rbxassetid://97068263595265",
	["tex/ornate-magic-circle-sigil-98c075"] = "rbxassetid://121809271845172",
	["tex/pale-blue-ice-shards-9691e8"] = "rbxassetid://70645379918849",
	["tex/pale-blue-jagged-splash-31765b"] = "rbxassetid://80424924568057",
	["tex/pink-petal-shape-fb17fd"] = "rbxassetid://98423664799546",
	["tex/pixel-dissolve-flipbook-7cdb31"] = "rbxassetid://92702175221464",
	["tex/polarcore"] = "rbxassetid://140000045648959",
	["tex/polarglow"] = "rbxassetid://104254041799145",
	["tex/polarhalo"] = "rbxassetid://136066159325908",
	["tex/polarnoise2"] = "rbxassetid://98454431863023",
	["tex/polarrays"] = "rbxassetid://92446205406695",
	["tex/polarrings"] = "rbxassetid://99205213510895",
	["tex/polarswirl"] = "rbxassetid://124708148573215",
	["tex/poof-dissipating-smoke-00e5aa"] = "rbxassetid://99105806122452",
	["tex/puff"] = "rbxassetid://82964817191589",
	["tex/puff-dissipate-flipbook-2220a3"] = "rbxassetid://115248377715097",
	["tex/puff-smoke-flipbook-ef4e19"] = "rbxassetid://89788046812589",
	["tex/purple-lightning-flipbook-9e8e4d"] = "rbxassetid://74520004392255",
	["tex/radial-crack-burst-8d7c79"] = "rbxassetid://120579771464452",
	["tex/radial-crack-impact-burst-a91269"] = "rbxassetid://101498311342931",
	["tex/radial-glow-burst-flare-bd3f0d"] = "rbxassetid://95001072973309",
	["tex/radial-light-rays-e0f0d3"] = "rbxassetid://116563191530819",
	["tex/radial-line-burst-833142"] = "rbxassetid://103035607061050",
	["tex/radial-streak-ring-433d6f"] = "rbxassetid://114868690572407",
	["tex/radiating-lightning-arcs-5d3e4c"] = "rbxassetid://81721780484724",
	["tex/ragged-vortex-ring-aedbe5"] = "rbxassetid://83211910438887",
	["tex/rays"] = "rbxassetid://82383712925028",
	["tex/realistic-cloud-puff-dd1f75"] = "rbxassetid://113690760095417",
	["tex/red-spark-flipbook-651431"] = "rbxassetid://79900767348996",
	["tex/red-splatter-blob-7b3d1d"] = "rbxassetid://110006248238425",
	["tex/rimnoise"] = "rbxassetid://71051236424503",
	["tex/ring"] = "rbxassetid://120827118233785",
	["tex/rock-debris-flipbook-9df7e8"] = "rbxassetid://94972471865717",
	["tex/rough-white-ring-burst-a85ebf"] = "rbxassetid://111619382491954",
	["tex/rune-ring-magic-circle-60a6d9"] = "rbxassetid://90559095805074",
	["tex/runic-glow-ring-406ae9"] = "rbxassetid://112578285052809",
	["tex/s-curve-wind-streak-1e6144"] = "rbxassetid://108192922143178",
	["tex/scorch"] = "rbxassetid://107675257711945",
	["tex/scorched-ragged-burst-c02ec2"] = "rbxassetid://111538889349472",
	["tex/segmented-target-reticle-9fb24f"] = "rbxassetid://104237214901551",
	["tex/shard"] = "rbxassetid://97816756247155",
	["tex/shattering-shard-flipbook-c9012a"] = "rbxassetid://121307609755002",
	["tex/sheet"] = "rbxassetid://89119281268417",
	["tex/slash"] = "rbxassetid://96797144764677",
	["tex/small-dust-puff-burst-85527a"] = "rbxassetid://133172476385622",
	["tex/small-ring-flipbook-efdaab"] = "rbxassetid://100242139856871",
	["tex/smoke"] = "rbxassetid://111675239896285",
	["tex/smoke-puff-flipbook-4x4-0e297b"] = "rbxassetid://112179356118641",
	["tex/soft-flame-tongue-faab62"] = "rbxassetid://106627306978020",
	["tex/soft-fog-bank-5449fd"] = "rbxassetid://135824576708688",
	["tex/soft-glow-orb-307208"] = "rbxassetid://97731813342602",
	["tex/soft-glow-orb-large-fbda96"] = "rbxassetid://107134736564193",
	["tex/soft-glow-ring-5c367f"] = "rbxassetid://137001173378359",
	["tex/soft-glow-wisp-d15b5c"] = "rbxassetid://100068488072683",
	["tex/soft-grey-smoke-puff-71fb14"] = "rbxassetid://82016756537502",
	["tex/soft-smoke-puff-eed26d"] = "rbxassetid://102758456407122",
	["tex/soft-smoke-puffs-1b52e9"] = "rbxassetid://77296608939339",
	["tex/soft-white-glow-orb-7934f3"] = "rbxassetid://131764729509311",
	["tex/soft-white-glow-orb-c75cd9"] = "rbxassetid://74823000977638",
	["tex/soft-white-orb-87573d"] = "rbxassetid://130836409456649",
	["tex/soft-white-orb-a23e49"] = "rbxassetid://101944567525409",
	["tex/softring"] = "rbxassetid://103668605709171",
	["tex/spark"] = "rbxassetid://114959387708865",
	["tex/sparkle-to-ring-flipbook-1bc2fd"] = "rbxassetid://74212659161248",
	["tex/speckle-dust-4x4-flipbook-d99d61"] = "rbxassetid://82743116497655",
	["tex/spider-web-crackle-flipbook-cd6309"] = "rbxassetid://123871406662005",
	["tex/spiky-burst-to-ring-7ae8c0"] = "rbxassetid://85827961865516",
	["tex/spiky-dark-burst-55fce1"] = "rbxassetid://107464493216757",
	["tex/spiky-web-starburst-2096c7"] = "rbxassetid://127478376967002",
	["tex/spinning-gold-coin-flipbook-d0a00e"] = "rbxassetid://137001334886141",
	["tex/spinning-streak-vortex-af5fc0"] = "rbxassetid://139758484129640",
	["tex/spiral-wind-swirl-915713"] = "rbxassetid://82938327926941",
	["tex/splash-droplet-flipbook-1f5a04"] = "rbxassetid://105497781542978",
	["tex/star"] = "rbxassetid://114233544484751",
	["tex/starburst"] = "rbxassetid://88072714492251",
	["tex/starpop"] = "rbxassetid://87526614129229",
	["tex/starring"] = "rbxassetid://120606439451563",
	["tex/streak"] = "rbxassetid://90935630268974",
	["tex/swirl"] = "rbxassetid://132630858349205",
	["tex/swirl-blast-wisp-499232"] = "rbxassetid://119221497991850",
	["tex/swirl-vortex-streak-5129b9"] = "rbxassetid://93711928101313",
	["tex/swirling-arc-streaks-280b2c"] = "rbxassetid://97805930283986",
	["tex/swirling-crescent-streaks-61a7a3"] = "rbxassetid://106316684555482",
	["tex/swirling-glow-vortex-32f132"] = "rbxassetid://89489145329173",
	["tex/swirling-orb-flipbook-9976c9"] = "rbxassetid://109448163790769",
	["tex/swirling-vortex-ring-9ee635"] = "rbxassetid://135920375942107",
	["tex/swirling-wind-spiral-41f2b2"] = "rbxassetid://71674954772376",
	["tex/swirling-wind-streaks-0e65dc"] = "rbxassetid://125203187469617",
	["tex/tapered-drop-spike-1bda79"] = "rbxassetid://97819369176051",
	["tex/tapered-white-streak-48298c"] = "rbxassetid://76915775299388",
	["tex/teal-water-caustics-b5c25c"] = "rbxassetid://106858547753872",
	["tex/thin-crack-web-lines-1b3b58"] = "rbxassetid://97592217575869",
	["tex/thin-ray-starburst-4bb3a4"] = "rbxassetid://96854732342937",
	["tex/three-wavy-heat-lines-8ef373"] = "rbxassetid://134140186778035",
	["tex/tick-ring-outline-09e2b3"] = "rbxassetid://121685274644695",
	["tex/tiny-white-spark-a201ae"] = "rbxassetid://76990329538305",
	["tex/tracer"] = "rbxassetid://128161349991959",
	["tex/trail"] = "rbxassetid://103543100352843",
	["tex/twinkle"] = "rbxassetid://84313675246162",
	["tex/twirl"] = "rbxassetid://104761444889678",
	["tex/twisted-helix-strand-70ee7e"] = "rbxassetid://75491069128925",
	["tex/twisted-smoke-wisp-additive-e10b3d"] = "rbxassetid://81155580867710",
	["tex/upward-spike-fan-eb0f80"] = "rbxassetid://125504291107374",
	["tex/vertical-flame-streak-a22882"] = "rbxassetid://125277916741289",
	["tex/vertical-light-spike-224d2a"] = "rbxassetid://97215470114762",
	["tex/vertical-light-streak-d6a847"] = "rbxassetid://103615055337148",
	["tex/vertical-streak-curtain-7d8c8d"] = "rbxassetid://112283867113287",
	["tex/water-drop-shape-611501"] = "rbxassetid://112780043789796",
	["tex/water-splash-spray-b900a1"] = "rbxassetid://90924968044499",
	["tex/wavy-light-streaks-5f9571"] = "rbxassetid://72899103744081",
	["tex/wavy-ripple-streaks-901a21"] = "rbxassetid://88290801926405",
	["tex/wavy-stream-blobs-86bafd"] = "rbxassetid://97983040425297",
	["tex/white-cloud-puff-dissolve-afd5b5"] = "rbxassetid://125432248298439",
	["tex/white-crack-flash-db534f"] = "rbxassetid://127223029869727",
	["tex/white-crescent-slash-flipbook-ae1b5f"] = "rbxassetid://114959068159367",
	["tex/white-crescent-slash-ring-8cf2df"] = "rbxassetid://122879178145746",
	["tex/white-diamond-shard-98a27a"] = "rbxassetid://139967263383297",
	["tex/white-flame-tongue-172961"] = "rbxassetid://129923335828007",
	["tex/white-flame-tongue-flipbook-18d982"] = "rbxassetid://87620976861961",
	["tex/white-impact-splat-cbfbc3"] = "rbxassetid://74979429446297",
	["tex/white-jagged-flame-wall-da89b5"] = "rbxassetid://80477619337312",
	["tex/white-jagged-slash-flash-4ef652"] = "rbxassetid://87011773122130",
	["tex/white-leaf-blade-shape-771c58"] = "rbxassetid://72717489288003",
	["tex/white-paint-splash-24fb02"] = "rbxassetid://81492005242399",
	["tex/white-paint-splat-71dd5a"] = "rbxassetid://135131566330034",
	["tex/white-particle-ring-burst-3a61ca"] = "rbxassetid://105140384916483",
	["tex/white-petal-flutter-flipbook-4fdc9a"] = "rbxassetid://75072248212358",
	["tex/white-pointed-blade-sliver-fbd69e"] = "rbxassetid://84124600006841",
	["tex/white-puff-burst-flipbook-2a2be7"] = "rbxassetid://137466960263990",
	["tex/white-puff-burst-flipbook-af9d28"] = "rbxassetid://121407294318648",
	["tex/white-puff-burst-flipbook-e42dc3"] = "rbxassetid://123839112476058",
	["tex/white-puff-cloud-roll-df0637"] = "rbxassetid://102981923857584",
	["tex/white-puff-cycle-flipbook-5658e6"] = "rbxassetid://72083615864943",
	["tex/white-puff-smoke-flipbook-91a684"] = "rbxassetid://99330891832383",
	["tex/white-radial-explosion-burst-392afa"] = "rbxassetid://82218298332768",
	["tex/white-runic-magic-circle-27d3d1"] = "rbxassetid://78971594185511",
	["tex/white-smoke-wisp-06769a"] = "rbxassetid://117334698147685",
	["tex/white-snowflake-crystal-711b2c"] = "rbxassetid://89554031608132",
	["tex/white-splash-blotch-0508e0"] = "rbxassetid://77487509107641",
	["tex/white-splash-flipbook-35b8e2"] = "rbxassetid://82803809100713",
	["tex/white-splash-flipbook-4a42ca"] = "rbxassetid://99918819954968",
	["tex/white-splash-flipbook-52859e"] = "rbxassetid://81874294405837",
	["tex/white-splat-burst-flipbook-2f738b"] = "rbxassetid://77593649871954",
	["tex/white-splat-burst-flipbook-6e004b"] = "rbxassetid://121181252447588",
	["tex/white-starburst-flash-flipbook-fb2a47"] = "rbxassetid://74516373508320",
	["tex/white-swirl-vortex-db9271"] = "rbxassetid://79529574483342",
	["tex/white-swoosh-streak-flipbook-b17176"] = "rbxassetid://86040674560620",
	["tex/windbands"] = "rbxassetid://130062907311206",
	["tex/wisp"] = "rbxassetid://109224108992730",
	["tex/wispy-smoke-plume-95ac6a"] = "rbxassetid://115792570735825",
} :: { [string]: string }
-- particles still alive when an effect's time is up get this long to fade before its folder goes
local LINGER = 2.5
-- ctx.ground looks this far down for a floor, from this far above the point (a ray finds nothing it starts inside, and
-- a point on a floor's top can sit just inside it)
local GROUND_REACH = 12
local GROUND_LIFT = 0.5

local function asset(key: string, file: string): string
	local id = Kit.ASSETS[key]
	if id then
		return id
	end
	assert(Kit.BASE, `VfxKit: no uploaded asset for {key} (VfxKit.ASSETS)`)
	return Kit.BASE .. file
end

function Kit.tex(name: string): string
	return asset("tex/" .. name, "tex/" .. name .. ".png")
end

function Kit.mesh(name: string): string
	return asset("mesh/" .. name, "mesh/" .. name .. ".mesh")
end

-- {{time, value}, ...} or {{time, value, envelope}, ...}
function Kit.seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(keys)
end

-- {{time, Color3}, ...}
function Kit.cseq(points: { { any } }): ColorSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, ColorSequenceKeypoint.new(p[1], p[2]))
	end
	return ColorSequence.new(keys)
end

function Kit.range(low: number, high: number?): NumberRange
	return NumberRange.new(low, high or low)
end

function Kit.make(class: string, props: { [string]: any }, parent: Instance?): any
	local made = Instance.new(class)
	for key, value in props do
		(made :: any)[key] = value
	end
	if parent then
		made.Parent = parent
	end
	return made
end

-- A CFrame at `at` whose UpVector is `up` (emitters fire along their part's Top face).
function Kit.facing(at: Vector3, up: Vector3): CFrame
	return CFrame.lookAlong(at, up) * CFrame.Angles(-math.pi / 2, 0, 0)
end

export type Ctx = {
	kit: typeof(Kit),
	cf: CFrame,
	scale: number,
	caster: Model?,
	targets: { Model },
	from: Vector3?,
	to: Vector3?,
	parts: { string },
	plays: (part: string) -> boolean,
	folder: Folder,
	alive: () -> boolean,
	after: (seconds: number, fn: () -> ()) -> (),
	every: (fn: (dt: number, t: number) -> boolean?) -> (),
	anchor: (cf: CFrame, size: Vector3?) -> Part,
	emitter: (parent: Instance, props: { [string]: any }) -> ParticleEmitter,
	burst: (parent: Instance, props: { [string]: any }, count: number) -> ParticleEmitter,
	attachment: (parent: Instance, offset: CFrame?) -> Attachment,
	beam: (a0: Attachment, a1: Attachment, props: { [string]: any }) -> Beam,
	shape: (mesh: string, cf: CFrame, props: { [string]: any }) -> Part,
	tween: (target: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?) -> Tween,
}

-- Turning hue is the cheap library variant (the purple vortex as a green one): greys, whites and blacks stay.
local function turn(value: any, degrees: number): any
	if typeof(value) == "Color3" then
		local h, s, v = value:ToHSV()
		return Color3.fromHSV((h + degrees / 360) % 1, s, v)
	elseif typeof(value) == "ColorSequence" then
		local keys = {}
		for _, k in value.Keypoints do
			table.insert(keys, ColorSequenceKeypoint.new(k.Time, turn(k.Value, degrees)))
		end
		return ColorSequence.new(keys)
	end
	-- a VertexColor may go past 1 to brighten its texture
	local peak = math.max(value.X, value.Y, value.Z)
	if peak == 0 then
		return value
	end
	local c = turn(Color3.new(value.X / peak, value.Y / peak, value.Z / peak), degrees)
	return Vector3.new(c.R, c.G, c.B) * peak
end

local function colourKey(item: Instance): string?
	if item:IsA("SpecialMesh") then
		return "VertexColor"
	elseif item:IsA("Decal") then
		return "Color3"
	elseif item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") or item:IsA("BasePart")
		or item:IsA("Light") then
		return "Color"
	end
	return nil
end

-- Where an effect plays when opts.cf is left out: at opts.from looking at opts.to.
local function placeOf(opts): CFrame?
	local from: Vector3? = opts.from
	if not from then
		return nil
	end
	local to: Vector3? = opts.to
	if to and (to - from).Magnitude > 1e-3 then
		return CFrame.lookAt(from, to)
	end
	return CFrame.new(from)
end

-- The parts of an effect that travels: its start flash at from, its flight from from to to, its hit at to.
local PARTS = { "flash", "flight", "hit" }

-- The parts this play draws, in PARTS order: those opts.parts names for an effect that travels. All three when it
-- names none of them (unknown names are ignored) or the effect doesn't travel.
local function partsOf(effect, opts): { string }
	local named = opts.parts
	local parts = {}
	if effect.travels == true and type(named) == "table" then
		for _, part in PARTS do
			if table.find(named, part) then
				table.insert(parts, part)
			end
		end
	end
	return if #parts > 0 then parts else table.clone(PARTS)
end

-- Plays `effect` at opts.cf, or from opts.from to opts.to for one that travels (opts.hue turns all its colours by that
-- many degrees; opts.parts = { "flight" } or { "flash", "hit" } draws only those parts of one that travels). Everything
-- it makes lives in one Folder that is destroyed when the effect ends, after its seconds whatever parts play (loops run
-- until the handle's stop()); after/every callbacks stop running the moment it ends.
function Kit.play(effect, opts): { stop: () -> () }
	assert(type(effect.play) == "function", "VfxKit.play: the effect has no play(ctx)")
	assert(type(effect.seconds) == "number", "VfxKit.play: the effect has no seconds")
	local folder = Instance.new("Folder")
	folder.Name = "Vfx_" .. tostring(effect.name)
	folder.Parent = opts.parent or workspace
	local hue = opts.hue
	if hue then
		-- deferred: the effect sets an instance's colour after parenting it (ctx.shape) in the same resumption
		folder.DescendantAdded:Connect(function(item)
			local key = colourKey(item)
			if key then
				task.defer(function()
					(item :: any)[key] = turn((item :: any)[key], hue)
				end)
			end
		end)
	end
	local alive = true
	local connections: { RBXScriptConnection } = {}
	local ctx = { kit = Kit, cf = opts.cf or placeOf(opts), scale = opts.scale or 1, caster = opts.caster,
		targets = opts.targets or {}, from = opts.from, to = opts.to, parts = partsOf(effect, opts), folder = folder }

	-- Whether this play draws `part` ("flash", "flight" or "hit") of an effect that travels.
	function ctx.plays(part: string): boolean
		return table.find(ctx.parts, part) ~= nil
	end

	function ctx.alive(): boolean
		return alive
	end

	-- Moving the caster or a target is the game's mechanic, done on the server; an effect moves one only on the
	-- stage, which stands in for that mechanic (opts.moveTargets).
	function ctx.move(model: Model, cf: CFrame)
		if opts.moveTargets then
			model:PivotTo(cf)
		end
	end

	function ctx.after(seconds: number, fn: () -> ())
		task.delay(seconds, function()
			if alive then
				fn()
			end
		end)
	end

	function ctx.every(fn: (dt: number, t: number) -> boolean?)
		local start = os.clock()
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function(dt)
			if fn(dt, os.clock() - start) == false then
				connection:Disconnect()
			end
		end)
		table.insert(connections, connection)
	end

	function ctx.anchor(cf: CFrame, size: Vector3?): Part
		return Kit.make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			CastShadow = false, Transparency = 1, Size = size or Vector3.one, CFrame = cf }, folder)
	end

	-- The floor under `at`: the first collidable surface straight down within GROUND_REACH studs that is not a
	-- character's. nil when there is none (a hit in the air): draw no floor layer then.
	function ctx.ground(at: Vector3): Vector3?
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		local origin = at + Vector3.new(0, GROUND_LIFT, 0)
		local down = Vector3.new(0, -(GROUND_REACH + GROUND_LIFT), 0)
		while true do
			local hit = workspace:Raycast(origin, down, params)
			if not hit then
				return nil
			end
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			if not (model and model:FindFirstChildOfClass("Humanoid")) then
				return hit.Position
			end
			params:AddToFilter(model)
		end
	end

	function ctx.emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
		local base = { Rate = 0, LockedToPart = false, EmissionDirection = Enum.NormalId.Top }
		for key, value in props do
			base[key] = value
		end
		return Kit.make("ParticleEmitter", base, parent)
	end

	function ctx.burst(parent: Instance, props: { [string]: any }, count: number): ParticleEmitter
		local e = ctx.emitter(parent, props)
		e:Emit(math.max(1, math.round(count)))
		return e
	end

	function ctx.attachment(parent: Instance, offset: CFrame?): Attachment
		return Kit.make("Attachment", { CFrame = offset or CFrame.identity }, parent)
	end

	function ctx.beam(a0: Attachment, a1: Attachment, props: { [string]: any }): Beam
		local base = { Attachment0 = a0, Attachment1 = a1, LightInfluence = 0, Segments = 10 }
		for key, value in props do
			base[key] = value
		end
		return Kit.make("Beam", base, a0.Parent)
	end

	-- A kit mesh: a Part holding a SpecialMesh. props: Texture (Kit.tex name or a full content id), Tint (Vector3,
	-- the texture's VertexColor), Scale (Vector3), any Part property (Color, Material, Transparency).
	function ctx.shape(mesh: string, cf: CFrame, props: { [string]: any }): Part
		local part = ctx.anchor(cf)
		part.Transparency = 0
		local special = Kit.make("SpecialMesh", { Name = "Mesh", MeshType = Enum.MeshType.FileMesh,
			MeshId = Kit.mesh(mesh) }, part)
		for key, value in props do
			if key == "Texture" then
				special.TextureId = if string.find(value, "://") then value else Kit.tex(value)
			elseif key == "Tint" then
				special.VertexColor = value
			elseif key == "Scale" then
				special.Scale = value
			else
				(part :: any)[key] = value
			end
		end
		-- Roblox centres an uploaded mesh on its bounds; Kit.ASSETS["centre/" .. mesh] is the centre it took away, put
		-- back at every Scale so the mesh pivots where it was made (a cone at its apex, a spike at its base).
		local centre = Kit.ASSETS["centre/" .. mesh]
		if centre then
			local xyz = string.split(centre, ",")
			local shift = Vector3.new(tonumber(xyz[1]), tonumber(xyz[2]), tonumber(xyz[3]))
			local function place()
				special.Offset = shift * special.Scale
			end
			place()
			special:GetPropertyChangedSignal("Scale"):Connect(place)
		end
		return part
	end

	function ctx.tween(target: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?,
		direction: Enum.EasingDirection?): Tween
		if hue then
			props = table.clone(props)
			for _, key in { "Color", "Color3", "VertexColor" } do
				if props[key] ~= nil then
					props[key] = turn(props[key], hue)
				end
			end
		end
		local tween = TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad,
			direction or Enum.EasingDirection.Out), props)
		tween:Play()
		return tween
	end

	local function stop()
		if not alive then
			return
		end
		alive = false
		for _, connection in connections do
			connection:Disconnect()
		end
		folder:Destroy()
	end

	task.spawn(effect.play, ctx)
	if effect.kind ~= "loop" then
		task.delay(effect.seconds + LINGER, stop)
	end
	return { stop = stop }
end

return Kit
