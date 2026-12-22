# German dance terms: what German-speaking communities write

Research for the review of the German translation (`app/lib/l10n/app_de.arb`),
done on 22 December 2026 by an agent session. It records what German-speaking
contra, English country and square dance groups call roles, figures and the
parts of an evening on their own pages, so that the translation follows usage
and invents nothing.

Every quotation below was copied from the page or PDF named, fetched on that
date. Quotations are short and given as evidence of usage; spelling is the
source's own. Counts such as "28 hosts" come from searching the fetched text of
about 95 square dance club sites for the word, and are lower bounds.

**Limits.** This is what could be reached, not a systematic sample. Most German
writing about contra comes from clubs and callers in the square dance
associations (EAASDC, ECTA), and one of the main glossaries dates from
1997–2006. The newer contra series in Karlsruhe and Graz publish mostly in
English. The official German CALLERLAB definitions could not be fetched. The
German Wikipedia articles were read but are not counted as community usage: one
is marked as lacking sources and reads as a translation of the English article.

**Who decided what.** The choice of *du*, *callen*, *Schlag*/*Takt*, *Slot*,
*Pause*, *Niveau* and *Formation* is pinned in `tools/ci/i18n_glossary.json`
and `app/test/l10n/translation_terms_test.dart` and predates this note. Where
the "In the app" column says "agent's call", the session that wrote this note
chose it and a native speaker has not confirmed it.

## Sources

| Id | Source | Who |
| --- | --- | --- |
| C1 | <https://ecta.de/wp-content/uploads/2016/04/ContraDictionary%C3%9Cberarbeitung2006-11.pdf> | "CONTRA / COUNTRY – Begriffe und Wörter, Aufstellungen, Formationen, Tanzfiguren", Volkmar Griepentrog 1997, 3rd edition 2006, ECTA Contra Council |
| C2 | <https://eaasdc.eu/contradance> (German version) | EAASDC, the European association of square dance clubs |
| C3 | <https://starpromenaders.de/wir-tanzen-contra-dance/>, <https://starpromenaders.de/caller/> | Star Promenaders Markkleeberg |
| C4 | <https://contra-dancers-hohenlohe.jimdofree.com/> | Contra Dancers Hohenlohe, Öhringen |
| C5 | <https://www.aixtreme-squares-aachen.de/contra-dance.html> | AixtremeSquares Aachen |
| C6 | <https://contradance-ka.wixsite.com/home-deu> | Karlsruhe Contra Dance |
| C7 | <https://contradance.at/de/faq> | Contra Dance Graz; reads as a translation of its English page |
| C8 | <https://folkdancedietlikon.ch/de/barndance/barndance.html> | Verein Internationale Volkstänze Dietlikon |
| C9 | <https://eaasdc.eu/eu/fileadmin/eaasdc2/bulletin/2013/b1308p05644.pdf> | EAASDC Bulletin, August 2013, Ulla Stern on contra |
| C10 | <https://ecta.de/de/abteilung/contra-council/> | ECTA Contra Council |
| E1 | <https://www.englische-taenze.de/> and the dance booklets linked from it | Ronald and Brita Harriers, "Englische Tänze" |
| E2 | <http://www.ricardahennig.de/kurse.html> | Ricarda Hennig, dance leader, Lübeck |
| E3 | <https://ohher.de/sonstige/Tanzbuch.pdf> | Oliver H. Herde, Berlin, "Das Tanzbuch"; openly prefers German names |
| E4 | <https://eaasdc.eu/eu/index.php?id=2003> | Ulla Stern, "Die Faszination des Country Dance", 2018 |
| E5 | <https://erlanger-tanzhaus.de/veranstaltung/jolly-run-froehliche-englische-gassentaenze-2022-09-12-2/> | Erlanger Tanzhaus, English country evenings |
| S1 | <https://eaasdc.eu/squaredance> (German version) | EAASDC |
| S2 | <https://www.kielerwheeler.de/> ("Square Dance in Stichworten") | Kieler Wheeler SDC, Kiel |
| S3 | <https://squarebreakers.de/class/> | Mainstream glossary by caller David Goebel |
| S4 | <https://www.dip-n-divers.de/> | Dip-N-Divers SDC, München |
| S5 | archive.org item `leitfaden-square-dance-angel` (text version) | "Leitfaden für Square Dance Angel", a German club document, 2012 |

## What the sources say, and what the app does

| English | Community usage | In the app |
| --- | --- | --- |
| caller | **Caller** (der), **Callerin**. C8: «Unsere Tanzleiterin (Callerin)»; S1: «Figuren die ein Caller (Ansager) … callt». Contra clubs in the square dance world also say *Prompter*; English country groups mostly say *Tanzleiter/in* (E2). | Caller |
| to call | **callen** (callt, gecallt) and **ansagen** are both established: each on 28 of the square dance hosts searched; *callen* in insiders' text, *ansagen* in text for the public. S4: «Seitdem callt Markus regelmäßig». | callen / gecallt, pinned before this note. *ansagen* would also be understood. |
| contra, contra dance | **Contra Dance**, **Contra**, plural **Contras**; *Kontratanz* in folk and historical dance. C4: «Die meisten Contras sind Gassentänze». | Contra |
| English country dance | **English Country Dance(s)** kept, next to **Englische Tänze** and **Englische Kontratänze**. E2: «Englische Kontratänze (English Country Dances)». "ECD" on its own was not found in German text. | "Englisch (ECD)" as the type name, following the English source; "English Country Dances" where the form is named in a sentence |
| square dance terms | Kept in English as German nouns: der **Square**, der **Tip**, der **Patter Call**, der **Singing Call**, **Heads**, **Sides**, der **Corner**. S2 defines the *Tip* as «Eine Tanzrunde, die üblicherweise aus zwei Teilen besteht: dem Patter-Call und dem Singing-Call.» EAASDC says of call names that translating them would be a «Stilbruch». | English names kept |
| figure | **Figur**, **Figuren**: the most frequent word of all on square dance sites (61 hosts, against 30 for *Call*). C8: «erklärt alle Tänze und Figuren». | Figur |
| move (the named action behind a figure) | The sources do not make the app's distinction between a figure and a move. | Bewegung, the word the file already used most; agent's call to make it the only one |
| dancers | **Tänzer** is the usual form; **Tänzerinnen und Tänzer** in several (C4, C7, C8); *Tanzende* once each in C1 and an English country source. | Both *Tänzer* and *Tanzende* occur and were left as they are: which to use is a question of inclusive language for the maintainer or a native speaker, not of dance usage. |
| set | **Set** (das). C6: «jedes Set wirkt wiederum auf die Sets auf beiden Seiten»; C1: «Im 3-Paar-Set». | das Set |
| longways, Becket, improper, proper | Formation names are kept, usually explained with **Gasse**. C1: «longways (= contra lines) Lange Gasse für beliebig viele Paare.»; C1: «Becket-formation». | Kept in English, as the file had them |
| progression | **Fortschritt** is the established word; **Progression** also occurs. C1: «progression Fortschritt»; C10: «der sogenannte Fortschritt (Progression)»; C9: «was eine klassische Art der Progression darstellt». | Progression, as the file had it. Not changed: both are in use. |
| swing | **Swing** (der). C9: «Der SWING fließt». | der Swing |
| hey | **Hey** (das) in contra; **Hecke** in German folk-dance and English country descriptions (E1, E3). C1: «klinkt sich dann rechtsschultrig wieder in das Hey ein». | das Hey; one string said "den Hey" and was corrected |
| chain | **Kette**, **Damenkette**; the spoken call stays *ladies chain*. C1: «chain Kette». | Figure names stay English; *Kette* in one explanatory sentence was left |
| walkthrough | **Not used as a loanword.** The sources describe it: C5: «da jeder Tanz "trocken" geübt wird»; C4: «da der Prompter jeden Tanz erklärt, bevor er zur Musik getanzt wird». | *Ablauf* for the written walkthrough of a dance and *Durchlauf* for the timed walkthrough in Perform mode, as the file had them; two strings that left the English word were aligned. No community noun exists to adopt; agent's call to keep the file's words. |
| tune | **Melodie**. C9: «Eine Melodie, die für Contra-Dance benutzt wird». | Melodie |
| bar | **Takt**. C1: «bar Takt, Taktstrich». | Takt |
| beat | Mixed: **Taktschlag** / **Schlag** in association texts (C1: «jede Phrase hat 16 Taktschläge»; C2: «eine Figurenfolge von 64 Schlägen»), **Zählzeit** in English country notation (E1), **Beat** among square dance callers (S3). | Schlag, pinned before this note |
| break | **Pause**. S5: «in der nächsten Pause». | Pause |
| level | **Niveau** in English country listings (E5: «Niveau: einfach bis mittelschwer.»); square dance says *Programm* or *Level* for Mainstream, Plus and so on. | Niveau, pinned before this note |
| program, repertoire | **Programm**, **Repertoire**, **Tanzabend**. | Programm, Repertoire |

## Not found

No German word was found for opener, middle break or closer of a singing call,
for *shadow*, for a *no-walkthrough* dance, for a set list, or for a calling
card. The app's words for those are its own.
