-- ============================================================================
-- Balance: TODOS los números de ajuste del juego en un solo lugar.
-- Lo leen el servidor (Village, Resources, VillagePlacement), el kit de
-- construcción (Config) y la interfaz (GameUI, FieldOrders, Survival).
-- Cambia aquí un número y se aplica en todo el juego. Dificultad: MEDIA
-- (los aldeanos pueden morir, pero siempre hay aviso y tiempo para reaccionar).
-- Los identificadores internos (Wood, House, Guard...) NO se deben cambiar;
-- lo que ve el jugador está en Balance.Nombres.
-- ============================================================================
local B = {}

B.Dificultad = "Media"

-- ---------------------------------------------------------------------------
-- Nombres en español que ve el jugador.
-- ---------------------------------------------------------------------------
B.Nombres = {
	Recursos = {
		Wood = "Madera", Stone = "Piedra", Food = "Comida", Water = "Agua",
		Iron = "Hierro", Tools = "Herramientas", Herbs = "Hierbas",
	},
	-- Nombre del oficio (tarjetas y listas).
	Trabajos = {
		Wood = "Leñador", Stone = "Cantero", Food = "Granjero", Build = "Constructor", Idle = "Descanso",
		Guard = "Guardia", Heal = "Curandero", Smith = "Herrero", Water = "Aguador", Iron = "Minero",
	},
	-- Etiqueta corta para los botones (caben en un botón pequeño).
	TrabajosCortos = {
		Wood = "Leña", Stone = "Piedra", Food = "Comida", Build = "Obra", Idle = "Libre",
		Guard = "Guardia", Heal = "Curar", Smith = "Forja", Water = "Agua", Iron = "Hierro",
	},
	-- Letra para la barra de aldeanos de arriba.
	TrabajosLetra = {
		Wood = "L", Stone = "P", Food = "C", Build = "O", Idle = "-",
		Guard = "G", Heal = "+", Smith = "F", Water = "A", Iron = "H",
	},
	Edificios = {
		House = "Casa", Farm = "Granja", Well = "Pozo", Warehouse = "Almacén", Wall = "Empalizada",
		Watchtower = "Torre de vigía", Healer = "Curandería", Forge = "Herrería", Mine = "Mina de hierro",
		Tavern = "Taberna",
	},
	Etapas = { Camp = "Campamento", Village = "Aldea", Town = "Pueblo", City = "Ciudad", Capital = "Capital" },
	-- Nombres de los requisitos de cada etapa.
	Requisitos = {
		Houses = "casas", Farms = "granjas", Wells = "pozos", Warehouses = "almacenes", Walls = "empalizadas",
		Watchtowers = "torres", Healers = "curanderías", Forges = "herrerías", Mines = "minas", Taverns = "tabernas",
		Wood = "madera", Stone = "piedra", Food = "comida", Population = "habitantes",
	},
	Estaciones = { "Primavera", "Verano", "Otoño", "Invierno" },
	Causas = {
		Hambre = "hambre", Frio = "frío", Enfermedad = "enfermedad", Lobos = "un ataque de lobos",
	},
	-- Nombres de los aldeanos (se reparten en orden y se repiten con número).
	Aldeanos = {
		"Ana", "Bruno", "Carla", "Diego", "Elena", "Fausto", "Gala", "Hugo", "Inés", "Julián",
		"Lucía", "Marcos", "Nora", "Óscar", "Paula", "Ramón", "Sara", "Tomás", "Úrsula", "Víctor",
		"Alba", "Benito", "Celia", "Darío", "Emma", "Félix", "Greta", "Héctor", "Irene", "Joel",
	},
}

-- ---------------------------------------------------------------------------
-- Tiempo: día/noche y estaciones.
-- ---------------------------------------------------------------------------
B.Tiempo = {
	DuracionDia = 180, -- segundos que dura un día completo (día + noche)
	DiasPorEstacion = 3, -- días que dura cada estación (un año = 4 estaciones)
	NocheEmpieza = 18.5, -- hora del reloj en que empieza la noche
	NocheTermina = 5.5, -- hora del reloj en que amanece
}

