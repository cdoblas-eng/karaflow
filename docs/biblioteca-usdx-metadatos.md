# Biblioteca USDX · Metadatos y guía de actualización

**Última actualización:** 2026-12-30  
**Ruta de la biblioteca:** `~/Music/UltraStar Deluxe`  
**Total de pistas:** 466 (422 canciones únicas)

---

## 1. Instrucciones para el agente (cuando se añadan canciones nuevas)

Cuando el usuario descargue nuevas canciones en `~/Music/UltraStar Deluxe` y pida actualizar los metadatos, sigue exactamente este procedimiento:

1. **Detectar canciones nuevas o incompletas:**
   - Recorre `~/Music/UltraStar Deluxe/*/*.txt`.
   - Compara la columna `Archivo` (`carpeta/archivo.txt`) con la tabla del apartado 4, o detecta cabeceras `#LANGUAGE`, `#GENRE` o `#YEAR` vacías o fuera de la taxonomía canónica.
2. **Buscar metainformación en internet:**
   - Consulta la API de Deezer (`https://api.deezer.com/search?q=<artista>+<titulo>&limit=3` y `/album/<album_id>`) o la API de iTunes (`https://itunes.apple.com/search?term=<artista>+<titulo>&entity=song&limit=5&country=es`) para obtener el género y el año de lanzamiento original.
   - Si el `.txt` ya incluye un `#YEAR:` válido de 4 dígitos, consérvalo (las APIs a veces devuelven años de recopilatorios o remasterizaciones). Para villancicos tradicionales sin año, deja `#YEAR:` vacío.
3. **Normalizar según la taxonomía canónica (apartado 2):**
   - **Idioma (`#LANGUAGE:`):** `Español`, `English`, `German`, `French`, `Chinese`, `Portuguese`, `Italian`, etc. (Karaflow los traduce automáticamente al español en la interfaz web; corrige códigos ISO como `es` a `Español` salvo que la letra esté en otro idioma).
   - **Género (`#GENRE:`):** usa exclusivamente los géneros canónicos del apartado 2 (evita etiquetas genéricas como `Other`, `Misc`, `Unknown`, `Dueto` o décadas).
   - **Reglas especiales:** canciones de `Villancicos` o temáticas navideñas → `Villancicos`; bandas sonoras de `Disney` o musicales → `Banda sonora`.
   - **Formato (`Solo` / `Dúo`) y Década:** Karaflow los calcula automáticamente a partir de las pistas `P1`/`P2` (o `#DUETSINGERP1`/`#DUETSINGERP2`) y de `#YEAR:`.
4. **Actualizar las cabeceras `.txt` de forma segura:**
   - Detecta y respeta la codificación original de cada archivo (`utf-8` / `utf-8-sig` o `cp1252`) y sus saltos de línea (`\r\n` o `\n`).
   - Modifica únicamente las líneas de cabecera (`#...`) antes de la primera línea de notas/letras. Verifica que el cuerpo de notas y letras permanece intacto.
5. **Actualizar este documento:**
   - Añade las nuevas filas a la tabla del apartado 4 (ordenadas alfabéticamente por artista y título) y actualiza los contadores del apartado 3.

---

## 2. Taxonomía canónica

### Géneros canónicos

| Género canónico | Equivalencias habituales en `.txt` / APIs |
| --- | --- |
| `Pop` | Pop, Pop en español, Pop internacional, Pop Nacional, Pop español, Dance pop, Funk, Country |
| `Rock` | Rock, Rock Nacional, Rock español, Rock Latino, Folk-Rock, Celta |
| `Pop rock` | Pop Rock, Pop/Rock, Pop/Rock Latino, Pop Rock Latino |
| `Reguetón` | Reggaeton, Reguetón, Regueton, Reguetón lento |
| `Urbano` | Urbano latino, Hip hop, Rap/Hip Hop, Rap, R&B |
| `Latina` | Latino, Latin, Música latina, Pop latino, Bachata, Merengue, Vallenato, Salsa y Tropical, Huapango |
| `Indie` | Indie, Indie Rock, Pop Indie, Alternative, Alternativa, Alternativo, Britpop |
| `Electrónica` | Electrónica, Electronic, Electro, Electro House, Dance, Techno/House, Disco |
| `Banda sonora` | Banda sonora, Bandas sonoras, Soundtrack, Musical, Musicales, Películas/Juegos, Disney, Niños |
| `Villancicos` | Villancicos, Villancico, Christmas, Christmas Songs, Carol, Festividades, Holiday |
| `Rumba` | Rumba, Rumba catalana |
| `Balada` | Balada, Melódico |
| `Reggae` | Reggae |
| `Metal` | Metal, Metal Industrial, Industrial |

> **Nota:** Se admiten combinaciones separadas por `/` (por ejemplo, `Pop / Reguetón`, `Pop / Electrónica`, `Pop / Urbano`) cuando una canción encaja claramente en dos géneros; Karaflow indexa ambos.

### Filtros disponibles en Karaflow

- **Idioma** (`#LANGUAGE`)
- **Género** (`#GENRE`)
- **Década** (calculada a partir de `#YEAR`: `2020s`, `2010s`, `2000s`, `1990s`, `1980s`, `1970s`, `1960s`, `Anteriores`, `Sin año indicado`)
- **Formato** (`Solo` / `Dúo`, calculado a partir de `P1`/`P2` o `#DUETSINGERP1`/`#DUETSINGERP2`)

---

## 3. Resumen actual de la biblioteca

- **Por idioma:** Español (381), English (81), German (2), Chinese (1), French (1)
- **Por género:** Pop (196), Rock (49), Reguetón (43), Latina (38), Urbano (31), Indie (28), Electrónica (18), Villancicos (18), Banda sonora (16), Pop rock (12), Rumba (5), Balada (4), Reggae (2), Metal (2), Pop / Urbano (2), Pop / Electrónica (1), Pop / Reguetón (1)
- **Por década:** Sin año (11), Anteriores (1), 2020s (36), 2010s (156), 2000s (145), 1990s (45), 1980s (46), 1970s (22), 1960s (4)
- **Por formato:** Solo (422), Dúo (44)

---

## 4. Catálogo completo

