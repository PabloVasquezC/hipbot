"""Crea src/lexico.json a partir de dos fuentes abiertas.

Uso: python3 crear_lexico.py CARPETA_ANCORA es_50k.txt salida.json
- esdrujulas.txt (junto a este archivo): esdrújulas escritas a mano.
- UD_Spanish-AnCora (*.conllu): categoría, género y número de cada palabra. CC BY 4.0.
- FrequencyWords es_50k.txt: qué tan común es cada palabra. CC BY-SA 4.0.
"""

import collections, glob, json, pathlib, re, sys, unicodedata

carpeta, archivo_frec, salida = sys.argv[1:]
frec = {}
for linea in open(archivo_frec, encoding="utf8"):
    palabra, n = linea.split()
    if re.fullmatch("[a-záéíóúüñ]+", palabra):
        frec[palabra] = int(n)

sin_marca = lambda p: "".join(
    ch for ch in unicodedata.normalize("NFD", p) if not unicodedata.combining(ch)
)

MINIMO_FRECUENCIA = 900  # deja fuera palabras que casi nadie usa al hablar
MINIMO_ESDRUJULA = 200  # hay pocas, así que se aceptan menos comunes
VOCAL_TILDE = re.compile("[áéíóú]")


def es_esdrujula(palabra):
    """Tilde seguida de al menos dos grupos de vocales: rá-pi-do, cén-tri-co, lí-nea."""
    m = VOCAL_TILDE.search(palabra)
    if not m or palabra.endswith("mente"):
        return False
    resto = palabra[m.end() :]
    # Un diptongo cuenta como una sola sílaba (historia no, línea sí).
    return len(re.findall("[iu]?[aeo][iu]?|[iu]+", resto)) >= 2


# Palabras delicadas que no deben salir por azar en una burla.
VETADAS = re.compile(
    r"^(viola|viol[oóa]|suicid|asesin|muert|muri|matar|mata|matan|maté|mató|nazi|negr[oa]s?$|jud[ií]|gitan|"
    r"put[oa]|put|mierd|cabr[oó]n|maric|gay|lesbi|homosex|sex|pene$|vagin|teta|culo|droga|coca[ií]n|hero[ií]na|"
    r"terror|bomba|tortur|esclav|cáncer|sida$|enferm|discapac|minusv|mongol|retras|ret[ra]sad|gord|"
    r"niñ|menor|infan|bebé|embaraz|abort|cadáver|difunt|funeral|tumba|ataúd|ahorc|degoll|sangr|"
    r"musulm|crist|cat[oó]lic|árabe|chin[oa]s?$|indi[oa]s?$|african|terap|depre|incest|pedof|prostit|desnud|erót|"
    r"cojon|coñ|joder|follar|pajer|polla|zorra|perra|orin|semen|orgasm|"
    r"palestin|israel|estadounid|american|norteameric|frances|japon|británic|ingles|alem[aá]n|polac|rus[oa]s?$|orient|"
    r"mexican|chilen|argentin|colomb|cuban|venezol|peruan|boliv|brasil|español|italian|grieg|europe|soviét|turc|"
    r"vícti|herid|explosiv|dispar|bala|arma|guerr|atenta|"
    r"islam|satan|esquizo|prostib|narco|alcohol|indigen|aborigen|psiquiat|quirurg|inmunol|lacte|generalisimo|"
    r"tumor|secuestr|genoc|holoc|racis|inmigr|refugi|sepult|cruc)",
    re.I,
)

# Verbos que no deben salir con pronombre: «mátalo», «cógeme».
VERBOS_VETADOS = re.compile(
    r"^(mat|jod|cog|met|chup|toc|desnud|dispar|golpe|peg|cort|quem|tir[ae]te|abr[ae]t|com[ea]me|castig|odi|demand|muer|mor|pierd|acos|mint|desead|dese|ama|cas|acuest|acost|amenaz)"
)
vetada = lambda p: VETADAS.match(p) or VETADAS.match(sin_marca(p))