-- Efecto de cada estación (en el orden de B.Nombres.Estaciones).
--   crecimiento: velocidad de los cultivos (1 = normal, 0.5 = el doble de lento)
--   cosecha: multiplica la comida de cada cosecha y de cada recolección de bayas
--   regenerar: multiplica el tiempo que tardan en volver árboles, rocas y bayas
B.Estaciones = {
	{ crecimiento = 1.0, cosecha = 1.0, regenerar = 1.0 }, -- Primavera
	{ crecimiento = 1.15, cosecha = 1.1, regenerar = 0.9 }, -- Verano
	{ crecimiento = 1.0, cosecha = 1.25, regenerar = 1.0 }, -- Otoño
	{ crecimiento = 0.6, cosecha = 0.7, regenerar = 2.0 }, -- Invierno
}

-- ---------------------------------------------------------------------------
-- Recursos.
-- ---------------------------------------------------------------------------
B.Recursos = {
	-- Lo que tiene la aldea al empezar (o al reiniciar).
	Inicio = { Wood = 0, Stone = 0, Food = 9, Water = 0, Iron = 0, Tools = 0, Herbs = 0 },
	-- Recursos con límite de almacenamiento.
	ConLimite = { "Wood", "Stone", "Food", "Water", "Iron", "Tools", "Herbs" },
	CapacidadBase = 60, -- cuánto cabe de cada recurso sin almacenes
	CapacidadPorAlmacen = 60, -- cuánto más cabe por cada Almacén terminado
	-- Lo que trae un aldeano en cada viaje.
	Rendimiento = { Wood = 3, Stone = 5, Food = 6, Water = 4, Iron = 2, Herbs = 2 },
	-- Segundos de trabajo de cada tarea (antes del bonus de herramientas).
	TiempoTrabajo = {
		Wood = 5.5, Stone = 6.5, Food = 3.0, Plant = 2.4, Harvest = 3.0, Build = 9.0,
		Water = 4.0, Iron = 7.0, Herbs = 5.0, Smith = 8.0, Heal = 5.0,
	},
	TiempoCultivo = 14, -- segundos que tarda en madurar un cultivo (con crecimiento 1)
	-- Segundos que tardan en volver a crecer los árboles, rocas y arbustos
	-- del mapa después de agotarse (antes eran limitados para siempre).
	Regenerar = { Wood = 75, Stone = 120, Food = 60 },
}

-- Herrería: lo que cuesta una herramienta y lo que aporta.
B.Herramientas = {
	CostoMadera = 2, -- madera por herramienta
	CostoHierro = 1, -- hierro por herramienta
	Bonus = 0.35, -- con una herramienta por aldeano se trabaja un 35% más rápido
	DesgasteCada = 50, -- cada cuántos segundos se rompe 1 herramienta (si hay alguna en uso)
	MaxPorAldeano = 1.5, -- el herrero deja de forjar al llegar a este número por aldeano
}

-- ---------------------------------------------------------------------------
-- Población y necesidades de los aldeanos.
-- ---------------------------------------------------------------------------
B.Poblacion = {
	Inicial = 3, -- aldeanos al empezar
	CamasCampamento = 3, -- camas que da el campamento
	NuevoAldeanoCada = 18, -- segundos entre intentos de que llegue un aldeano
	CostoNuevoAldeano = 5, -- comida que cuesta cada nuevo aldeano
	FelicidadMinimaCrecer = 35, -- con menos felicidad no llega gente nueva
	MaxFilasPanel = 40, -- aldeanos que muestra la lista del panel
}

B.Necesidades = {
	ComidaCada = 30, -- segundos entre comidas
	ComidaPorAldeano = 1, -- comida que come cada aldeano en cada comida
	AguaPorAldeanos = 2, -- 1 de agua por cada tantos aldeanos (solo si hay Pozo)
	SaciedadMax = 100,
	SaciedadBajaPorSegundo = 1.05, -- sin comer, la saciedad llega a 0 en ~95 s (unas 3 comidas)
	SaludPerdidaHambre = 1.3, -- salud por segundo que pierde un aldeano con saciedad 0 (~75 s hasta morir)
	SaludRecupera = 0.6, -- salud por segundo que recupera un aldeano comido, abrigado y sano
	SaciedadParaRecuperar = 40, -- saciedad mínima para recuperar salud
	AvisoHambre = 45, -- con saciedad media por debajo de esto aparece "¡Hay hambre!"
}

-- Frío: en invierno cada casa (y el campamento) gasta leña (madera) en cada comida.
B.Frio = {
	LenaPorCasa = 0.5, -- madera por casa en cada comida de invierno (se redondea hacia arriba)
	LenaCampamento = 1, -- madera del fuego del campamento en cada comida de invierno
	SaludPerdida = 0.35, -- salud por segundo de un aldeano con frío (de día)
	MultNoche = 1.8, -- de noche el frío hace más daño
	AvisoAntesDias = 1, -- días antes del invierno en que avisa de guardar leña
}