| Artista | Título | Idioma | Género | Año | Formato | Edición | Archivo |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ABBA | Chiquitita | Español | Pop | 1979 | Solo | - | `ABBA - Chiquitita/ABBA - Chiquitita.txt` |
| ABBA | Dancing Queen | English | Pop | 1976 | Solo | SingStar ABBA | `ABBA - Dancing Queen/ABBA - Dancing Queen.txt` |
| ABBA | Does Your Mother Know? | English | Pop | 1979 | Solo | SingStar ABBA | `ABBA - Does Your Mother Know/ABBA - Does Your Mother Know.txt` |
| ABBA | Estoy soñando | Español | Pop | 1979 | Solo | SingStar ABBA | `ABBA - Estoy soñando/ABBA - Estoy soñando.txt` |
| ABBA | Felicidad | Español | Pop | 1980 | Solo | SingStar ABBA | `ABBA - Felicidad/ABBA - Felicidad.txt` |
| ABBA | Gimme! Gimme! Gimme! (A Man After Midnight) | English | Pop | 1979 | Solo | SingStar ABBA | `ABBA - Gimme! Gimme! Gimme! (A Man After Midnight)/ABBA - Gimme! Gimme! Gimme! (A Man After Midnight).txt` |
| ABBA | Mamma Mia | English | Pop | 1975 | Solo | SingStar ABBA | `ABBA - Mamma Mia/ABBA - Mamma Mia.txt` |
| ABBA | Money Money Money | English | Pop | 1976 | Solo | SingStar ABBA | `ABBA - Money Money Money/ABBA - Money Money Money.txt` |
| Adele | Rolling In The Deep | English | Pop | 2011 | Solo | - | `Adele - Rolling In The Deep/Adele - Rolling In The Deep.txt` |
| Adele | Someone Like You | English | Pop | 2011 | Solo | - | `Adele - Someone Like You/Adele - Someone Like You.txt` |
| Aerolíneas Federales | No me beses en los labios | Español | Pop | 1986 | Solo | SingStar Esp. | `Aerolíneas Federales - No me beses en los labios/Aerolíneas Federales - No me beses en los labios.txt` |
| Aitana | Los ángeles | Español | Pop / Electrónica | 2023 | Solo | - | `Aitana - Los ángeles/Aitana - Los ángeles.txt` |
| Aitana | SUPERESTRELLA | Español | Pop | 2025 | Solo | - | `Aitana - SUPERESTRELLA/Aitana - SUPERESTRELLA.txt` |
| Aitana y Cali & El Dandee | + | Español | Pop | 2019 | Dúo | - | `Aitana y Cali & El Dandee - +/Aitana y Cali & El Dandee - + [MULTI].txt` |
| Aitana y Cali & El Dandee | + | Español | Pop | 2019 | Solo | - | `Aitana y Cali & El Dandee - +/Aitana y Cali & El Dandee - +.txt` |
| Aladdín | El rey del bazar | Español | Banda sonora | 1992 | Solo | UltraStar clásicos Disney | `Aladdín - El rey del bazar/Aladdín - El rey del bazar.txt` |
| Aladdín | Príncipe Alí | Español | Banda sonora | 1992 | Solo | UltraStar clásicos Disney | `Aladdín - Príncipe Alí/Aladdín - Príncipe Alí.txt` |
| Aladdín | Si a Arabia tú vas | Español | Banda sonora | 1992 | Solo | Ultrastar clásicos Disney | `Aladdín - Si a Arabia tú vas/Aladdín - Si a Arabia tú vas.txt` |
| Aladdín | Un genio genial | Español | Banda sonora | 1992 | Solo | UltraStar clásicos Disney | `Aladdín - Un genio genial/Aladdín - Un genio genial.txt` |
| Alaska y Dinarama | A quién le importa | Español | Pop | 1986 | Solo | SingStar Esp. | `Alaska y Dinarama - A quién le importa/Alaska y Dinarama - A quién le importa.txt` |
| Alaska y los Pegamoides | Bailando | Español | Pop | 1982 | Solo | SingStar Esp. | `Alaska y los Pegamoides - Bailando/Alaska y los Pegamoides - Bailando.txt` |
| Alejandro Sanz | Amiga mía | Español | Pop | 1997 | Solo | - | `Alejandro Sanz - Amiga mía/Alejandro Sanz - Amiga mía.txt` |
| Alejandro Sanz | Corazón partío | Español | Pop | 1997 | Solo | - | `Alejandro Sanz - Corazón partío/Alejandro Sanz - Corazón partío.txt` |
| Alejandro Sanz y Shakira | Te lo agradezco pero no | Español | Latina | 2006 | Solo | - | `Alejandro Sanz y Shakira - Te lo agradezco pero no/Alejandro Sanz y Shakira - Te lo agradezco pero no.txt` |
| Alex Ubago y Amaia Montero | Sin miedo a nada | Español | Rock | 2001 | Dúo | SingStar Party | `Alex Ubago y Amaia Montero - Sin miedo a nada/Alex Ubago y Amaia Montero - Sin miedo a nada [MULTI].txt` |
| Alex Ubago y Amaia Montero | Sin miedo a nada | Español | Rock | 2001 | Solo | SingStar Party | `Alex Ubago y Amaia Montero - Sin miedo a nada/Alex Ubago y Amaia Montero - Sin miedo a nada.txt` |
| Amaia Montero | Quiero ser | Español | Pop | 2008 | Solo | SS Pop 2009 | `Amaia Montero - Quiero ser/Amaia Montero - Quiero ser.txt` |
| Amaral | Como hablar | Español | Pop rock | 2000 | Solo | - | `Amaral - Como hablar/Amaral - Como hablar.txt` |
| Amaral | Días de verano | Español | Pop | 2005 | Solo | - | `Amaral - Días de verano/Amaral - Días de verano.txt` |
| Amaral | El universo sobre mi | Español | Rock | 2005 | Solo | SingStar Pop | `Amaral - El universo sobre mi/Amaral - El universo sobre mi.txt` |
| Amaral | Moriría por vos | Español | Pop | 2002 | Solo | - | `Amaral - Moriría por vos/Amaral - Moriría por vos.txt` |
| Amaral | Sin ti no soy nada | Español | Pop | 2002 | Solo | SingStar Pop | `Amaral - Sin ti no soy nada/Amaral - Sin ti no soy nada.txt` |
| Amy Winehouse feat. Mark Ronson | Valerie | English | Pop | 2008 | Solo | - | `Amy Winehouse feat. Mark Ronson - Valerie/Amy Winehouse feat. Mark Ronson - Valerie.txt` |
| Andrea Bocelli y Marta Sánchez | Vivo por ella | Español | Latina | 1997 | Dúo | - | `Andrea Bocelli y Marta Sánchez - Vivo por ella/Andrea Bocelli y Marta Sánchez - Vivo por ella [MULTI].txt` |
| Andrea Bocelli y Marta Sánchez | Vivo por ella | Español | Latina | 1997 | Solo | - | `Andrea Bocelli y Marta Sánchez - Vivo por ella/Andrea Bocelli y Marta Sánchez - Vivo por ella.txt` |
| Andrés Calamaro | Flaca | Español | Pop | 1997 | Solo | SingStar Latino | `Andrés Calamaro - Flaca/Andrés Calamaro - Flaca.txt` |
| Andy Y Lucas | Son De Amores | Español | Pop | 2003 | Solo | SingStar SP | `Andy Y Lucas - Son De Amores/Andy Y Lucas - Son De Amores.txt` |
| Antonio Flores | No dudaría | Español | Pop | 1980 | Solo | SingStar Esp. | `Antonio Flores - No dudaría/Antonio Flores - No dudaría.txt` |
| Arcángel | Hace mucho tiempo | Español | Reguetón | 2013 | Solo | - | `Arcángel - Hace mucho tiempo/Arcángel - Hace mucho tiempo.txt` |
| Arde Bogotá | Cowboys de la A3 | Español | Indie | 2023 | Solo | - | `Arde Bogotá - Cowboys de la A3/Arde Bogotá - Cowboys de la A3.txt` |
| Arde Bogotá | La salvación | Español | Indie | 2023 | Solo | - | `Arde Bogotá - La salvación/Arde Bogotá - La salvación.txt` |
| Arde Bogotá | La torre Picasso | Español | Indie | 2024 | Solo | - | `Arde Bogotá - La torre Picasso/Arde Bogotá - La torre Picasso.txt` |
| Arde Bogotá | Los perros | Español | Indie | 2023 | Solo | - | `Arde Bogotá - Los perros/Arde Bogotá - Los perros.txt` |
| Aventura | Obsesión | Español | Latina | 2002 | Solo | SingStar NRJ | `Aventura - Obsesión/Aventura - Obsesión.txt` |
| Bad Bunny | Amorfoda | Español | Urbano | 2018 | Solo | - | `Bad Bunny - Amorfoda/Bad Bunny - Amorfoda.txt` |
| Bad Bunny | La difícil | Español | Urbano | 2020 | Solo | - | `Bad Bunny - La difícil/Bad Bunny - La difícil.txt` |
| Bad Bunny | Si veo a tu mamá | Español | Urbano | 2020 | Solo | - | `Bad Bunny - Si veo a tu mamá/Bad Bunny - Si veo a tu mamá.txt` |
| Bad Bunny | Yo perreo sola | Español | Urbano | 2020 | Dúo | - | `Bad Bunny - Yo perreo sola/Bad Bunny - Yo perreo sola [MULTI].txt` |
| Bad Bunny | Yo perreo sola | Español | Urbano | 2020 | Solo | - | `Bad Bunny - Yo perreo sola/Bad Bunny - Yo perreo sola.txt` |
| Bad Bunny y Jhay Cortez | Dákiti | Español | Urbano | 2020 | Dúo | - | `Bad Bunny y Jhay Cortez - Dákiti/Bad Bunny y Jhay Cortez - Dákiti [MULTI].txt` |
| Bad Bunny y Jhay Cortez | Dákiti | Español | Urbano | 2020 | Solo | - | `Bad Bunny y Jhay Cortez - Dákiti/Bad Bunny y Jhay Cortez - Dákiti.txt` |
| Becky G & Karol G | MAMIII | Español | Reguetón | 2022 | Solo | - | `Becky G & Karol G - MAMIII/Becky G & Karol G - MAMIII.txt` |
| Becky G ft. Bad Bunny | Mayores | Español | Pop | 2017 | Solo | - | `Becky G ft. Bad Bunny - Mayores/Becky G ft. Bad Bunny - Mayores.txt` |
| Becky G ft. Natti Natasha | Sin pijama | Español | Urbano | 2018 | Dúo | - | `Becky G ft. Natti Natasha - Sin pijama/Becky G ft. Natti Natasha - Sin pijama [MULTI].txt` |
| Becky G ft. Natti Natasha | Sin pijama | Español | Urbano | 2018 | Solo | - | `Becky G ft. Natti Natasha - Sin pijama/Becky G ft. Natti Natasha - Sin pijama.txt` |
| Billie Eilish | Bad Guy | English | Indie | 2019 | Solo | - | `Billie Eilish - Bad Guy/Billie Eilish - Bad Guy.txt` |
| Bizarrap & Shakira | Bzrp Music Sessions, Vol. 53 | Español | Electrónica | 2023 | Solo | - | `Bizarrap & Shakira - Bzrp Music Sessions, Vol. 53/Bizarrap & Shakira - Bzrp Music Sessions, Vol. 53.txt` |
| Black Eyed Peas, Shakira | GIRL LIKE ME | English | Electrónica | 2020 | Solo | - | `Black Eyed Peas, Shakira - GIRL LIKE ME/Black Eyed Peas, Shakira - GIRL LIKE ME.txt` |
| Blancanieves | Hi-ho | Español | Banda sonora | 1937 | Solo | UltraStar clásicos Disney | `Blancanieves - Hi-ho/Blancanieves - Hi-ho.txt` |
| Bob Marley | No Woman No Cry | English | Rock | 1976 | Solo | SingStar Party English | `Bob Marley - No Woman No Cry/Bob Marley - No Woman No Cry.txt` |
| Britney Spears | Toxic | English | Pop | 2003 | Solo | - | `Britney Spears - Toxic/Britney Spears - Toxic.txt` |
| Bromas Aparte con Ana Mena | Dama y Vagabundo | Español | Pop | 2016 | Dúo | - | `Bromas Aparte con Ana Mena - Dama y Vagabundo/Bromas Aparte con Ana Mena - Dama y Vagabundo [MULTI].txt` |
| Bromas Aparte con Ana Mena | Dama y Vagabundo | Español | Pop | 2016 | Solo | - | `Bromas Aparte con Ana Mena - Dama y Vagabundo/Bromas Aparte con Ana Mena - Dama y Vagabundo.txt` |
| Burning | ¿Qué hace una chica como tú en un sitio como este? | Español | Rock | 1978 | Solo | SingStar Esp. | `Burning - ¿Qué hace una chica como tú en un sitio como este/Burning - ¿Qué hace una chica como tú en un sitio como este.txt` |
| Cali y El Dandee | No digas nada (Déjà vu) | Español | Pop | 2013 | Solo | Let's Sing 6: Versión Española | `Cali y El Dandee - No digas nada (Déjà vu)/Cali y El Dandee - No digas nada (Déjà vu).txt` |
| Cali y El Dandee | Yo te esperaré | Español | Pop | 2012 | Solo | - | `Cali y El Dandee - Yo te esperaré/Cali y El Dandee - Yo te esperaré.txt` |
| Cali y El Dandee con Juan Magán y Sebastián Yatra | Por fin te encontré | Español | Pop | 2015 | Solo | Let's Sing 9: Versión Española | `Cali y El Dandee con Juan Magán y Sebastián Yatra - Por fin te encontré/Cali y El Dandee con Juan Magán y Sebastián Yatra - Por fin te encontré.txt` |
| Calle 13 | Muerte en Hawaii | Español | Reguetón | 2010 | Solo | - | `Calle 13 - Muerte en Hawaii/Calle 13 - Muerte en Hawaii.txt` |
| Calle 13 | ¡Atrévete, te, te! | Español | Reguetón | 2006 | Solo | - | `Calle 13 - ¡Atrévete, te, te!/Calle 13 - ¡Atrévete, te, te!.txt` |
| Camela | Cuando zarpa el amor | Español | Pop | 2004 | Dúo | SingStar Pop | `Camela - Cuando zarpa el amor/Camela - Cuando zarpa el amor [MULTI].txt` |
| Camela | Cuando zarpa el amor | Español | Pop | 2004 | Solo | SingStar Pop | `Camela - Cuando zarpa el amor/Camela - Cuando zarpa el amor.txt` |
| Camila Cabello feat. Daddy Yankee | Havana (Remix) | Español | Latina | 2017 | Dúo | - | `Camila Cabello feat. Daddy Yankee - Havana (Remix)/Camila Cabello feat. Daddy Yankee - Havana (Remix) [MULTI].txt` |
| Camila Cabello feat. Daddy Yankee | Havana (Remix) | Español | Latina | 2017 | Solo | - | `Camila Cabello feat. Daddy Yankee - Havana (Remix)/Camila Cabello feat. Daddy Yankee - Havana (Remix).txt` |
| Camilo | Favorito | Español | Pop | 2020 | Solo | - | `Camilo - Favorito/Camilo - Favorito.txt` |
| Camilo | Vida de rico | Español | Pop | 2020 | Solo | - | `Camilo - Vida de rico/Camilo - Vida de rico.txt` |
| Camilo Sesto | Vivir así es morir de amor | Español | Pop | 1978 | Solo | SingStar MegaHits | `Camilo Sesto - Vivir así es morir de amor/Camilo Sesto - Vivir así es morir de amor.txt` |
| Campeones: Oliver y Benji | Oliver y Benji | Español | Banda sonora | 1983 | Solo | UltraStar dibujos animados | `Campeones Oliver y Benji - Oliver y Benji/Campeones Oliver y Benji - Oliver y Benji.txt` |
| Carlos Baute | Quien te quiere como yo | Español | Pop | 2010 | Solo | - | `Carlos Baute - Quien te quiere como yo/Carlos Baute - Quien te quiere como yo.txt` |
| Carlos Baute y Marta Sánchez | Colgando en tus manos | Español | Pop | 2008 | Dúo | - | `Carlos Baute y Marta Sánchez - Colgando en tus manos/Carlos Baute y Marta Sánchez - Colgando en tus manos [MULTI].txt` |
| Carlos Baute y Marta Sánchez | Colgando en tus manos | Español | Pop | 2008 | Solo | - | `Carlos Baute y Marta Sánchez - Colgando en tus manos/Carlos Baute y Marta Sánchez - Colgando en tus manos.txt` |
| Carlos Vives y Shakira | La bicicleta | Español | Latina | 2016 | Dúo | - | `Carlos Vives y Shakira - La bicicleta/Carlos Vives y Shakira - La bicicleta [MULTI].txt` |
| Carlos Vives y Shakira | La bicicleta | Español | Latina | 2016 | Solo | - | `Carlos Vives y Shakira - La bicicleta/Carlos Vives y Shakira - La bicicleta.txt` |
| Cecilia | Un ramito de violetas | Español | Pop | 1975 | Solo | - | `Cecilia - Un ramito de violetas/Cecilia - Un ramito de violetas.txt` |
| Celia Cruz | La vida es un carnaval | Español | Latina | 1998 | Solo | - | `Celia Cruz - La vida es un carnaval/Celia Cruz - La vida es un carnaval.txt` |
| Celtas Cortos | 20 de abril | Español | Rock | 1991 | Solo | - | `Celtas Cortos - 20 de abril/Celtas Cortos - 20 de abril.txt` |
| Chayanne | Dejaría todo | Español | Balada | 1998 | Solo | - | `Chayanne - Dejaría todo/Chayanne - Dejaría todo.txt` |
| Chayanne | Torero | Español | Pop rock | 2002 | Solo | - | `Chayanne - Torero/Chayanne - Torero.txt` |
| Chayanne | Y tú te vas | Español | Pop | 2002 | Solo | - | `Chayanne - Y tú te vas/Chayanne - Y tú te vas.txt` |
| Chenoa | Cuando tú vas | Español | Pop | 2002 | Solo | SingStar Latino | `Chenoa - Cuando tú vas/Chenoa - Cuando tú vas.txt` |
| Chino y Nacho con Daddy Yankee | Andas en mi cabeza | Español | Urbano | 2016 | Dúo | - | `Chino y Nacho con Daddy Yankee - Andas en mi cabeza/Chino y Nacho con Daddy Yankee - Andas en mi cabeza [MULTI].txt` |
| Chino y Nacho con Daddy Yankee | Andas en mi cabeza | Español | Urbano | 2016 | Solo | - | `Chino y Nacho con Daddy Yankee - Andas en mi cabeza/Chino y Nacho con Daddy Yankee - Andas en mi cabeza.txt` |
| Chris Brown & Justin Bieber | Next To You | English | Urbano | 2011 | Solo | - | `Chris Brown & Justin Bieber - Next To You/Chris Brown & Justin Bieber - Next To You.txt` |
| Coldplay | A sky full of stars | English | Pop rock | 2014 | Solo | - | `Coldplay - A sky full of stars/Coldplay - A sky full of stars.txt` |
| Coldplay | Clocks | English | Rock | 2000 | Solo | - | `Coldplay - Clocks/Coldplay - Clocks.txt` |
| Coldplay | Fix You | English | Pop | 2005 | Solo | - | `Coldplay - Fix You/Coldplay - Fix You.txt` |
| Coldplay | Paradise | English | Rock | 2011 | Solo | - | `Coldplay - Paradise/Coldplay - Paradise.txt` |
| Coldplay | Speed Of Sound | English | Rock | 2005 | Solo | SingStar Rocks! | `Coldplay - Speed Of Sound/Coldplay - Speed Of Sound.txt` |
| Coldplay | The Scientist | English | Rock | 2001 | Solo | - | `Coldplay - The Scientist/Coldplay - The Scientist.txt` |
| Coldplay | Trouble | English | Pop | 2000 | Solo | - | `Coldplay - Trouble/Coldplay - Trouble.txt` |
| Coldplay | Viva la vida | English | Indie | 2008 | Solo | - | `Coldplay - Viva la vida/Coldplay - Viva la vida.txt` |
| Coldplay | Yellow | English | Indie | 2001 | Solo | - | `Coldplay - Yellow/Coldplay - Yellow.txt` |
| Coti con Paulina Rubio y Julieta Venegas | Nada fue un error | Español | Pop | 2005 | Solo | - | `Coti con Paulina Rubio y Julieta Venegas - Nada fue un error/Coti con Paulina Rubio y Julieta Venegas - Nada fue un error.txt` |
| Cyndi Lauper | Girls Just Wanna Have Fun | English | Pop | 1984 | Solo | SingStar Party English | `Cyndi Lauper - Girls Just Wanna Have Fun/Cyndi Lauper - Girls Just Wanna Have Fun.txt` |
| Daddy Yankee | El ritmo no perdona | Español | Reguetón | 2009 | Solo | - | `Daddy Yankee - El ritmo no perdona/Daddy Yankee - El ritmo no perdona.txt` |
| Daddy Yankee | Ella me levantó | Español | Reguetón | 2007 | Solo | - | `Daddy Yankee - Ella me levantó/Daddy Yankee - Ella me levantó.txt` |
| Daddy Yankee | La despedida | Español | Reguetón | 2010 | Solo | - | `Daddy Yankee - La despedida/Daddy Yankee - La despedida.txt` |
| Daddy Yankee | La nueva y la ex | Español | Reguetón | 2013 | Solo | - | `Daddy Yankee - La nueva y la ex/Daddy Yankee - La nueva y la ex.txt` |
| Daddy Yankee | Limbo | Español | Urbano | 2013 | Solo | - | `Daddy Yankee - Limbo/Daddy Yankee - Limbo.txt` |
| Daddy Yankee | Llamado de emergencia | Español | Reguetón | 2008 | Solo | - | `Daddy Yankee - Llamado de emergencia/Daddy Yankee - Llamado de emergencia.txt` |
| Daddy Yankee | Lo que pasó, pasó | Español | Reguetón | 2004 | Solo | - | `Daddy Yankee - Lo que pasó, pasó/Daddy Yankee - Lo que pasó, pasó.txt` |
| Daddy Yankee | Perros salvajes | Español | Reguetón | 2012 | Solo | - | `Daddy Yankee - Perros salvajes/Daddy Yankee - Perros salvajes.txt` |
| Daddy Yankee | Que tengo que hacer | Español | Reguetón | 2009 | Solo | - | `Daddy Yankee - Que tengo que hacer/Daddy Yankee - Que tengo que hacer.txt` |
| Daddy Yankee & Prince Royce | Ven conmigo | Español | Reguetón | 2011 | Solo | - | `Daddy Yankee & Prince Royce - Ven conmigo/Daddy Yankee & Prince Royce - Ven conmigo.txt` |
| Daddy Yankee con Snow | Con calma | Español | Pop | 2019 | Solo | Let's Sing 12 | `Daddy Yankee con Snow - Con calma/Daddy Yankee con Snow - Con calma.txt` |
| Daddy Yankee ft. Don Omar | Desafío | Español | Reguetón | 2009 | Dúo | - | `Daddy Yankee ft. Don Omar - Desafío/Daddy Yankee ft. Don Omar - Desafío [MULTI].txt` |
| Daddy Yankee ft. Don Omar | Desafío | Español | Reguetón | 2009 | Solo | - | `Daddy Yankee ft. Don Omar - Desafío/Daddy Yankee ft. Don Omar - Desafío.txt` |
| Daddy Yankee ft. J Alvarez | El amante | Español | Reguetón | 2012 | Dúo | - | `Daddy Yankee ft. J Alvarez - El amante/Daddy Yankee ft. J Alvarez - El amante [MULTI].txt` |
| Daddy Yankee ft. J Alvarez | El amante | Español | Reguetón | 2012 | Solo | - | `Daddy Yankee ft. J Alvarez - El amante/Daddy Yankee ft. J Alvarez - El amante.txt` |
| Daddy Yankee y Ozuna | La rompe corazones | Español | Urbano | 2017 | Dúo | - | `Daddy Yankee y Ozuna - La rompe corazones/Daddy Yankee y Ozuna - La rompe corazones [MULTI].txt` |
| Daddy Yankee y Ozuna | La rompe corazones | Español | Urbano | 2017 | Solo | - | `Daddy Yankee y Ozuna - La rompe corazones/Daddy Yankee y Ozuna - La rompe corazones.txt` |
| Danza Invisible | Sabor de amor | Español | Pop | 1988 | Solo | SingStar Esp. | `Danza Invisible - Sabor de amor/Danza Invisible - Sabor de amor.txt` |
| David Bisbal | Ave María | Español | Pop | 2002 | Solo | SingStar Party | `David Bisbal - Ave María/David Bisbal - Ave María.txt` |
| David Bisbal | Bulería | Español | Pop | 2004 | Solo | SingStar Pop | `David Bisbal - Bulería/David Bisbal - Bulería.txt` |
| David Bisbal | Corazón latino | Español | Pop | 2002 | Solo | SingStar OT | `David Bisbal - Corazón latino/David Bisbal - Corazón latino.txt` |
| David Bisbal | Culpable | Español | Pop | 2014 | Solo | - | `David Bisbal - Culpable/David Bisbal - Culpable.txt` |
| David Bisbal | Dígale | Español | Pop | 2002 | Solo | - | `David Bisbal - Dígale/David Bisbal - Dígale.txt` |
| David Bisbal | El burrito sabanero | Español | Villancicos | 2024 | Solo | Ultrastar Navidad | `David Bisbal - El burrito sabanero/David Bisbal - El burrito sabanero.txt` |
| David Bisbal | Esclavo de sus besos | Español | Pop | 2009 | Solo | - | `David Bisbal - Esclavo de sus besos/David Bisbal - Esclavo de sus besos.txt` |
| David Bisbal | Mi princesa | Español | Pop | 2010 | Solo | - | `David Bisbal - Mi princesa/David Bisbal - Mi princesa.txt` |
| David Bisbal | Silencio | Español | Pop | 2006 | Solo | SingStar Latino | `David Bisbal - Silencio/David Bisbal - Silencio.txt` |
| David Bisbal ft. Wisin Y Yandel | Torre de Babel | Español | Reguetón | 2007 | Solo | - | `David Bisbal ft. Wisin Y Yandel - Torre de Babel/David Bisbal ft. Wisin Y Yandel - Torre de Babel.txt` |
| David Bisbal y Aitana | Si tú la quieres | Español | Pop | 2020 | Dúo | - | `David Bisbal y Aitana - Si tú la quieres/David Bisbal y Aitana - Si tú la quieres [MULTI].txt` |
| David Bisbal y Aitana | Si tú la quieres | Español | Pop | 2020 | Solo | - | `David Bisbal y Aitana - Si tú la quieres/David Bisbal y Aitana - Si tú la quieres.txt` |
| David Bustamante y Àlex Casademunt | Dos hombres y un destino | Español | Pop | 2002 | Dúo | SingStar Party | `David Bustamante y Àlex Casademunt - Dos hombres y un destino/David Bustamante y Àlex Casademunt - Dos hombres y un destino [MULTI].txt` |
| David Bustamante y Àlex Casademunt | Dos hombres y un destino | Español | Pop | 2002 | Solo | SingStar Party | `David Bustamante y Àlex Casademunt - Dos hombres y un destino/David Bustamante y Àlex Casademunt - Dos hombres y un destino.txt` |
| David Guetta & Mey | Titanium | Español | Electrónica | 2011 | Solo | - | `David Guetta & Mey - Titanium/David Guetta & Mey - Titanium.txt` |
| David Guetta & Sia | Titanium | English | Electrónica | 2011 | Solo | - | `David Guetta & Sia - Titanium/David Guetta & Sia - Titanium.txt` |
| David Guetta feat. Akon | Sexy Bitch | English | Electrónica | 2009 | Solo | - | `David Guetta feat. Akon - Sexy Bitch/David Guetta feat. Akon - Sexy Bitch.txt` |
| David Guetta feat. Kid Cudi | Memories | English | Electrónica | 2009 | Solo | - | `David Guetta feat. Kid Cudi - Memories/David Guetta feat. Kid Cudi - Memories.txt` |
| David Guetta feat. Rihanna | Who's That Chick? | English | Electrónica | 2010 | Solo | - | `David Guetta feat. Rihanna - Who's That Chick/David Guetta feat. Rihanna - Who's That Chick.txt` |
| David Guetta feat. Usher | Without You | English | Electrónica | 2011 | Solo | - | `David Guetta feat. Usher - Without You/David Guetta feat. Usher - Without You.txt` |
| David Guetta ft. Kelly Rowland | When love takes over | English | Electrónica | 2009 | Solo | - | `David Guetta ft. Kelly Rowland - When love takes over/David Guetta ft. Kelly Rowland - When love takes over.txt` |
| Dinamita pa' los Pollos | Purita dinamita | Español | Rock | 1989 | Solo | SingStar Esp. | `Dinamita pa' los Pollos - Purita dinamita/Dinamita pa' los Pollos - Purita dinamita.txt` |
| DJ Snake, Selena Gomez, Ozuna, Cardi B | Taki Taki | Español | Electrónica | 2018 | Solo | - | `DJ Snake, Selena Gomez, Ozuna, Cardi B - Taki Taki/DJ Snake, Selena Gomez, Ozuna, Cardi B - Taki Taki.txt` |
| Don Omar | Ayer la vi | Español | Reguetón | 2008 | Solo | - | `Don Omar - Ayer la vi/Don Omar - Ayer la vi.txt` |
| Don Omar | Dile | Español | Reggae | 2004 | Solo | - | `Don Omar - Dile/Don Omar - Dile.txt` |
| Don Omar | Hasta que salga el sol | Español | Urbano | 2012 | Solo | - | `Don Omar - Hasta que salga el sol/Don Omar - Hasta que salga el sol.txt` |
| Don Omar | Taboo | Español | Pop | 2011 | Solo | - | `Don Omar - Taboo/Don Omar - Taboo.txt` |
| Don Omar | Virtual diva | Español | Electrónica | 2009 | Solo | - | `Don Omar - Virtual diva/Don Omar - Virtual diva.txt` |
| Don Omar & Lucenzo | Danza Kuduro | Español | Reguetón | 2010 | Solo | - | `Don Omar & Lucenzo - Danza Kuduro/Don Omar & Lucenzo - Danza Kuduro.txt` |
| Duncan Dhu | Cien gaviotas | Español | Rock | 1986 | Solo | SingStar Esp. | `Duncan Dhu - Cien gaviotas/Duncan Dhu - Cien gaviotas.txt` |
| Ejecutivos Agresivos | Mari Pili | Español | Pop | 1980 | Solo | SingStar Esp. | `Ejecutivos Agresivos - Mari Pili/Ejecutivos Agresivos - Mari Pili.txt` |
| El Canto del Loco | A contracorriente | Español | Pop | 2002 | Solo | - | `El Canto del Loco - A contracorriente/El Canto del Loco - A contracorriente.txt` |
| El Canto del Loco | Besos | Español | Rock | 2005 | Solo | SingStar Rocks! | `El Canto del Loco - Besos/El Canto del Loco - Besos.txt` |
| El Canto del Loco | Contigo | Español | Pop rock | 2002 | Solo | - | `El Canto del Loco - Contigo/El Canto del Loco - Contigo.txt` |
| El Canto del Loco | Insoportable | Español | Pop | 2003 | Solo | - | `El Canto del Loco - Insoportable/El Canto del Loco - Insoportable.txt` |
| El Canto del Loco | La madre de José | Español | Pop | 2003 | Solo | - | `El Canto del Loco - La madre de José/El Canto del Loco - La madre de José.txt` |
| El Canto del Loco | Peter Pan | Español | Indie | 2008 | Solo | SS Pop 2009 | `El Canto del Loco - Peter Pan/El Canto del Loco - Peter Pan.txt` |
| El Canto del Loco | Por ti | Español | Pop | 2005 | Solo | - | `El Canto del Loco - Por ti/El Canto del Loco - Por ti.txt` |
| El Canto del Loco | Tal como eres | Español | Rock | 2005 | Dúo | - | `El Canto del Loco - Tal como eres/El Canto del Loco - Tal como eres [MULTI].txt` |
| El Canto del Loco | Tal como eres | Español | Rock | 2005 | Solo | - | `El Canto del Loco - Tal como eres/El Canto del Loco - Tal como eres.txt` |
| El Canto del Loco | Una foto en blanco y negro | Español | Pop | 2003 | Solo | - | `El Canto del Loco - Una foto en blanco y negro/El Canto del Loco - Una foto en blanco y negro.txt` |
| El Canto del Loco | Volver a disfrutar | Español | Pop | 2003 | Solo | - | `El Canto del Loco - Volver a disfrutar/El Canto del Loco - Volver a disfrutar.txt` |
| El Canto del Loco | Volverá | Español | Pop | 2005 | Solo | SingStar Pop Hits | `El Canto del Loco - Volverá/El Canto del Loco - Volverá.txt` |
| El Canto del Loco | Ya nada volverá a ser como antes | Español | Pop | 2003 | Solo | - | `El Canto del Loco - Ya nada volverá a ser como antes/El Canto del Loco - Ya nada volverá a ser como antes.txt` |
| El Canto Del Loco | Zapatillas | Español | Indie | 2005 | Solo | SingStar SP | `El Canto Del Loco - Zapatillas/El Canto Del Loco - Zapatillas.txt` |
| El Canto del Loco y Amaia Montero | Puede ser | Español | Pop | 2002 | Dúo | - | `El Canto del Loco y Amaia Montero - Puede ser/El Canto del Loco y Amaia Montero - Puede ser [MULTI].txt` |
| El Canto del Loco y Amaia Montero | Puede ser | Español | Pop | 2002 | Solo | - | `El Canto del Loco y Amaia Montero - Puede ser/El Canto del Loco y Amaia Montero - Puede ser.txt` |
| El Libro De La Selva | Quiero ser como tú | Español | Banda sonora | 1967 | Solo | SingStar Disney | `El Libro De La Selva - Quiero ser como tú/El Libro De La Selva - Quiero ser como tú.txt` |
| El Rey León | Hakuna matata | Español | Banda sonora | 1994 | Solo | UltraStar clásicos Disney | `El Rey León - Hakuna matata/El Rey León - Hakuna matata.txt` |
| El Rey León | Voy a ser El Rey León | Español | Banda sonora | 1994 | Solo | SingStar Disney | `El Rey León - Voy a ser El Rey León/El Rey León - Voy a ser El Rey León.txt` |
| Enrique Iglesias feat. Zion & Lennox y Descemer Bueno | Súbeme la radio | Español | Latina | 2017 | Dúo | - | `Enrique Iglesias feat. Zion & Lennox y Descemer Bueno - Súbeme la radio/Enrique Iglesias feat. Zion & Lennox y Descemer Bueno - Súbeme la radio [MULTI].txt` |
| Enrique Iglesias feat. Zion & Lennox y Descemer Bueno | Súbeme la radio | Español | Latina | 2017 | Solo | - | `Enrique Iglesias feat. Zion & Lennox y Descemer Bueno - Súbeme la radio/Enrique Iglesias feat. Zion & Lennox y Descemer Bueno - Súbeme la radio.txt` |
| Enrique Iglesias ft. Romeo Santos | Loco | Español | Pop | 2013 | Dúo | - | `Enrique Iglesias ft. Romeo Santos - Loco/Enrique Iglesias ft. Romeo Santos - Loco [MULTI].txt` |
| Enrique Iglesias ft. Romeo Santos | Loco | Español | Pop | 2013 | Solo | - | `Enrique Iglesias ft. Romeo Santos - Loco/Enrique Iglesias ft. Romeo Santos - Loco.txt` |
| Enrique Iglesias ft. Wisin | Duele el corazón | Español | Pop | 2016 | Solo | UltraStar canciones del verano | `Enrique Iglesias ft. Wisin - Duele el corazón/Enrique Iglesias ft. Wisin - Duele el corazón.txt` |
| Enrique Iglesias y Juan Luis Guerra | Cuando me enamoro | Español | Pop rock | 2010 | Solo | - | `Enrique Iglesias y Juan Luis Guerra - Cuando me enamoro/Enrique Iglesias y Juan Luis Guerra - Cuando me enamoro.txt` |
| Enrique Iglesias, Wisin & Yandel | No me digas que no | Español | Reguetón | 2010 | Solo | - | `Enrique Iglesias, Wisin & Yandel - No me digas que no/Enrique Iglesias, Wisin & Yandel - No me digas que no.txt` |
| Estopa | Cacho a cacho | Español | Pop | 1999 | Solo | - | `Estopa - Cacho a cacho/Estopa - Cacho a cacho.txt` |
| Estopa | Como Camarón | Español | Pop rock | 1999 | Solo | - | `Estopa - Como Camarón/Estopa - Como Camarón.txt` |
| Estopa | Cuando amanece | Español | Pop | 2008 | Solo | - | `Estopa - Cuando amanece/Estopa - Cuando amanece.txt` |
| Estopa | El del medio de Los Chichos | Español | Pop | 1999 | Solo | - | `Estopa - El del medio de Los Chichos/Estopa - El del medio de Los Chichos.txt` |
| Estopa | Estopa - Paseo (Cover Audio) | Español | Rumba | 2005 | Solo | - | `Estopa - Estopa - Paseo (Cover Audio)/Estopa - Estopa - Paseo (Cover Audio).txt` |
| Estopa | Fuente de energía | Español | Rock | 2004 | Solo | - | `Estopa - Fuente de energía/Estopa - Fuente de energía.txt` |
| Estopa | Hemicraneal | Español | Rumba | 2008 | Solo | - | `Estopa - Hemicraneal/Estopa - Hemicraneal.txt` |
| Estopa | La raja de tu falda | Español | Pop | 1999 | Solo | SS Pop 2009 | `Estopa - La raja de tu falda/Estopa - La raja de tu falda.txt` |
| Estopa | Nasío pa' la alegría | Español | Rumba | 2001 | Solo | - | `Estopa - Nasío pa' la alegría/Estopa - Nasío pa' la alegría.txt` |
| Estopa | Partiendo la pana | Español | Pop | 2001 | Solo | - | `Estopa - Partiendo la pana/Estopa - Partiendo la pana.txt` |
| Estopa | Tu calorro | Español | Rumba | 1999 | Solo | - | `Estopa - Tu calorro/Estopa - Tu calorro.txt` |
| Estopa | Vacaciones | Español | Rumba | 2005 | Solo | - | `Estopa - Vacaciones/Estopa - Vacaciones.txt` |
| Estopa | Vino tinto | Español | Pop | 2001 | Solo | - | `Estopa - Vino tinto/Estopa - Vino tinto.txt` |
| Estopa y Amaral | Despertar | Español | Pop | 2020 | Dúo | - | `Estopa y Amaral - Despertar/Estopa y Amaral - Despertar [MULTI].txt` |
| Estopa y Amaral | Despertar | Español | Pop | 2020 | Solo | - | `Estopa y Amaral - Despertar/Estopa y Amaral - Despertar.txt` |
| Fei Yu-Ching | Yi Jian Mei | Chinese | Balada | 1983 | Solo | - | `Fei Yu-Ching - Yi Jian Mei/Fei Yu-Ching - Yi Jian Mei.txt` |
| Fito y Fitipaldis | Antes de que cuente diez | Español | Rock | 2009 | Solo | - | `Fito y Fitipaldis - Antes de que cuente diez/Fito y Fitipaldis - Antes de que cuente diez.txt` |
| Fito y Fitipaldis | La casa por el tejado | Español | Rock | 2003 | Solo | SingStar Rocks! | `Fito y Fitipaldis - La casa por el tejado/Fito y Fitipaldis - La casa por el tejado.txt` |
| Fito Y Fitipaldis | Me Equivocaría Otra Vez | Español | Pop | 2006 | Solo | SingStar SP | `Fito Y Fitipaldis - Me Equivocaría Otra Vez/Fito Y Fitipaldis - Me Equivocaría Otra Vez.txt` |
| Fito Y Fitipaldis | Por La Boca Vive El Pez | Español | Pop | 2006 | Solo | SingStar Pop Hits | `Fito Y Fitipaldis - Por La Boca Vive El Pez/Fito Y Fitipaldis - Por La Boca Vive El Pez.txt` |
| Fito y Fitipaldis | Soldadito marinero | Español | Rock | 2003 | Solo | - | `Fito y Fitipaldis - Soldadito marinero/Fito y Fitipaldis - Soldadito marinero.txt` |
| Fito y Fitipaldis | Un buen castigo | Español | Pop | 2003 | Solo | - | `Fito y Fitipaldis - Un buen castigo/Fito y Fitipaldis - Un buen castigo.txt` |
| Fito y Fitipaldis | Viene y va | Español | Pop rock | 2006 | Solo | - | `Fito y Fitipaldis - Viene y va/Fito y Fitipaldis - Viene y va.txt` |
| Gabinete Caligari | El calor del amor en un bar | Español | Pop | 1986 | Solo | SingStar Esp. | `Gabinete Caligari - El calor del amor en un bar/Gabinete Caligari - El calor del amor en un bar.txt` |
| Gente de Zona y Marc Anthony | La gozadera | Español | Latina | 2015 | Dúo | - | `Gente de Zona y Marc Anthony - La gozadera/Gente de Zona y Marc Anthony - La gozadera [MULTI].txt` |
| Gente de Zona y Marc Anthony | La gozadera | Español | Latina | 2015 | Solo | - | `Gente de Zona y Marc Anthony - La gozadera/Gente de Zona y Marc Anthony - La gozadera.txt` |
| Grease (John Travolta & Olivia Newton-John) | You're the One that I Want | English | Banda sonora | 1978 | Dúo | - | `Grease (John Travolta & Olivia Newton-John) - You're the One that I Want/Grease (John Travolta & Olivia Newton-John) - You're the One that I Want [MULTI].txt` |
| Grease (John Travolta & Olivia Newton-John) | You're the One that I Want | English | Banda sonora | 1978 | Solo | - | `Grease (John Travolta & Olivia Newton-John) - You're the One that I Want/Grease (John Travolta & Olivia Newton-John) - You're the One that I Want.txt` |
| Henry Mendez | Mi reina | Español | Electrónica | 2013 | Solo | Let's Sing 6: Versión Española | `Henry Mendez - Mi reina/Henry Mendez - Mi reina.txt` |
| High School Musical | Breaking Free | English | Banda sonora | 2006 | Solo | Disney Sing It | `High School Musical - Breaking Free/High School Musical - Breaking Free.txt` |
| High School Musical | We're All In This Together | English | Banda sonora | 2006 | Solo | Sing It HSM3 | `High School Musical - We're All In This Together/High School Musical - We're All In This Together.txt` |
| Hombres G | Devuélveme A Mi Chica | Español | Pop | 1985 | Solo | SingStar Esp. | `Hombres G - Devuélveme A Mi Chica/Hombres G - Devuélveme A Mi Chica.txt` |
| Hombres G con Dani Martín | ¿Por qué no ser amigos? | Español | Rock | 2004 | Solo | - | `Hombres G con Dani Martín - ¿Por qué no ser amigos/Hombres G con Dani Martín - ¿Por qué no ser amigos.txt` |
| Héroes del Silencio | Entre dos tierras | Español | Pop rock | 1990 | Solo | - | `Héroes del Silencio - Entre dos tierras/Héroes del Silencio - Entre dos tierras.txt` |
| Imagine Dragons | Bad Liar | English | Pop | 2019 | Solo | - | `Imagine Dragons - Bad Liar/Imagine Dragons - Bad Liar.txt` |
| Imagine Dragons | Believer | English | Pop | 2017 | Solo | - | `Imagine Dragons - Believer/Imagine Dragons - Believer.txt` |
| Imagine Dragons | Birds | English | Indie | 2019 | Solo | - | `Imagine Dragons - Birds/Imagine Dragons - Birds.txt` |
| Imagine Dragons | Bleeding Out | English | Indie | 2012 | Solo | - | `Imagine Dragons - Bleeding Out/Imagine Dragons - Bleeding Out.txt` |
| Imagine Dragons | Bones | English | Indie | 2022 | Solo | - | `Imagine Dragons - Bones/Imagine Dragons - Bones.txt` |
| Imagine Dragons | Demons | English | Indie | 2013 | Solo | - | `Imagine Dragons - Demons/Imagine Dragons - Demons.txt` |
| Imagine dragons | Enemy (Arcane opening 2) | English | Rock | 2024 | Solo | - | `Imagine dragons - Enemy (Arcane opening 2)/Imagine dragons - Enemy (Arcane opening 2).txt` |
| Imagine Dragons | It's Time | English | Indie | 2012 | Solo | - | `Imagine Dragons - It's Time/Imagine Dragons - It's Time.txt` |
| Imagine Dragons | Natural | English | Rock | 2018 | Solo | - | `Imagine Dragons - Natural/Imagine Dragons - Natural.txt` |
| Imagine Dragons | On top of the world | English | Indie | 2013 | Solo | - | `Imagine Dragons - On top of the world/Imagine Dragons - On top of the world.txt` |
| Imagine Dragons | Radioactive | English | Indie | 2012 | Solo | - | `Imagine Dragons - Radioactive/Imagine Dragons - Radioactive.txt` |
| Imagine Dragons | Thunder | English | Pop | 2017 | Solo | - | `Imagine Dragons - Thunder/Imagine Dragons - Thunder.txt` |
| Imagine Dragons | Whatever It Takes | English | Pop | 2017 | Solo | - | `Imagine Dragons - Whatever It Takes/Imagine Dragons - Whatever It Takes.txt` |
| Imagine Dragons | Wrecked | English | Pop | 2021 | Solo | - | `Imagine Dragons - Wrecked/Imagine Dragons - Wrecked.txt` |
| Inna ft. Daddy Yankee | More than friends | English | Electrónica | 2013 | Solo | - | `Inna ft. Daddy Yankee - More than friends/Inna ft. Daddy Yankee - More than friends.txt` |
| IZAL | La mujer de verde | Español | Indie | 2012 | Solo | - | `IZAL - La mujer de verde/IZAL - La mujer de verde.txt` |
| J Alvarez | La pregunta | Español | Reguetón | 2011 | Solo | - | `J Alvarez - La pregunta/J Alvarez - La pregunta.txt` |
| J. Balvin | Ginza | Español | Reguetón | 2014 | Solo | - | `J. Balvin - Ginza/J. Balvin - Ginza.txt` |
| Joaquín Sabina | Calle Melancolía | Español | Pop | 1980 | Solo | - | `Joaquín Sabina - Calle Melancolía/Joaquín Sabina - Calle Melancolía.txt` |
| Joaquín Sabina | Por el bulevar de los sueños rotos | Español | Pop | 1994 | Solo | - | `Joaquín Sabina - Por el bulevar de los sueños rotos/Joaquín Sabina - Por el bulevar de los sueños rotos.txt` |
| Joaquín Sabina | Y nos dieron las diez | Español | Urbano | 1992 | Solo | SingStar Latino | `Joaquín Sabina - Y nos dieron las diez/Joaquín Sabina - Y nos dieron las diez.txt` |
| Joaquín Sabina y Joan Manuel Serrat | Contigo | Español | Pop | 2007 | Dúo | - | `Joaquín Sabina y Joan Manuel Serrat - Contigo/Joaquín Sabina y Joan Manuel Serrat - Contigo [MULTI].txt` |
| Joaquín Sabina y Joan Manuel Serrat | Contigo | Español | Pop | 2007 | Solo | - | `Joaquín Sabina y Joan Manuel Serrat - Contigo/Joaquín Sabina y Joan Manuel Serrat - Contigo.txt` |
| Joaquín Sabina y Joan Manuel Serrat | La del pirata cojo | Español | Pop | 2008 | Dúo | - | `Joaquín Sabina y Joan Manuel Serrat - La del pirata cojo/Joaquín Sabina y Joan Manuel Serrat - La del pirata cojo [MULTI].txt` |
| Joaquín Sabina y Joan Manuel Serrat | La del pirata cojo | Español | Pop | 2008 | Solo | - | `Joaquín Sabina y Joan Manuel Serrat - La del pirata cojo/Joaquín Sabina y Joan Manuel Serrat - La del pirata cojo.txt` |
| José Luis Perales | Un velero llamado libertad | Español | Pop | 1979 | Solo | SingStar Cla ES | `José Luis Perales - Un velero llamado libertad/José Luis Perales - Un velero llamado libertad.txt` |
| Juan Luis Guerra | La bilirrubina | Español | Latina | 1991 | Solo | - | `Juan Luis Guerra - La bilirrubina/Juan Luis Guerra - La bilirrubina.txt` |
| Juan Magan | Bailando por ahí | Español | Latina | 2011 | Solo | - | `Juan Magan - Bailando por ahí/Juan Magan - Bailando por ahí.txt` |
| Juan Magan | Ella no sigue modas | Español | Pop | 2011 | Solo | - | `Juan Magan - Ella no sigue modas/Juan Magan - Ella no sigue modas.txt` |
| Juan Magan y Belinda | Te voy a esperar | Español | Electrónica | 2011 | Dúo | - | `Juan Magan y Belinda - Te voy a esperar/Juan Magan y Belinda - Te voy a esperar [MULTI].txt` |
| Juan Magan y Belinda | Te voy a esperar | Español | Electrónica | 2011 | Solo | - | `Juan Magan y Belinda - Te voy a esperar/Juan Magan y Belinda - Te voy a esperar.txt` |
| Juan Magán | Mal de amores | Español | Electrónica | 2013 | Solo | SingStar MegaHits | `Juan Magán - Mal de amores/Juan Magán - Mal de amores.txt` |
| Juan Magán y Gente de Zona | He llorado (como un niño) | Español | Latina | 2015 | Solo | Let's Sing 9: Versión Española | `Juan Magán y Gente de Zona - He llorado (como un niño)/Juan Magán y Gente de Zona - He llorado (como un niño).txt` |
| Juan Magán,Belinda,Manuel Turizo y Snova | Déjate Llevar | Español | Latina | 2017 | Solo | - | `Juan Magán,Belinda,Manuel Turizo y Snova - Déjate Llevar/Juan Magán,Belinda,Manuel Turizo y Snova - Déjate Llevar.txt` |
| Juanes | A Dios le pido | Español | Latina | 2002 | Solo | SingStar | `Juanes - A Dios le pido/Juanes - A Dios le pido.txt` |
| Juanes | La camisa negra | Español | Latina | 2005 | Solo | - | `Juanes - La camisa negra/Juanes - La camisa negra.txt` |
| Juanes | Me enamora | Español | Latina | 2007 | Solo | SingStar SP | `Juanes - Me enamora/Juanes - Me enamora.txt` |
| Juanes | Volverte a ver | Español | Pop | 2004 | Solo | SingStar Latino | `Juanes - Volverte a ver/Juanes - Volverte a ver.txt` |
| Julieta Venegas | Limón Y Sal | Español | Pop | 2006 | Solo | SingStar Latino | `Julieta Venegas - Limón Y Sal/Julieta Venegas - Limón Y Sal.txt` |
| Julio Iglesias | Me olvidé de vivir | Español | Balada | 1978 | Solo | - | `Julio Iglesias - Me olvidé de vivir/Julio Iglesias - Me olvidé de vivir.txt` |
| Julio Iglesias | Soy un truhán, soy un señor | Español | Pop | 1977 | Solo | - | `Julio Iglesias - Soy un truhán, soy un señor/Julio Iglesias - Soy un truhán, soy un señor.txt` |
| Justin Bieber | Sorry | English | Pop | 2015 | Solo | - | `Justin Bieber - Sorry/Justin Bieber - Sorry.txt` |
| Justin Bieber | What do you mean? | English | Pop | 2015 | Solo | - | `Justin Bieber - What do you mean/Justin Bieber - What do you mean.txt` |
| Justin Bieber & Ludacris | Baby | English | Urbano | 2010 | Solo | - | `Justin Bieber & Ludacris - Baby/Justin Bieber & Ludacris - Baby.txt` |
| Karol G y Nicki Minaj | Tusa | Español | Reguetón | 2019 | Solo | - | `Karol G y Nicki Minaj - Tusa/Karol G y Nicki Minaj - Tusa.txt` |
| La Frontera | El límite | Español | Rock | 1989 | Solo | SingStar Esp. | `La Frontera - El límite/La Frontera - El límite.txt` |
| La Guardia | Cuando brille el sol | Español | Pop | 1990 | Solo | SingStar Esp. | `La Guardia - Cuando brille el sol/La Guardia - Cuando brille el sol.txt` |
| La Oreja De Van Gogh | 20 De Enero | Español | Pop | 2003 | Solo | SingStar | `La Oreja De Van Gogh - 20 De Enero/La Oreja De Van Gogh - 20 De Enero.txt` |
| La Oreja de Van Gogh | Cuéntame al oído | Español | Pop | 1998 | Solo | - | `La Oreja de Van Gogh - Cuéntame al oído/La Oreja de Van Gogh - Cuéntame al oído.txt` |
| La Oreja de Van Gogh | El último vals | Español | Pop | 2008 | Solo | SS Pop 2009 | `La Oreja de Van Gogh - El último vals/La Oreja de Van Gogh - El último vals.txt` |
| La Oreja de Van Gogh | Rosas | Español | Rock | 2003 | Solo | SingStar Party | `La Oreja de Van Gogh - Rosas/La Oreja de Van Gogh - Rosas.txt` |
| La Sirenita | Bajo el mar | Español | Banda sonora | 1989 | Solo | SingStar Disney | `La Sirenita - Bajo el mar/La Sirenita - Bajo el mar.txt` |
| Linkin Park | In The End | English | Indie | 2001 | Solo | - | `Linkin Park - In The End/Linkin Park - In The End.txt` |
| Loquillo Y Trogloditas | El rompeolas | Español | Rock | 1989 | Solo | SingStar Esp. | `Loquillo Y Trogloditas - El rompeolas/Loquillo Y Trogloditas - El rompeolas.txt` |
| Los Fabulosos Cadillacs | Matador | Español | Rock | 1993 | Solo | - | `Los Fabulosos Cadillacs - Matador/Los Fabulosos Cadillacs - Matador.txt` |
| Los Manolos | Amigos para siempre | Español | Pop | 1992 | Solo | - | `Los Manolos - Amigos para siempre/Los Manolos - Amigos para siempre.txt` |
| Los Nikis | El imperio contraataca | Español | Rock | 1985 | Solo | SingStar Esp. | `Los Nikis - El imperio contraataca/Los Nikis - El imperio contraataca.txt` |
| Los Rebeldes | Mediterráneo | Español | Rock | 1988 | Solo | SingStar Esp. | `Los Rebeldes - Mediterráneo/Los Rebeldes - Mediterráneo.txt` |
| Los Romeos | Mi vida rosa | Español | Pop | 1990 | Solo | SingStar Esp. | `Los Romeos - Mi vida rosa/Los Romeos - Mi vida rosa.txt` |
| Los Ronaldos | Adiós papá | Español | Rock | 1988 | Solo | SingStar Esp. | `Los Ronaldos - Adiós papá/Los Ronaldos - Adiós papá.txt` |
| Los Secretos | Déjame | Español | Pop | 1981 | Solo | SingStar Esp. | `Los Secretos - Déjame/Los Secretos - Déjame.txt` |
| Luis Fonsi feat. Daddy Yankee | Despacito | Español | Pop | 2017 | Dúo | - | `Luis Fonsi feat. Daddy Yankee - Despacito/Luis Fonsi feat. Daddy Yankee - Despacito [MULTI].txt` |
| Luis Fonsi feat. Daddy Yankee | Despacito | Español | Pop | 2017 | Solo | - | `Luis Fonsi feat. Daddy Yankee - Despacito/Luis Fonsi feat. Daddy Yankee - Despacito.txt` |
| Luis Miguel | Ahora te puedes marchar | Español | Pop | 1987 | Solo | - | `Luis Miguel - Ahora te puedes marchar/Luis Miguel - Ahora te puedes marchar.txt` |
| Luis Miguel | Blanca Navidad | Español | Villancicos | 2006 | Solo | UltraStar Navidad | `Luis Miguel - Blanca Navidad/Luis Miguel - Blanca Navidad.txt` |
| Luis Miguel | La Bikina | Español | Latina | 2000 | Solo | - | `Luis Miguel - La Bikina/Luis Miguel - La Bikina.txt` |
| Luis Miguel | La incondicional | Español | Pop | 1988 | Solo | - | `Luis Miguel - La incondicional/Luis Miguel - La incondicional.txt` |
| Luis Miguel | Noche de paz | Español | Villancicos | 2006 | Solo | Ultrastar Navidad | `Luis Miguel - Noche de paz/Luis Miguel - Noche de paz.txt` |
| Luis Miguel | Por debajo de la mesa | Español | Pop | 1997 | Solo | - | `Luis Miguel - Por debajo de la mesa/Luis Miguel - Por debajo de la mesa.txt` |
| Luis Miguel | Reloj | Español | Pop | 1996 | Solo | - | `Luis Miguel - Reloj/Luis Miguel - Reloj.txt` |
| Luis Miguel | Santa Claus llegó a la ciudad | Español | Villancicos | 2006 | Solo | UltraStar Navidad | `Luis Miguel - Santa Claus llegó a la ciudad/Luis Miguel - Santa Claus llegó a la ciudad.txt` |
| Luis Miguel | Sueña | Español | Banda sonora | 1996 | Solo | - | `Luis Miguel - Sueña/Luis Miguel - Sueña.txt` |
| Lunay, Daddy Yankee, Bad Bunny | Soltera (Remix) | Español | Reguetón | 2019 | Solo | - | `Lunay, Daddy Yankee, Bad Bunny - Soltera (Remix)/Lunay, Daddy Yankee, Bad Bunny - Soltera (Remix).txt` |
| M-Clan | Carolina | Español | Rock | 2001 | Solo | SingStar Party | `M-Clan - Carolina/M-Clan - Carolina.txt` |
| M-Clan | Llamando a la Tierra | Español | Pop | 1999 | Solo | - | `M-Clan - Llamando a la Tierra/M-Clan - Llamando a la Tierra.txt` |
| Maluma | El perdedor | Español | Pop / Reguetón | 2015 | Solo | - | `Maluma - El perdedor/Maluma - El perdedor.txt` |
| Maluma | Felices los 4 | Español | Urbano | 2017 | Solo | - | `Maluma - Felices los 4/Maluma - Felices los 4.txt` |
| Maluma | Hawái | Español | Reguetón | 2020 | Solo | - | `Maluma - Hawái/Maluma - Hawái.txt` |
| Maluma | HP | Español | Urbano | 2019 | Solo | - | `Maluma - HP/Maluma - HP.txt` |
| Manu Chao | Clandestino | Español | Reggae | 1998 | Solo | - | `Manu Chao - Clandestino/Manu Chao - Clandestino.txt` |
| Manu Chao | Me gustas tú | Español | Latina | 2000 | Solo | - | `Manu Chao - Me gustas tú/Manu Chao - Me gustas tú.txt` |
| Maná | Clavado en un bar | Español | Pop | 1997 | Solo | - | `Maná - Clavado en un bar/Maná - Clavado en un bar.txt` |
| Maná | En el muelle de San Blas | Español | Pop | 1997 | Solo | - | `Maná - En el muelle de San Blas/Maná - En el muelle de San Blas.txt` |
| Maná | Labios compartidos | Español | Rock | 2006 | Solo | - | `Maná - Labios compartidos/Maná - Labios compartidos.txt` |
| Maná | Mariposa traicionera | Español | Rock | 2002 | Solo | - | `Maná - Mariposa traicionera/Maná - Mariposa traicionera.txt` |
| Maná | Ojalá pudiera borrarte | Español | Pop | 2006 | Solo | - | `Maná - Ojalá pudiera borrarte/Maná - Ojalá pudiera borrarte.txt` |
| Maná | Rayando el sol | Español | Rock | 1990 | Solo | - | `Maná - Rayando el sol/Maná - Rayando el sol.txt` |
| Maná | Ángel de amor | Español | Pop rock | 2002 | Solo | - | `Maná - Ángel de amor/Maná - Ángel de amor.txt` |
| Maná y Juan Luís Guerra | Bendita tu luz | Español | Latina | 2008 | Solo | - | `Maná y Juan Luís Guerra - Bendita tu luz/Maná y Juan Luís Guerra - Bendita tu luz.txt` |
| Mecano | Hijo de la luna | Español | Pop | 1986 | Solo | SS Mecano | `Mecano - Hijo de la luna/Mecano - Hijo de la luna.txt` |
| Mecano | Hoy no me puedo levantar | Español | Pop | 1981 | Solo | SS Mecano | `Mecano - Hoy no me puedo levantar/Mecano - Hoy no me puedo levantar.txt` |
| Mecano | Un año más | Español | Pop | 1988 | Solo | SingStar Esp. | `Mecano - Un año más/Mecano - Un año más.txt` |
| Melendi | Barbie de extrarradio | Español | Rock | 2010 | Solo | - | `Melendi - Barbie de extrarradio/Melendi - Barbie de extrarradio.txt` |
| Melendi | Caminando por la vida | Español | Pop | 2005 | Solo | SingStar Pop | `Melendi - Caminando por la vida/Melendi - Caminando por la vida.txt` |
| Melendi | Como una vela | Español | Pop rock | 2008 | Solo | - | `Melendi - Como una vela/Melendi - Como una vela.txt` |
| Melendi | Kisiera Yo Saber | Español | Pop | 2006 | Solo | SingStar Pop Hits | `Melendi - Kisiera Yo Saber/Melendi - Kisiera Yo Saber.txt` |
| Melendi | Lágrimas desordenadas | Español | Pop | 2012 | Solo | - | `Melendi - Lágrimas desordenadas/Melendi - Lágrimas desordenadas.txt` |
| Melendi | Me gusta el fútbol | Español | Pop | 2007 | Solo | - | `Melendi - Me gusta el fútbol/Melendi - Me gusta el fútbol.txt` |
| Melendi | Piratas del Bar Caribe | Español | Pop | 2008 | Solo | - | `Melendi - Piratas del Bar Caribe/Melendi - Piratas del Bar Caribe.txt` |
| Melendi | Tu jardín con enanitos | Español | Pop rock | 2012 | Solo | - | `Melendi - Tu jardín con enanitos/Melendi - Tu jardín con enanitos.txt` |
| Melendi | Un violinista en tu tejado | Español | Pop | 2008 | Solo | - | `Melendi - Un violinista en tu tejado/Melendi - Un violinista en tu tejado.txt` |
| Melendi y Ha*Ash | Destino o casualidad | Español | Pop | 2017 | Dúo | - | `Melendi y Ha Ash - Destino o casualidad/Melendi y Ha Ash - Destino o casualidad [MULTI].txt` |
| Melendi y Ha*Ash | Destino o casualidad | Español | Pop | 2017 | Solo | - | `Melendi y Ha Ash - Destino o casualidad/Melendi y Ha Ash - Destino o casualidad.txt` |
| Michael Bublé | It's Beginning to Look a lot Like Christmas (Live) | English | Villancicos | 2011 | Solo | - | `Michael Bublé - It's Beginning to Look a lot Like Christmas (Live)/Michael Bublé - It's Beginning to Look a lot Like Christmas (Live).txt` |
| Michael Bublé | Let It Snow, Let It Snow, Let It Snow (Live) | English | Villancicos | 2003 | Solo | - | `Michael Bublé - Let It Snow, Let It Snow, Let It Snow (Live)/Michael Bublé - Let It Snow, Let It Snow, Let It Snow (Live).txt` |
| Michael Bublé feat. Mariah Carey | All I want for Christmas is you | English | Villancicos | 2013 | Solo | Ultrastar Navidad | `Michael Bublé feat. Mariah Carey - All I want for Christmas is you/Michael Bublé feat. Mariah Carey - All I want for Christmas is you.txt` |
| Michael Jackson | Bad | English | Pop | 1987 | Solo | - | `Michael Jackson - Bad/Michael Jackson - Bad.txt` |
| Michael Jackson | Beat It | English | Pop | 1982 | Solo | - | `Michael Jackson - Beat It/Michael Jackson - Beat It.txt` |
| Michael Jackson | Billie Jean | English | Pop | 1982 | Solo | - | `Michael Jackson - Billie Jean/Michael Jackson - Billie Jean.txt` |
| Michael Jackson | Don't stop 'till you get enough | English | Electrónica | 1979 | Solo | - | `Michael Jackson - Don't stop 'till you get enough/Michael Jackson - Don't stop 'till you get enough.txt` |
| Michael Jackson | Smooth Criminal | English | Pop | 1987 | Solo | - | `Michael Jackson - Smooth Criminal/Michael Jackson - Smooth Criminal.txt` |
| Michael Jackson | Thriller | English | Pop | 1982 | Solo | - | `Michael Jackson - Thriller/Michael Jackson - Thriller.txt` |
| Miguel Bosé | Amante Bandido | Español | Pop | 2003 | Solo | SingStar Party | `Miguel Bosé - Amante Bandido/Miguel Bosé - Amante Bandido.txt` |
| Miguel Bosé | Morenamía | Español | Pop | 2001 | Solo | SingStar Latino | `Miguel Bosé - Morenamía/Miguel Bosé - Morenamía.txt` |
| Modestia Aparte | Es por tu amor | Español | Rock | 1990 | Solo | SingStar Esp. | `Modestia Aparte - Es por tu amor/Modestia Aparte - Es por tu amor.txt` |
| Mägo de Oz | Fiesta pagana | Español | Rock | 2000 | Solo | - | `Mägo de Oz - Fiesta pagana/Mägo de Oz - Fiesta pagana.txt` |
| Mägo de Oz | La rosa de los vientos | Español | Rock | 2003 | Solo | - | `Mägo de Oz - La rosa de los vientos/Mägo de Oz - La rosa de los vientos.txt` |
| Mägo de Oz | Molinos de viento | Español | Rock | 1997 | Solo | - | `Mägo de Oz - Molinos de viento/Mägo de Oz - Molinos de viento.txt` |
| Nacha Pop | Vístete | Español | Rock | 1987 | Solo | SingStar Esp. | `Nacha Pop - Vístete/Nacha Pop - Vístete.txt` |
| Natasha Bedingfield | Unwritten | English | Pop rock | 2004 | Solo | - | `Natasha Bedingfield - Unwritten/Natasha Bedingfield - Unwritten.txt` |
| Nicky Jam | Hasta el amanecer | Español | Urbano | 2016 | Solo | Let's Sing 9: Versión Española | `Nicky Jam - Hasta el amanecer/Nicky Jam - Hasta el amanecer.txt` |
| Nicky Jam | Travesuras | Español | Reguetón | 2014 | Solo | - | `Nicky Jam - Travesuras/Nicky Jam - Travesuras.txt` |
| Nicky Jam Ft. Ñejo | Voy a beber | Español | Reguetón | 2013 | Solo | - | `Nicky Jam Ft. Ñejo - Voy a beber/Nicky Jam Ft. Ñejo - Voy a beber.txt` |
| Nicky Jam y Enrique Iglesias | El perdón | Español | Latina | 2015 | Dúo | - | `Nicky Jam y Enrique Iglesias - El perdón/Nicky Jam y Enrique Iglesias - El perdón [MULTI].txt` |
| Nicky Jam y Enrique Iglesias | El perdón | Español | Latina | 2015 | Solo | - | `Nicky Jam y Enrique Iglesias - El perdón/Nicky Jam y Enrique Iglesias - El perdón.txt` |
| Nicky Jam y Ozuna | Te robaré | Español | Reguetón | 2019 | Dúo | - | `Nicky Jam y Ozuna - Te robaré/Nicky Jam y Ozuna - Te robaré [MULTI].txt` |
| Nicky Jam y Ozuna | Te robaré | Español | Reguetón | 2019 | Solo | - | `Nicky Jam y Ozuna - Te robaré/Nicky Jam y Ozuna - Te robaré.txt` |
| Nino Bravo | Libre | Español | Pop | 1972 | Solo | - | `Nino Bravo - Libre/Nino Bravo - Libre.txt` |
| Nino Bravo | Noelia | Español | Pop | 1972 | Solo | - | `Nino Bravo - Noelia/Nino Bravo - Noelia.txt` |
| Nino Bravo | Puerta de amor | Español | Pop | 1972 | Solo | - | `Nino Bravo - Puerta de amor/Nino Bravo - Puerta de amor.txt` |
| Nino Bravo | Te quiero, te quiero | Español | Pop | 1969 | Solo | SingStar Cla ES | `Nino Bravo - Te quiero, te quiero/Nino Bravo - Te quiero, te quiero.txt` |
| Nino Bravo | Un beso y una flor | Español | Pop | 1972 | Solo | SingStar Party | `Nino Bravo - Un beso y una flor/Nino Bravo - Un beso y una flor.txt` |
| Oasis | Wonderwall | English | Indie | 1995 | Solo | - | `Oasis - Wonderwall/Oasis - Wonderwall.txt` |
| Olé Olé | No controles | Español | Pop | 1983 | Solo | SingStar Esp. | `Olé Olé - No controles/Olé Olé - No controles.txt` |
| Operación Temazo 3 | Paja en los congelados | Español | Urbano | 2025 | Solo | - | `Operación Temazo 3 - Paja en los congelados/Operación Temazo 3 - Paja en los congelados.txt` |
| Ozuna | Dile que tú me quieres | Español | Reguetón | 2017 | Solo | - | `Ozuna - Dile que tú me quieres/Ozuna - Dile que tú me quieres.txt` |
| Ozuna | Se preparó | Español | Reguetón | 2017 | Solo | - | `Ozuna - Se preparó/Ozuna - Se preparó.txt` |
| Ozuna | Si no te quiere | Español | Reguetón | 2017 | Solo | - | `Ozuna - Si no te quiere/Ozuna - Si no te quiere.txt` |
| Ozuna | Síguelo bailando | Español | Reguetón | 2017 | Solo | - | `Ozuna - Síguelo bailando/Ozuna - Síguelo bailando.txt` |
| Ozuna y Romeo Santos | El farsante (Remix) | Español | Reguetón | 2018 | Dúo | - | `Ozuna y Romeo Santos - El farsante (Remix)/Ozuna y Romeo Santos - El farsante (Remix) [MULTI].txt` |
| Ozuna y Romeo Santos | El farsante (Remix) | Español | Reguetón | 2018 | Solo | - | `Ozuna y Romeo Santos - El farsante (Remix)/Ozuna y Romeo Santos - El farsante (Remix).txt` |
| Pablo Alborán | Solamente tú | Español | Pop | 2010 | Solo | - | `Pablo Alborán - Solamente tú/Pablo Alborán - Solamente tú.txt` |
| Paulina Rubio | Causa y efecto | Español | Pop | 2009 | Solo | - | `Paulina Rubio - Causa y efecto/Paulina Rubio - Causa y efecto.txt` |
| Paulina Rubio | Ni una sola palabra | Español | Pop | 2006 | Solo | - | `Paulina Rubio - Ni una sola palabra/Paulina Rubio - Ni una sola palabra.txt` |
| Paulina Rubio | Y yo sigo aquí | Español | Pop | 2000 | Solo | SingStar Latino | `Paulina Rubio - Y yo sigo aquí/Paulina Rubio - Y yo sigo aquí.txt` |
| Pereza | Estrella polar | Español | Pop | 2007 | Solo | - | `Pereza - Estrella polar/Pereza - Estrella polar.txt` |
| Pereza | Lady Madrid | Español | Pop | 2009 | Solo | - | `Pereza - Lady Madrid/Pereza - Lady Madrid.txt` |
| Pereza | Princesas | Español | Pop | 2005 | Solo | - | `Pereza - Princesas/Pereza - Princesas.txt` |
| Pereza | Todo | Español | Pop | 2005 | Solo | - | `Pereza - Todo/Pereza - Todo.txt` |
| Pignoise | Te Entiendo | Español | Pop | 2006 | Solo | SingStar Pop Hits | `Pignoise - Te Entiendo/Pignoise - Te Entiendo.txt` |
| Pignoise con Melendi | Estoy enfermo | Español | Rock | 2009 | Solo | - | `Pignoise con Melendi - Estoy enfermo/Pignoise con Melendi - Estoy enfermo.txt` |
| Pimpinela | Olvídame y pega la vuelta | Español | Pop | 1984 | Dúo | SingStar Cla ES | `Pimpinela - Olvídame y pega la vuelta/Pimpinela - Olvídame y pega la vuelta [MULTI].txt` |
| Pimpinela | Olvídame y pega la vuelta | Español | Pop | 1984 | Solo | SingStar Cla ES | `Pimpinela - Olvídame y pega la vuelta/Pimpinela - Olvídame y pega la vuelta.txt` |
| Pitbull | I Know You Want Me (Calle Ocho) | Español | Urbano | 2009 | Solo | - | `Pitbull - I Know You Want Me (Calle Ocho)/Pitbull - I Know You Want Me (Calle Ocho).txt` |
| Pitbull & Christina Aguilera | Feel This Moment | English | Pop | 2013 | Solo | - | `Pitbull & Christina Aguilera - Feel This Moment/Pitbull & Christina Aguilera - Feel This Moment.txt` |
| Pitbull & J Balvin feat. Camila Cabello | Hey Ma (Spanish Version) | Español | Latina | 2017 | Dúo | - | `Pitbull & J Balvin feat. Camila Cabello - Hey Ma (Spanish Version)/Pitbull & J Balvin feat. Camila Cabello - Hey Ma (Spanish Version) [MULTI].txt` |
| Pitbull & J Balvin feat. Camila Cabello | Hey Ma (Spanish Version) | Español | Latina | 2017 | Solo | - | `Pitbull & J Balvin feat. Camila Cabello - Hey Ma (Spanish Version)/Pitbull & J Balvin feat. Camila Cabello - Hey Ma (Spanish Version).txt` |
| Pitbull ft. TJR | Don't Stop The Party | English | Electrónica | 2012 | Solo | - | `Pitbull ft. TJR - Don't Stop The Party/Pitbull ft. TJR - Don't Stop The Party.txt` |
| Polanski y el Ardor | Ataque preventivo de la URSS | Español | Rock | 1982 | Solo | SingStar Esp. | `Polanski y el Ardor - Ataque preventivo de la URSS/Polanski y el Ardor - Ataque preventivo de la URSS.txt` |
| Prince Royce | Darte un beso | Español | Latina | 2013 | Solo | - | `Prince Royce - Darte un beso/Prince Royce - Darte un beso.txt` |
| Prince Royce feat. Shakira | Deja vu | Español | Latina | 2017 | Dúo | - | `Prince Royce feat. Shakira - Deja vu/Prince Royce feat. Shakira - Deja vu [MULTI].txt` |
| Prince Royce feat. Shakira | Deja vu | Español | Latina | 2017 | Solo | - | `Prince Royce feat. Shakira - Deja vu/Prince Royce feat. Shakira - Deja vu.txt` |
| Pulcino Pio | El Pollito Pío | Español | Banda sonora | 2012 | Solo | UltraStar humor | `Pulcino Pio - El Pollito Pío/Pulcino Pio - El Pollito Pío.txt` |
| Queen | Bohemian Rhapsody | English | Rock | 1975 | Solo | SingStar Queen | `Queen - Bohemian Rhapsody/Queen - Bohemian Rhapsody.txt` |
| Queen | I Want to Break Free | English | Rock | 1984 | Solo | SingStar Queen | `Queen - I Want to Break Free/Queen - I Want to Break Free.txt` |
| Rammstein | Amerika | German | Metal | 2004 | Solo | - | `Rammstein - Amerika/Rammstein - Amerika.txt` |
| Rammstein | Du Hast | German | Metal | 1997 | Solo | Rock Band 3 | `Rammstein - Du Hast/Rammstein - Du Hast.txt` |
| Raphael | Mi gran noche | Español | Balada | 1968 | Solo | - | `Raphael - Mi gran noche/Raphael - Mi gran noche.txt` |
| Raphael | Yo soy aquél | Español | Latina | 1966 | Solo | - | `Raphael - Yo soy aquél/Raphael - Yo soy aquél.txt` |
| Reik ft. Maluma | Amigos con derechos | Español | Pop | 2018 | Dúo | - | `Reik ft. Maluma - Amigos con derechos/Reik ft. Maluma - Amigos con derechos [MULTI].txt` |
| Reik ft. Maluma | Amigos con derechos | Español | Pop | 2018 | Solo | - | `Reik ft. Maluma - Amigos con derechos/Reik ft. Maluma - Amigos con derechos.txt` |
| Ricky Martin | Livin' la vida loca | Español | Rock | 1999 | Solo | SingStar | `Ricky Martin - Livin' la vida loca/Ricky Martin - Livin' la vida loca.txt` |
| Ricky Martin y Maluma | Vente pa'ca | Español | Urbano | 2016 | Dúo | - | `Ricky Martin y Maluma - Vente pa'ca/Ricky Martin y Maluma - Vente pa'ca [MULTI].txt` |
| Ricky Martin y Maluma | Vente pa'ca | Español | Urbano | 2016 | Solo | - | `Ricky Martin y Maluma - Vente pa'ca/Ricky Martin y Maluma - Vente pa'ca.txt` |
| RKM & Ken-Y | Te regalo amores | Español | Reguetón | 2008 | Solo | - | `RKM & Ken-Y - Te regalo amores/RKM & Ken-Y - Te regalo amores.txt` |
| Rocío Jurado | Como una ola | Español | Pop | 1981 | Solo | SingStar Cla ES | `Rocío Jurado - Como una ola/Rocío Jurado - Como una ola.txt` |
| Romeo Santos | Eres mía | Español | Latina | 2014 | Solo | - | `Romeo Santos - Eres mía/Romeo Santos - Eres mía.txt` |
| Romeo Santos | Propuesta indecente | Español | Latina | 2013 | Solo | - | `Romeo Santos - Propuesta indecente/Romeo Santos - Propuesta indecente.txt` |
| Romeo Santos Ft. Usher | Promise | Español | Latina | 2011 | Dúo | - | `Romeo Santos Ft. Usher - Promise/Romeo Santos Ft. Usher - Promise [MULTI].txt` |
| Romeo Santos Ft. Usher | Promise | Español | Latina | 2011 | Solo | - | `Romeo Santos Ft. Usher - Promise/Romeo Santos Ft. Usher - Promise.txt` |
| ROSALÍA | MALAMENTE (Cap.1 Augurio) | Español | Pop | 2018 | Solo | - | `ROSALÍA - MALAMENTE (Cap.1 Augurio)/ROSALÍA - MALAMENTE (Cap.1 Augurio).txt` |
| ROSALÍA | PIENSO EN TU MIRÁ (Cap.3 Celos) | Español | Pop | 2018 | Solo | - | `ROSALÍA - PIENSO EN TU MIRÁ (Cap.3 Celos)/ROSALÍA - PIENSO EN TU MIRÁ (Cap.3 Celos).txt` |
| ROSALÍA feat. J Balvin & El Guincho | Con altura | Español | Pop | 2019 | Solo | - | `ROSALÍA feat. J Balvin & El Guincho - Con altura/ROSALÍA feat. J Balvin & El Guincho - Con altura.txt` |
| Rosendo | Loco por incordiar | Español | Pop | 1985 | Solo | SingStar Esp. | `Rosendo - Loco por incordiar/Rosendo - Loco por incordiar.txt` |
| Sebastián Yatra | Devuélveme el corazón | Español | Pop | 2018 | Solo | - | `Sebastián Yatra - Devuélveme el corazón/Sebastián Yatra - Devuélveme el corazón.txt` |
| Sebastián Yatra, Reik | Un año | Español | Pop | 2019 | Solo | - | `Sebastián Yatra, Reik - Un año/Sebastián Yatra, Reik - Un año.txt` |
| Second | Nivel inexperto | Español | Indie | 2015 | Solo | - | `Second - Nivel inexperto/Second - Nivel inexperto.txt` |
| Shakira | Ciega, sordomuda | Español | Pop | 1998 | Solo | - | `Shakira - Ciega, sordomuda/Shakira - Ciega, sordomuda.txt` |
| Shakira | Gitana | Español | Pop | 2010 | Solo | - | `Shakira - Gitana/Shakira - Gitana.txt` |
| Shakira | Loba | Español | Pop | 2009 | Solo | - | `Shakira - Loba/Shakira - Loba.txt` |
| Shakira | Me enamoré | Español | Pop | 2017 | Solo | - | `Shakira - Me enamoré/Shakira - Me enamoré.txt` |
| Shakira & Pitbull | Rabiosa | English | Pop | 2011 | Solo | - | `Shakira & Pitbull - Rabiosa/Shakira & Pitbull - Rabiosa.txt` |
| Shakira ft. Freshlyground | Waka waka (Esto es África) | Español | Pop | 2010 | Solo | - | `Shakira ft. Freshlyground - Waka waka (Esto es África)/Shakira ft. Freshlyground - Waka waka (Esto es África).txt` |
| Shakira y Alejandro Sanz | La tortura | Español | Pop | 2005 | Dúo | - | `Shakira y Alejandro Sanz - La tortura/Shakira y Alejandro Sanz - La tortura [MULTI].txt` |
| Shakira y Alejandro Sanz | La tortura | Español | Pop | 2005 | Solo | - | `Shakira y Alejandro Sanz - La tortura/Shakira y Alejandro Sanz - La tortura.txt` |
| Shakira y Maluma | Chantaje | Español | Latina | 2016 | Dúo | - | `Shakira y Maluma - Chantaje/Shakira y Maluma - Chantaje [MULTI].txt` |
| Shakira y Maluma | Chantaje | Español | Latina | 2016 | Solo | - | `Shakira y Maluma - Chantaje/Shakira y Maluma - Chantaje.txt` |
| Shinova | Berlín | Español | Indie | 2024 | Solo | - | `Shinova - Berlín/Shinova - Berlín.txt` |
| Shinova | Cartas De Navegación | Español | Indie | 2018 | Solo | - | `Shinova - Cartas De Navegación/Shinova - Cartas De Navegación.txt` |
| Shinova | La Sonrisa Intacta | Español | Indie | 2021 | Solo | - | `Shinova - La Sonrisa Intacta/Shinova - La Sonrisa Intacta.txt` |
| Shinova | Te debo una Cancion | Español | Indie | 2020 | Solo | - | `Shinova - Te debo una Cancion/Shinova - Te debo una Cancion.txt` |
| Siloé | Si me necesitas, llámame | Español | Indie | 2023 | Solo | - | `Siloé - Si me necesitas, llámame/Siloé - Si me necesitas, llámame.txt` |
| Siloé | Todos los besos | Español | Indie | 2023 | Solo | - | `Siloé - Todos los besos/Siloé - Todos los besos.txt` |
| Simple Plan | Summer Paradise | French | Pop | 2012 | Solo | - | `Simple Plan - Summer Paradise/Simple Plan - Summer Paradise.txt` |
| Simple Plan | Welcome To My Life | English | Pop | 2004 | Solo | - | `Simple Plan - Welcome To My Life/Simple Plan - Welcome To My Life.txt` |
| Ska-P | Cannabis | Español | Pop | 1996 | Solo | - | `Ska-P - Cannabis/Ska-P - Cannabis.txt` |
| Ska-P | El gato López | Español | Rock | 1996 | Solo | - | `Ska-P - El gato López/Ska-P - El gato López.txt` |
| Ska-P | El vals del obrero | Español | Rock | 1996 | Solo | - | `Ska-P - El vals del obrero/Ska-P - El vals del obrero.txt` |
| Ska-P | Niño soldado | Español | Rock | 2002 | Solo | - | `Ska-P - Niño soldado/Ska-P - Niño soldado.txt` |
| Tam Tam Go | Manuel Raquel | Español | Pop | 1988 | Solo | SingStar Esp. | `Tam Tam Go - Manuel Raquel/Tam Tam Go - Manuel Raquel.txt` |
| Taylor Swift | Blank Space | English | Pop | 2014 | Solo | - | `Taylor Swift - Blank Space/Taylor Swift - Blank Space.txt` |
| Taylor Swift | I Knew You Were Trouble | English | Pop | 2012 | Solo | - | `Taylor Swift - I Knew You Were Trouble/Taylor Swift - I Knew You Were Trouble.txt` |
| Taylor Swift | Love Story | English | Pop | 2008 | Solo | Band Hero | `Taylor Swift - Love Story/Taylor Swift - Love Story.txt` |
| Taylor Swift | Shake It Off | English | Pop | 2014 | Solo | - | `Taylor Swift - Shake It Off/Taylor Swift - Shake It Off.txt` |
| Taylor Swift | We Are Never Ever Getting Back Together | English | Pop | 2012 | Solo | - | `Taylor Swift - We Are Never Ever Getting Back Together/Taylor Swift - We Are Never Ever Getting Back Together.txt` |
| Taylor Swift | You Belong With Me | English | Pop | 2008 | Solo | Band Hero | `Taylor Swift - You Belong With Me/Taylor Swift - You Belong With Me.txt` |
| Thalía | Arrasando | Español | Pop | 2000 | Solo | - | `Thalía - Arrasando/Thalía - Arrasando.txt` |
| Thalía | ¿A quién le importa? | Español | Latina | 2002 | Solo | - | `Thalía - ¿A quién le importa/Thalía - ¿A quién le importa.txt` |
| Thalía ft. Natti Natasha | No me acuerdo | Español | Pop | 2018 | Dúo | - | `Thalía ft. Natti Natasha - No me acuerdo/Thalía ft. Natti Natasha - No me acuerdo [MULTI].txt` |
| Thalía ft. Natti Natasha | No me acuerdo | Español | Pop | 2018 | Solo | - | `Thalía ft. Natti Natasha - No me acuerdo/Thalía ft. Natti Natasha - No me acuerdo.txt` |
| The Killers | Mr. Brightside | English | Indie | 2004 | Solo | Rock Band Store 2008 Vol. 4 | `The Killers - Mr. Brightside/The Killers - Mr. Brightside.txt` |
| The Police | Every Breath You Take | English | Pop | 1983 | Solo | SingStar Party | `The Police - Every Breath You Take/The Police - Every Breath You Take.txt` |
| The Refrescos | Aquí no hay playa | Español | Pop | 1989 | Solo | SingStar Esp. | `The Refrescos - Aquí no hay playa/The Refrescos - Aquí no hay playa.txt` |
| The Weeknd | Blinding Lights | English | Pop | 2019 | Solo | - | `The Weeknd - Blinding Lights/The Weeknd - Blinding Lights.txt` |
| The Weeknd | Save your tears | English | Pop | 2020 | Solo | - | `The Weeknd - Save your tears/The Weeknd - Save your tears.txt` |
| The Weeknd ft. Daft Punk | I feel it coming | English | Urbano | 2016 | Solo | - | `The Weeknd ft. Daft Punk - I feel it coming/The Weeknd ft. Daft Punk - I feel it coming.txt` |
| The Weeknd ft. Daft Punk | Starboy | English | Urbano | 2016 | Solo | - | `The Weeknd ft. Daft Punk - Starboy/The Weeknd ft. Daft Punk - Starboy.txt` |
| Tino Casal | Embrujada | Español | Pop | 1983 | Solo | SingStar Esp. | `Tino Casal - Embrujada/Tino Casal - Embrujada.txt` |
| Toreros Muertos | Mi agüita amarilla | Español | Rock | 1986 | Solo | SingStar Esp. | `Toreros Muertos - Mi agüita amarilla/Toreros Muertos - Mi agüita amarilla.txt` |
| Villancicos | Ande, ande, ande | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Ande, ande, ande/Villancicos - Ande, ande, ande.txt` |
| Villancicos | Arre, borriquito | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Arre, borriquito/Villancicos - Arre, borriquito.txt` |
| Villancicos | Ay del chiquirritín | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Ay del chiquirritín/Villancicos - Ay del chiquirritín.txt` |
| Villancicos | Campana sobre campana | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Campana sobre campana/Villancicos - Campana sobre campana.txt` |
| Villancicos | El burrito sabanero | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - El burrito sabanero/Villancicos - El burrito sabanero.txt` |
| Villancicos | Fum, fum, fum | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Fum, fum, fum/Villancicos - Fum, fum, fum.txt` |
| Villancicos | Hacia Belén | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Hacia Belén/Villancicos - Hacia Belén.txt` |
| Villancicos | Los peces en el río | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Los peces en el río/Villancicos - Los peces en el río.txt` |
| Villancicos | Noche de paz | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Noche de paz/Villancicos - Noche de paz.txt` |
| Villancicos | Ya viene la vieja | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Ya viene la vieja/Villancicos - Ya viene la vieja.txt` |
| Villancicos | Ya vienen los Reyes Magos | Español | Villancicos | - | Solo | UltraStar Navidad | `Villancicos - Ya vienen los Reyes Magos/Villancicos - Ya vienen los Reyes Magos.txt` |
| Viva Suecia | El bien | Español | Indie | 2022 | Solo | - | `Viva Suecia - El bien/Viva Suecia - El bien.txt` |
| Wisin & Yandel | Estoy enamorado | Español | Reguetón | 2010 | Solo | - | `Wisin & Yandel - Estoy enamorado/Wisin & Yandel - Estoy enamorado.txt` |
| Wisin & Yandel | Mírala bien | Español | Reguetón | 2005 | Solo | - | `Wisin & Yandel - Mírala bien/Wisin & Yandel - Mírala bien.txt` |
| Wisin & Yandel | Zun, zun rompiendo caderas | Español | Reguetón | 2010 | Solo | - | `Wisin & Yandel - Zun, zun rompiendo caderas/Wisin & Yandel - Zun, zun rompiendo caderas.txt` |
| Wisin & Yandel Ft. Aventura | Noche de sexo | Español | Reguetón | 2005 | Solo | - | `Wisin & Yandel Ft. Aventura - Noche de sexo/Wisin & Yandel Ft. Aventura - Noche de sexo.txt` |
| Wisin & Yandel ft. Chris Brown & T-Pain | Algo me gusta de ti | Español | Urbano | 2012 | Solo | - | `Wisin & Yandel ft. Chris Brown & T-Pain - Algo me gusta de ti/Wisin & Yandel ft. Chris Brown & T-Pain - Algo me gusta de ti.txt` |
| Wisin ft. Ricky Martin & Jennifer Lopez | Adrenalina | Español | Urbano | 2014 | Solo | - | `Wisin ft. Ricky Martin & Jennifer Lopez - Adrenalina/Wisin ft. Ricky Martin & Jennifer Lopez - Adrenalina.txt` |
| Wisin y Carlos Vives ft. Daddy Yankee | Nota de amor | Español | Reguetón | 2015 | Dúo | - | `Wisin y Carlos Vives ft. Daddy Yankee - Nota de amor/Wisin y Carlos Vives ft. Daddy Yankee - Nota de amor [MULTI].txt` |
| Wisin y Carlos Vives ft. Daddy Yankee | Nota de amor | Español | Reguetón | 2015 | Solo | - | `Wisin y Carlos Vives ft. Daddy Yankee - Nota de amor/Wisin y Carlos Vives ft. Daddy Yankee - Nota de amor.txt` |
| Wisin y Ozuna | Escápate Conmigo | Español | Urbano | 2017 | Dúo | - | `Wisin y Ozuna - Escápate Conmigo/Wisin y Ozuna - Escápate Conmigo [MULTI].txt` |
| Wisin y Ozuna | Escápate Conmigo | Español | Urbano | 2017 | Solo | - | `Wisin y Ozuna - Escápate Conmigo/Wisin y Ozuna - Escápate Conmigo.txt` |
| Zombies | Groenlandia | Español | Rock | 1980 | Solo | SingStar Esp. | `Zombies - Groenlandia/Zombies - Groenlandia.txt` |
| Zzoilo y Aitana | Mon amour | Español | Pop / Urbano | 2021 | Dúo | - | `Zzoilo y Aitana - Mon amour/Zzoilo y Aitana - Mon amour [MULTI].txt` |
| Zzoilo y Aitana | Mon amour | Español | Pop / Urbano | 2021 | Solo | - | `Zzoilo y Aitana - Mon amour/Zzoilo y Aitana - Mon amour.txt` |