cuentas = collections.defaultdict(collections.Counter)
for ruta in glob.glob(carpeta + "/*.conllu"):
    for linea in open(ruta, encoding="utf8"):
        c = linea.rstrip("\n").split("\t")
        if len(c) < 6 or c[3] not in ("NOUN", "ADJ", "VERB"):
            continue
        r = dict(x.split("=") for x in c[5].split("|")) if c[5] != "_" else {}
        clases = []
        num, gen = r.get("Number"), r.get("Gender")
        if c[3] == "NOUN" and gen in ("Masc", "Fem") and num in ("Sing", "Plur"):
            clases = [
                "n" + ("m" if gen == "Masc" else "f") + ("p" if num == "Plur" else "")
            ]
        elif (
            (c[3] == "ADJ" or r.get("VerbForm") == "Part")
            and num
            and not r.get("NumType")
        ):
            generos = {"Masc": "m", "Fem": "f"}.get(gen, "mf")
            clases = ["a" + g + ("p" if num == "Plur" else "") for g in generos]
        elif r.get("VerbForm") in ("Inf", "Ger"):
            clases = [r["VerbForm"].lower()]
        elif r.get("Mood") == "Ind" and num == "Sing" and r.get("Person") == "3":
            clases = [{"Pres": "v3", "Imp": "vi", "Past": "vp"}.get(r.get("Tense"), "")]
        for clase in filter(None, clases):
            cuentas[c[1].lower()][clase] += 1

clases = collections.defaultdict(list)
for palabra, cs in cuentas.items():
    minimo = MINIMO_ESDRUJULA if es_esdrujula(palabra) else MINIMO_FRECUENCIA
    if frec.get(palabra, 0) < minimo or len(palabra) < 3 or vetada(palabra):
        continue
    total = sum(cs.values())
    for clase, n in cs.items():
        if n >= 2 and n / total >= 0.25:
            clases[clase].append(palabra)

# Verbo con pronombre pegado: casi siempre esdrújula. Clases: g_lo (mirándolo),
# i_me (escúchame), etc. El imperativo de tú coincide con la tercera persona.
presente = {sin_marca(p) for p, cs in cuentas.items() if cs["v3"]}
for palabra, n in frec.items():
    m = re.fullmatch("(.+?)(lo|la|me|te)", palabra)
    if (
        not m
        or n < MINIMO_ESDRUJULA
        or not es_esdrujula(palabra)
        or vetada(palabra)
        or VERBOS_VETADOS.match(sin_marca(palabra))
    ):
        continue
    base = sin_marca(m[1])
    if re.search("(ando|iendo|yendo)$", base):
        clases["g_" + m[2]].append(palabra)
    elif base in presente:
        clases["i_" + m[2]].append(palabra)
for palabra, n in frec.items():
    if (
        n >= 100
        and re.search("(ába|ía)mos$", palabra)
        and not vetada(palabra)
        and not VERBOS_VETADOS.match(sin_marca(palabra))
    ):
        clases["nosotros"].append(palabra)

for linea in open(pathlib.Path(__file__).with_name("esdrujulas.txt"), encoding="utf8"):
    if linea.strip() and not linea.startswith("#"):
        clase, lista = linea.split(":")
        propias = dict.fromkeys(lista.split())
        clases[clase] += [p for p in propias if p not in clases[clase]]
        for p in propias:
            frec.setdefault(p, 300)
for lista in clases.values():
    lista.sort(key=lambda p: -frec[p])

# "cancion" -> "canción": solo cuando la forma con tilde o ñ es claramente la normal.
tildes = {}
for palabra, n in frec.items():
    simple = sin_marca(palabra)
    if (
        simple != palabra
        and n >= 300
        and n > 5 * frec.get(simple, 0)
        and n > frec.get(tildes.get(simple), 0)
    ):
        tildes[simple] = palabra

json.dump(
    {
        "clases": {k: " ".join(v) for k, v in sorted(clases.items())},
        "tildes": " ".join(sorted(tildes.values())),
    },
    open(salida, "w", encoding="utf8"),
    ensure_ascii=False,
    indent=0,
)
print({k: len(v) for k, v in clases.items()}, "tildes:", len(tildes))