-- Enfermedad.
B.Enfermedad = {
	SaludPerdida = 0.45, -- salud por segundo de un enfermo
	DuracionNatural = 80, -- segundos hasta curarse solo (si sobrevive)
	ContagioCada = 6, -- cada cuántos segundos un enfermo puede contagiar
	ProbContagio = 0.12, -- probabilidad de contagiar en cada intento
	ProbContagioConAgua = 0.06, -- probabilidad de contagio si hay agua limpia
	HierbasPorCura = 1, -- hierbas que gasta el curandero por cada enfermo curado
	SaludAlCurar = 25, -- salud que recupera un enfermo al curarlo
}

-- Felicidad (0-100) de toda la aldea.
B.Felicidad = {
	Inicial = 60,
	Base = 55, -- felicidad "normal" sin nada a favor ni en contra
	PorVariedad = 5, -- por cada tipo de consumo disponible (comida, agua, hierbas)
	CamasSobrantes = 6, -- si hay camas para todos
	PorSinCama = -5, -- por cada aldeano sin cama (máximo -25)
	PorTaberna = 10, -- por cada Taberna (máximo 2)
	PorHerramientas = 4, -- si hay herramientas para todos
	PenaMuerte = -12, -- por cada muerte reciente (se olvida poco a poco)
	OlvidoMuerte = 300, -- segundos que tarda en olvidarse una muerte
	PorPeligro = -8, -- mientras hay un peligro activo
	PorHambre = -20, -- si la saciedad media es baja
	PorFrio = -12, -- si hay aldeanos con frío
	PorEnfermos = -15, -- multiplicado por la parte de enfermos
	Velocidad = 1.2, -- puntos por segundo que se mueve hacia su objetivo
	UmbralIrse = 25, -- con menos que esto la gente empieza a pensar en irse
	AvisoIrse = 45, -- segundos de aviso antes de que alguien se vaya
	PorAnimo = 8, -- el ánimo medio de los aldeanos empuja la felicidad (ligero)
	Bajo = 30, -- por debajo de este ánimo el aldeano trabaja más lento
	Lento = 1.15, -- multiplicador de tiempo de trabajo cuando el ánimo es bajo
}

-- ---------------------------------------------------------------------------
-- Peligros (aleatorios, crecen con la población y los días).
-- ---------------------------------------------------------------------------
B.Peligros = {
	GraciaDias = 2, -- no hay peligros hasta que empieza el día 3
	RevisarCada = 20, -- cada cuántos segundos se tira el dado
	ProbBase = 0.05, -- probabilidad base de un peligro en cada tirada
	ProbPorAldeano = 0.005,
	ProbPorDia = 0.008,
	ProbMax = 0.3,
	PausaEntre = 75, -- segundos mínimos entre dos peligros

	Lobos = {
		Peso = 3, -- qué tan frecuente es frente a los otros peligros
		Aviso = 22, -- segundos entre el aviso (aullidos) y el ataque
		FuerzaBase = 2,
		FuerzaPorDia = 0.5,
		FuerzaPorAldeano = 0.15,
		Dano = 45, -- salud que quita cada mordida
		DistanciaSegura = 28, -- aldeanos a menos de esto del campamento están a salvo
		DefensaEmpalizada = 2, -- defensa por cada Empalizada
		DefensaTorre = 1, -- defensa por cada Torre sin guardia
		DefensaGuardia = 4, -- defensa extra por cada Torre con un guardia en su puesto
	},
	Fuego = {
		Peso = 2,
		MinCasas = 1,
		TiempoQuema = 45, -- segundos hasta que la casa se pierde
		AguaParaApagar = 6, -- agua que hace falta para apagarlo (necesita Pozo)
		TiempoApagar = 8, -- segundos que tardan en apagarlo con agua
	},
	Enfermedad = {
		Peso = 2,
		MinPoblacion = 5,
		Infectados = 2, -- enfermos al empezar el brote
	},
	Plaga = {
		Peso = 1,
		MinGranjas = 1,
		Duracion = 120, -- segundos de mala cosecha
		Cosecha = 0.5, -- multiplica la comida de cada cosecha mientras dura
	},
}

