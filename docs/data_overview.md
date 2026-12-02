# Danish property data: what we can access without contacting anyone

Scoping note, Dec 2026. Goal: what we can do (descriptives, motivational graphs) before we have register access through Copenhagen. Danish terms are given in brackets because that is what the websites and tables use.

## Two projects
1. **Parental purchases and transfers**: how much housing wealth moves within families, how it is priced, and who benefits.
2. **2024 property tax reform**: effects on prices, transactions and the composition of sales (incl. family transfers).

**How the two projects connect.** A family transfer can be priced up to 15% below the latest public valuation without gift tax. DST notes this as a main driver of family transfers while valuations were frozen (https://dst.dk/nytpdf/29689). The 2024 reform brought new, mostly higher valuations, which reset the reference point. *To verify: how the 15% rule applies under the new valuations (Skatteministeriet's valuation circular, "værdiansættelsescirkulæret").*

## Key concepts
- **Transfer type** (*overdragelsesform* / *handelstype*). Self-reported by the buyer when the deed is registered (executive order BEK nr. 1518 af 14/12/2017). Categories:
  - ordinary free sale on market terms (*almindelig fri handel*)
  - family transfer (*familieoverdragelse*), defined by DST as a sale between spouses or between relatives/in-laws, even if it contains no gift
  - forced auction (*tvangsauktion*) / auction (*auktion*)
  - other (*andet*), e.g. transfers without payment and related-party sales
- **Public valuation** (*offentlig ejendomsvurdering*). Split into property value (*ejendomsværdi*) and land value (*grundværdi*). Valuation models use only ordinary free sales as reference sales.
- **Land tax** (*grundskyld*). Municipal tax on land value; the rate (*grundskyldspromille*) is set by each municipality.
- **Owner-occupied housing tax** (*ejendomsværdiskat*). National tax on property value.
- **Property ID** (*BFE-nummer*). The key that links the registers.
- **Parental purchase** (*forældrekøb*). Parents buy a dwelling and rent it to their child. It is recorded as an ordinary free sale to the parent and is **not** captured by the transfer type. DST says explicitly that its transfer-type variable cannot identify parental purchases (https://www.dst.dk/da/TilSalg/data-til-forskning/generelt-om-data/dokumentation-af-data/hoejkvalitetsvariable/ejendomssalg/overdrag-kd).

## Tier 1: available now, no contact needed

### 1. Statistics Denmark's free database (*Statistikbanken*)
Free, downloadable, with an API (https://api.statbank.dk). Main tables:

| Table | Content | Link |
|---|---|---|
| **EJEN88** | Property sales by region, property category, key figure and **transfer type**, annual | https://www.statistikbanken.dk/ejen88 |
| **EJEN77** | Same, quarterly | https://www.statistikbanken.dk/ejen77 |
| EJ131 | Property sales (final) by region, property category, key figure, monthly | https://www.statistikbanken.dk/ej131 |
| EJ121 | Seasonally adjusted sales, ordinary free sales | https://www.statistikbanken.dk/ej121 |
| EJ56 / EJ67 | Price index by area and property category, quarterly / annual (new population-weighted index since March 2024) | https://www.statistikbanken.dk/ej56 |
| EJ99 / EJEN99 | Price index and key figures for co-op flats (*andelsboliger*) | https://www.statistikbanken.dk/ej99 |
| **EJDSK1** | Property tax revenue (land tax, service charges) | https://www.statistikbanken.dk/ejdsk1 |
| **EJDSK3** | Average land tax per owner-occupied home, by municipality | https://www.statistikbanken.dk/ejdsk3 |
| TVANG1 | Announced forced auctions, monthly | https://www.statistikbanken.dk/tvang1 |
| SKAT | Total tax revenue by type | https://www.statistikbanken.dk/skat |

The key figures in EJEN77/88 include **purchase price as a share of the public valuation** (*købesum i promille af ejendomsværdi*). So aggregate price/valuation ratios by transfer type are available for free.

Paid option (*Betalingsdatabanken*): the same split by **municipality and postcode** (tables EJS20, EJS30, EJS40; 1992–2020). About DKK 7,500 per table for 12 months of access (https://www.dst.dk/ejendomssalg).

Documentation for the sales statistics: https://www.dst.dk/da/Statistik/dokumentation/statistikdokumentation/ejendomssalg (English version available).

### 2. Government data distributor (*Datafordeler*): property-level microdata
https://datafordeler.dk, free self-service login, bulk file downloads (moved to a new GraphQL/file-based platform in mid-2026). The same data DST and DinGeo draw on:
- **Ownership register** (*Ejerfortegnelsen*, EJF): ownership changes with price, dates and transfer type. Owner identities of private persons are restricted.
- **Public valuations** (*Ejendomsvurdering*, VUR)
- **Buildings and dwellings register** (*Bygnings- og Boligregistret*, BBR): size, age, use, etc.
- **Cadastre** (*Matriklen*, MAT2) and **addresses** (*Danmarks Adresseregister*, DAR)

Allows property-level graphs, e.g. the full distribution of price/valuation by transfer type.

### 3. DinGeo / Boliga, used as a lookup tool only
- **DinGeo** (https://www.dingeo.dk) is the consumer site of the Boliga group. One page per address shows: last sale price and date; property type, rooms, size, plot; energy label; public valuations; land tax; BBR details; environmental risks (radon, flooding, groundwater, air pollution, asbestos/PCB); local amenities and planning.
- **Boliga sold-property search** (https://www.boliga.dk/salg/resultater): every registered sale since 1992, filterable by transfer type (*handelstype*): ordinary free sale, family transfer, auction.
- **Uses:** understanding the variables; worked examples (e.g. old vs new valuation and land tax for a Copenhagen flat vs a rural house); spot-checking family transfers next to free sales on the same street.
- **Not a dataset:** no bulk access without an agreement, and both sites block automated access. Bulk data should come from Datafordeler.
- Boliga's listings data (asking prices, price cuts, time on market, withdrawn listings) is unique to them and the main reason to contact them later (see Tier 2).

**If we had full access (e.g. through an agreement with BoIQ).** DinGeo/BoIQ advertise 40+ sources and about 1,900 data points per address, all linked at address level. What that would add:

| Data | What it adds | Project |
|---|---|---|
| Sales history with transfer type, since 1992 | Transaction-level price/valuation: exact bunching at 85% of valuation for family transfers, and how the bunching point moves with the 2024 valuations | Parental |
| Repeat sales | A family-transferred property later sold on the open market shows the realised value of the implicit gift | Parental |
| Ownership changes incl. ownership shares (*Ejerfortegnelsen*) | Partial transfers (e.g. parent transfers 50% to a child), joint parent–child ownership | Parental |
| Old and new public valuations, land/building split, land tax | Property-level change in tax liability from the reform; treatment intensity **within** municipalities, not just between them | Reform |
| Listings: asking price, price changes, time on market, withdrawals | Seller responses the registers miss: lock-in, list-to-sale gaps, withdrawals around 2024 | Reform |
| Building permits / building case files (*byggesager*), BBR changes | Renovation and extension responses (they raise the building value and hence the housing tax) | Reform |
| Local plans (*lokalplaner*), zoning | Variation in land value and development potential; land-tax incidence | Reform |
| Environment, amenities, schools, energy labels | Hedonic controls; heterogeneity | Both |

The key gain is a **property-level panel** linking each transaction to its valuation, tax bill, listing history and characteristics. That is what turns regional aggregates (Statistikbanken) into designs with variation within municipalities.

**What it would still not give:** the identity of private owners, and so no parent–child links, income or wealth. Parental purchases (*forældrekøb*) stay invisible. Datafordeler covers much of the register part (EJF, VUR, BBR) too; DinGeo's added value is that it is cleaned and pre-linked, and that it has the listings.

### 4. Other free sources
- **Valuation portal** (*Vurderingsportalen*): https://www.vurderingsportalen.dk. Look up individual valuations (land and building value) and the method documentation.
- **Municipal tax rates incl. land tax rates by year**: Ministry of the Interior (*Indenrigs- og Sundhedsministeriet*) tax-rate tables (*kommunale skatteprocenter*). Gives cross-municipality variation in reform exposure.
- **Reform documentation**: Ministry of Taxation (*Skatteministeriet*, https://skm.dk) distributional analyses of the reform (winners and losers, tax-freeze and price-protection rules); Danish Economic Councils (*De Økonomiske Råd*, https://dors.dk) reports.
- **Parliamentary documents** (https://ft.dk, Tax Committee (*Skatteudvalget*) annexes and answers to MPs): contain Valuation Agency analyses, e.g. that about 1/3 of 2014–19 sales were excluded from valuation models as not free sales.
- **Finance Denmark housing market statistics** (*Finans Danmark Boligmarkedsstatistik*, https://finansdanmark.dk): prices, time on market and listings by postcode, quarterly. Free substitute for Boliga's listings data.
- **Mortgage lending**: Danmarks Nationalbank (https://www.nationalbanken.dk) and the Danish Mortgage Banks' Federation (*Realkreditrådet*, https://realkreditraadet.dk), by loan type and region/municipality.
- **Co-op housing database** (*Andelsboliginfo*, https://andelsboliginfo.dk): co-op flat sales, which are not in the ownership register. Important for young buyers in Copenhagen.
- **Building permits** (via https://www.borger.dk, per municipality) and **local plans** (*Plandata*, https://www.plandata.dk).
- **Central business register** (*CVR*, https://datacvr.virk.dk): ownership structures, employees, individuals across firms. Relevant for property held through companies.
- **Open Data DK** (https://www.opendata.dk): municipal open data (very granular).
- **Conzoom** (https://www.conzoom.dk): commercial consumer segmentation built on registers. Probably redundant once we have DST.

## Candidate motivational graphs
- Family transfers as a share of all sales over time, by property category and region (EJEN88/EJEN77). DST reported roughly 1 in 10 sales was a family transfer in 2018.
- Price/valuation ratio for family transfers vs free sales over time (EJEN77/88 key figures); with Datafordeler, the full distribution and bunching at the 15%-below-valuation threshold.
- Around 2024: number of sales and the family-transfer share before and after the reform; average land tax by municipality (EJDSK3) as reform exposure.
- Prices around 2024 (EJ56) and time on market (Finance Denmark).

## Caveats
- Transfer type is self-declared and tax-motivated. Forced-auction deeds are pre-filled as "other", with "forced auction" in free text.
- Parental purchases and cash gifts or loans toward a down payment are invisible in transaction data.
- Without person IDs we can describe the volume and pricing of family transfers, but not who gives to whom.

## Tier 2: requires contact (later)
- **BoIQ** (Boliga's B2B arm, https://boiq.dk). FAQ says data is free for research "to the extent technically and legally possible". Ask for: listings history + transactions + valuations, keyed on BFE/address ID. Contact: kontakt@boiq.dk.
- **DST research access** (*Forskningsservice*), via Copenhagen: ownership (EJF_EJERSKAB, replaces the old EJER register), property sales microdata (incl. transfer type and valuation at sale), population register with parent links (BEF), addresses, income and wealth. Plus permission to upload external data (e.g. a Boliga extract).

## Next steps
1. Pull EJEN88/EJEN77 and EJDSK3; draft the family-share and price/valuation graphs.
2. Register on Datafordeler; download EJF ownership changes + VUR valuations.
3. Verify how the 15% family-transfer rule works under the new valuations.
4. Use DinGeo/Boliga for a few worked examples.