-- ---------------------------------------------------------------------------
-- Edificios (todos se construyen con el kit de construcción).
--   costo: lo que lleva el constructor a la obra
--   tiempo: segundos de construcción
--   size: tamaño (ancho, alto, fondo) en studs; desbloqueo: etapa en que aparece
--   limite: cuántos se pueden tener
-- ---------------------------------------------------------------------------
B.Edificios = {
	House = { costo = { Wood = 3, Stone = 2 }, tiempo = 9, camas = 2, limite = 20, size = Vector3.new(20, 22.4, 20), desbloqueo = "Camp",
		desc = "+2 camas para la aldea" },
	Farm = { costo = { Wood = 3, Stone = 2 }, tiempo = 9, limite = 8, size = Vector3.new(20, 7.7, 20), desbloqueo = "Camp",
		desc = "Campo para sembrar comida" },
	Well = { costo = { Wood = 4, Stone = 6 }, tiempo = 10, limite = 3, size = Vector3.new(10, 9, 10), desbloqueo = "Village",
		color = Color3.fromRGB(120, 140, 165), desc = "Da agua. Apaga incendios" },
	Warehouse = { costo = { Wood = 10, Stone = 6 }, tiempo = 14, limite = 4, size = Vector3.new(16, 11, 12), desbloqueo = "Village",
		color = Color3.fromRGB(160, 110, 60), desc = "+60 de capacidad", capacidad = 60 },
	Wall = { costo = { Wood = 8 }, tiempo = 10, limite = 6, size = Vector3.new(24, 8, 4), desbloqueo = "Village",
		color = Color3.fromRGB(130, 90, 50), desc = "Defensa contra lobos" },
	Watchtower = { costo = { Wood = 8, Stone = 4 }, tiempo = 12, limite = 3, size = Vector3.new(8, 18, 8), desbloqueo = "Village",
		color = Color3.fromRGB(140, 100, 60), desc = "Un guardia vigila de noche" },
	Healer = { costo = { Wood = 6, Stone = 4 }, tiempo = 12, limite = 2, size = Vector3.new(12, 10, 12), desbloqueo = "Village",
		color = Color3.fromRGB(90, 160, 90), desc = "Hierbas y curas" },
	Forge = { costo = { Wood = 6, Stone = 8 }, tiempo = 14, limite = 2, size = Vector3.new(12, 12, 12), desbloqueo = "Town",
		color = Color3.fromRGB(90, 90, 100), desc = "Herramientas: madera + hierro" },
	Mine = { costo = { Wood = 6, Stone = 4 }, tiempo = 12, limite = 2, size = Vector3.new(12, 8, 12), desbloqueo = "Town",
		color = Color3.fromRGB(110, 100, 95), desc = "Un minero saca hierro" },
	Tavern = { costo = { Wood = 12, Stone = 8, Food = 6 }, tiempo = 16, limite = 2, size = Vector3.new(16, 13, 14), desbloqueo = "Town",
		color = Color3.fromRGB(170, 70, 60), desc = "+felicidad" },
}
-- Orden en que aparecen en el menú de construcción.
B.OrdenEdificios = { "House", "Farm", "Well", "Warehouse", "Wall", "Watchtower", "Healer", "Forge", "Mine", "Tavern" }

-- Qué trabajo necesita qué edificio terminado.
B.TrabajoEdificio = { Guard = "Watchtower", Heal = "Healer", Smith = "Forge", Water = "Well", Iron = "Mine" }
-- Orden de los botones de trabajo en el panel.
B.OrdenTrabajos = { "Wood", "Stone", "Food", "Build", "Idle", "Guard", "Heal", "Smith", "Water", "Iron" }

-- ---------------------------------------------------------------------------
-- Etapas: lo que hace falta para pasar a la siguiente.
-- ---------------------------------------------------------------------------
B.OrdenEtapas = { "Camp", "Village", "Town", "City", "Capital" }
B.Etapas = {
	Camp = { stage = "Village", Houses = 1, Farms = 1, Wood = 2, Stone = 2, Food = 3, Population = 3 },
	Village = { stage = "Town", Houses = 2, Farms = 2, Wood = 12, Stone = 12, Food = 15, Population = 3 },
	Town = { stage = "City", Houses = 6, Farms = 3, Wells = 1, Healers = 1, Wood = 25, Stone = 25, Food = 30, Population = 12 },
	City = { stage = "Capital", Houses = 12, Farms = 5, Warehouses = 1, Forges = 1, Watchtowers = 1, Taverns = 1, Food = 60, Population = 24 },
}
-- Orden en que la interfaz muestra los requisitos.
B.OrdenRequisitos = { "Houses", "Farms", "Wells", "Warehouses", "Walls", "Watchtowers", "Healers", "Forges", "Mines", "Taverns", "Wood", "Stone", "Food", "Population" }

-- ---------------------------------------------------------------------------
-- Reparto automático de trabajos.
-- ---------------------------------------------------------------------------
B.Auto = {
	ReservaComida = 3, -- comidas de reserva por aldeano que intenta guardar
	ReservaLena = 4, -- comidas de leña que intenta guardar en otoño e invierno
	ReservaAgua = 8, -- agua que intenta tener (más 1 por aldeano)
	ReservaHierro = 6,
	ReservaHierbas = 4,
	MaxPorTrabajo = 6, -- máximo de aldeanos en un mismo recurso del mapa
}

-- ---------------------------------------------------------------------------
-- Rasgos, habilidades, ánimo y heridas de los aldeanos.
-- Un rasgo o una habilidad acelera UN trabajo concreto (mult < 1 = más rápido).
-- El ánimo (Mood, 0-100) y las heridas (Wounds, entero) los gestiona el servidor
-- y los muestra la interfaz; sus efectos son ligeros para no romper el balance.
-- ---------------------------------------------------------------------------
B.Rasgos = {
	{ id = "Fuerte",     trabajo = "Wood",  mult = 0.85, nombre = "Fuerte",     nota = "Tala más rápido" },
	{ id = "Picador",    trabajo = "Stone", mult = 0.85, nombre = "Picador",    nota = "Pica más rápido" },
	{ id = "Labriego",   trabajo = "Food",  mult = 0.85, nombre = "Labriego",   nota = "Cosecha más rápido" },
	{ id = "Albañil",    trabajo = "Build", mult = 0.85, nombre = "Albañil",    nota = "Construye más rápido" },
	{ id = "Vigía",      trabajo = "Guard", mult = 0.85, nombre = "Vigía",      nota = "Vigila mejor" },
	{ id = "Sanador",    trabajo = "Heal",  mult = 0.85, nombre = "Sanador",    nota = "Cura más rápido" },
	{ id = "Herrero",    trabajo = "Smith", mult = 0.85, nombre = "Herrero",    nota = "Forja más rápido" },
	{ id = "Aguador",    trabajo = "Water", mult = 0.85, nombre = "Aguador",    nota = "Trae agua más rápido" },
	{ id = "Minero",     trabajo = "Iron",  mult = 0.85, nombre = "Minero",     nota = "Mina más rápido" },
}
B.Habilidades = {
	{ id = "Carpintero",  trabajo = "Build", mult = 0.92, nombre = "Carpintero",  nota = "Maestro de la madera" },
	{ id = "Herbolario",  trabajo = "Heal",  mult = 0.92, nombre = "Herbolario",  nota = "Conoce las hierbas" },
	{ id = "Cocinero",    trabajo = "Food",  mult = 0.92, nombre = "Cocinero",    nota = "Cocina rico" },
	{ id = "Atleta",      trabajo = "Wood",  mult = 0.92, nombre = "Atleta",      nota = "Buen caminante" },
	{ id = "Gladiador",   trabajo = "Guard", mult = 0.92, nombre = "Gladiador",   nota = "Bueno defendiendo" },
	{ id = "Excavador",  trabajo = "Stone", mult = 0.92, nombre = "Excavador",   nota = "Pica sin parar" },
	{ id = "Pescador",    trabajo = "Water", mult = 0.92, nombre = "Pescador",    nota = "Aguas quietas" },
	{ id = "Mineralista", trabajo = "Iron",  mult = 0.92, nombre = "Mineralista", nota = "Ve el hierro" },
}
-- Cada herida quita esta salud por segundo y reduce un poco el trabajo.
B.Heridas = { SaludPerdida = 0.25, TrabajoLento = 0.08 }

-- Índice de una etapa (Camp = 1, Village = 2...).
function B.indiceEtapa(stage)
	return table.find(B.OrdenEtapas, stage) or 1
end

-- Texto corto de un costo: "3 madera + 2 piedra".
function B.textoCosto(costo)
	local parts = {}
	for _, k in ipairs({ "Wood", "Stone", "Food", "Iron", "Water", "Herbs", "Tools" }) do
		if costo[k] and costo[k] > 0 then
			table.insert(parts, costo[k] .. " " .. string.lower(B.Nombres.Recursos[k]))
		end
	end
	return table.concat(parts, " + ")
end

return B
