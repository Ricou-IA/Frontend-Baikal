# CLAUDE.md - Baikal Platform

## Project Overview

**Baikal** is a multi-tenant SaaS platform for the construction industry (BTP - Batiment et Travaux Publics). It provides AI-powered document analysis, RAG-based Q&A, and project management tools. The platform currently runs one vertical app: **ARPET** (Assistant de Recherche de Projet et Expertise Technique).

### Positionnement produit (2026-09-07)

Baikal est né console d'administration d'ARPET, puis est devenu la console de tous
les sites de Confer. Décision d'Eric du 07/09/2026 : en faire un **produit vendable
aux fondateurs qui vibecodent un SaaS** et n'ont pas l'énergie du backend — en gardant
la règle « d'abord pour nous ». Exigence réelle : **une base Postgres, où qu'elle soit**
(connexion directe via `baikal_reader`) ; Stripe ne sert qu'au module Finances ; MySQL,
Mongo ou SQLite ne marchent pas. Ne pas présenter Baikal comme « Supabase + Stripe »
(correction d'Eric du 08/09/2026). Décision du 08/09 : la console doit être utilisable
sur un téléphone (usage « compagnon »).

- On ne vend PAS « un admin panel » (Admin Pilot, Bricks.sh, Flashboard, Forest Admin
  occupent le CRUD générique). On vend ce que personne ne fait : le **portefeuille**
  (N sites, N projets Supabase, une console), le **contrat plutôt que le schéma**
  (le site publie `baikal_dossiers` + funnel, Baikal en déduit ses capacités), la
  **jointure base + Stripe + Search Console**, et l'**onboarding par l'agent du
  client** (le contrat d'intégration livré comme prompt à coller dans Cursor / Claude
  Code).
- Séquence : contrat d'intégration public → 2-3 partenaires de conception branchés
  à la main sur le Baikal hébergé → prix annoncé → l'étage locataire (compte au-dessus
  des sites, secrets par compte, ARPET sorti en module) ne se construit que si ça paie.
- Landing publique : `src/pages/marketing/Baikal.jsx` (route `/`). Demandes d'accès :
  table `admin.demandes` + EF `baikal-demande` (verify_jwt off, honeypot, limite par
  IP), lues comme prospects du site Baikal (vue `admin.baikal_prospects`, page `/prospect` ; `/baikal?tab=demandes` y redirige). L'ancienne route marketing
  `/baikal` a été retirée : elle masquait l'étage console du même chemin.

- « Tester mon site » (plan `docs/superpowers/plans/2026-11-15-tester-mon-site.md`) : parcours
  d'onboarding public, **par l'agent du prospect** (décision d'Eric du 15/11/2026 : la cible
  travaille toute la journée avec un agent et des MCP ; un formulaire technique « c'est la naza »).
  Page `src/pages/marketing/TesterMonSite.jsx` (routes `/tester` et `/tester/r/:jeton`, liée depuis
  la landing, en `noindex` tant qu'Eric ne l'a pas annoncée) : le fondateur tape l'adresse de son
  site, la page tire un jeton et sert un prompt écrit pour ce site (`fabriquerPromptAgent`) ;
  l'agent identifie le bon projet, crée le rôle, écrit les vues, appelle lui-même l'EF et rend le
  lien privé ; la page, restée ouverte, relit ce lien et affiche le résultat dès qu'il arrive.
  Le chemin à la main (script du rôle + adresse de l'hébergeur, transformée par `adresse.ts`)
  reste replié en bas de page.
  - EF `baikal-test` (verify_jwt off ; diagnostiquer / tester / resultat ; garde-fous dans
    `garde.ts`) : adopte un jeton bien formé encore inconnu, rend `reponse: "courte"` à un agent
    (lien, verdict, contrôles à corriger avec leur correction, sans le prompt), répond toujours
    avant 58 s et nomme l'étape où un passage s'arrête. Résultats dans `admin.tests_site` (lien
    privé 30 jours, jamais la connexion).
  - Tout ce qui décide de quelque chose est pur et testé dans
    `supabase/functions/_shared/recette/` (`controles.ts`, `structure.ts`, `prompt.ts`, `site.ts`,
    `adresse.ts` ; manifestes `docs/contrats/manifestes/*.json`) ; la page importe ces modules tels
    quels, sans recopie. Aucun mot de passe n'entre dans un prompt.
  - Essai local : `VITE_BAIKAL_TEST_URL` fait parler la page à un service joué sur un Postgres
    jetable. Pack vendeur est l'étalon (15/11/2026) : niveau 1 = dossiers ET mesures. Depuis le 23/11, le prompt fait aussi publier Comptes (`comptes-pro-v1`, `comptes-historique-v1`) si l'app a des comptes : contrats `optionnel: true`, absents = aucun contrôle, publiés = niveau 2 qui ne bloque pas l'ouverture.
  - La fonction atteint l'adresse directe de Supabase (`db.<référence>.supabase.co:5432`) : un
    agent déduit l'adresse de `SUPABASE_URL`, sans passer par le tableau de bord.
  - **Ouvrir le site dans la console, sans secret posé à la main** (16/11/2026, « le vrai
    chemin ») : le test de l'agent porte `garder: true` ; quand le niveau 1 passe, la connexion du
    rôle est rangée CHIFFRÉE dans le coffre de la base (Vault, `test_ro_dsn_<jeton>`), jamais dans
    `admin.tests_site`. Sur la page de résultat, « Ouvrir mon site dans Baikal » (action `ouvrir`
    de `baikal-test`) crée le compte — ou prend la session en cours — puis `admin.ouvrir_site`
    fait tout d'un bloc : ligne du registre (`db_ro_secret_ref = 'coffre:<id>'`, modèle clients,
    schéma des vues), connexion renommée `site_ro_dsn_<id>`, droit `{"clients":"lecture","comptes_pro":"lecture"}` (migration `20261123100000`) dans
    `admin.droits_sites`. Un lien ne s'ouvre qu'une fois ; un domaine déjà au registre est refusé.
    `_shared/sites.ts` lit la connexion d'un site `coffre:` par `admin.connexion_site` dans
    `chargerSite` (les EF qui lisent un site doivent être redéployées pour le savoir). Compte créé
    comme par `admin-comptes` : confirmé d'office, AUCUN marqueur de site dans les métadonnées,
    profil `app_id = 'baikal'`. L'accès est gratuit tant qu'aucun prix n'est fixé : le paiement se
    branchera sur ce bouton. Essais SQL exécutables : `baikal-test/essai-ouvrir/`.

- **Frontend:** React 18 + Vite + TailwindCSS (JSX, no TypeScript)
- **Backend:** Supabase (Postgres, Edge Functions in Deno/TypeScript, Storage, Auth)
- **Ingestion pipeline:** n8n workflows (FLUX 1-6) calling Supabase Edge Functions
- **Deployment:** Vercel (frontend) + Supabase Cloud (backend)
- **AI Models:** OpenAI (embeddings, repli de génération gpt-6-luna), Google Gemini 3.x (génération, agent, lecture de fichiers, ingestion FLUX 3), Cohere (reranking - feature flagged), LlamaParse (document parsing)

## Architecture

> **Repartition des repos** : le chat RAG (consommation SSE de `baikal-retrieval`) est
> implemente dans le repo **Frontend-ARPET** (`Dashboard.tsx`,
> `src/services/chat/chat-sse.ts`). **Frontend-Baikal** porte la console
> (connaissances, admin, users) ; son onglet chat est un placeholder.

### Frontend (`src/`)
```
src/
  components/     # Reusable UI components (SmartUploader, AudioRecorder, admin/, ui/, brand/)
  config/         # App configuration (api, constants, routes, rag-layers, ingestion)
  contexts/       # React contexts (Auth, App, Toast)
  features/       # Feature modules (users)
  hooks/          # Custom hooks (useAsync, useForm, useFileUpload, useOrganization...)
  layouts/        # Page layouts
  pages/          # Route pages (Dashboard, Admin, Settings, Login, Onboarding...)
  services/       # API service layer (auth, documents, projects, organizations, storage...)
  shared/         # Shared utilities
  utils/          # Utility functions
```

### Supabase Edge Functions (`supabase/functions/`)

| Function | Role |
|----------|------|
| `baikal-retrieval` | **Main pipeline v2.0** - Unified retrieval with Agentic RAG (see below) |
| `baikal-brain-v3` | Legacy orchestrator (intent detection, query rewriting) - integrated in baikal-retrieval |
| `baikal-librarian-v4` | Legacy retrieval + generation - replaced by baikal-retrieval |
| `ingest-documents` | Receives chunks from n8n, stores in rag.documents with embeddings (v8.2.0 : upsert par lots de 100, statement_timeout 8 s du rôle authenticator) |
| `trigger-ingestion` | Triggers n8n ingestion workflow from DB events |
| `get-concepts` | Returns concept taxonomy for GraphRAG |
| `generate-document` | Document generation from RAG context |
| `meeting-transcribe` | Audio transcription (Gladia) |
| `meeting-extract` / `extract-meeting-content` | Meeting content extraction |
| `baikal-vote` | User feedback on RAG answers |
| `create-user` | User creation |
| `mcp-server` | MCP server for external integrations |

### Database Schemas

| Schema | Purpose | Key Tables |
|--------|---------|------------|
| `core` | Multi-tenant foundation | organizations, projects, organization_members, project_members, profiles, invitations |
| `config` | App configuration | apps, agent_prompts, concepts, document_categories |
| `rag` | RAG engine | documents (chunks+embeddings), document_concepts, document_tables, conversations, messages, qa_memory, citations, gemini_caches |
| `sources` | Document management | files, ingestion_queue |
| `arpet` | ARPET app-specific | meetings, saved_conversations |

### Key SQL Functions

| Schema | Function | Purpose |
|--------|----------|---------|
| `rag` | `match_documents_v13` / `v14` | Hybrid search (vector + FTS + GraphRAG + RRF fusion) |
| `rag` | `resolve_chunk_hierarchy` | Links L1 chunks to their L0 parent sections |
| `rag` | `get_agent_context` | Loads full context for LLM (prompts, project identity, concepts) |
| `rag` | `find_or_create_conversation` | Conversation management with history |
| `rag` | `search_qa_memory` | Searches validated Q&A pairs for reuse |
| `sources` | `complete_ingestion_job` | Updates ingestion queue status after processing |
| `sources` | `send_to_n8n` | Triggers n8n webhook for document ingestion |

### Ingestion Pipeline (n8n)

```
FLUX 1 (Orchestrator) → Routes by file type
  ├── FLUX 3 (Documents: PDF, DOCX, Images)
  │     LlamaParse → Gemini semantic analysis → Chunking → Edge Function ingest
  ├── FLUX 4 (Excel) → NOT IMPLEMENTED
  ├── FLUX 2 (Text) → NOT IMPLEMENTED
  └── FLUX 6 (Meeting Transcripts) → Chunking → Edge Function ingest
```

### RAG Pipeline (baikal-retrieval v2.5.1)

```
User query → baikal-retrieval v2.5.1
  ├── Accès (auth.ts) : identité lue dans le jeton, appartenance vérifiée par rag.resolve_access (parité RLS de core.projects) ; clé anon → 401, non-membre → 403 ; service_role = corps de confiance (banc d'éval)
  ├── Analyse heuristique (intent par mots-clés, routing/analyzer.ts) + condensation des suivis (routing/condenser.ts, gemini-3.5-flash-lite, délai 1 000 ms)
  ├── Phase A: Fast Path
  │     → Embedding (text-embedding-3-small)
  │     → Hybrid search (match_documents_v15) + recherche ciblée par document nommé (search/targeted.ts, filter_file_ids, en parallèle) → fusion : extraits de chaque document nommé garantis
  │     │   ├── Vector search (cosine similarity)
  │     │   ├── Full-text search (French tsvector)
  │     │   └── GraphRAG (concept expansion)
  │     → RRF fusion (k=60)
  │     → [Optional: Cohere reranking - disabled for MVP]
  │     → Quality gate: enough chunks + good similarity? → Generate response (SSE)
  │     → Génération sur extraits : fournisseur déduit de `parameters.generation.llm_model` (`generation/chunks.ts`, `gpt-*` → OpenAI, `gemini-*` → `generation/gemini-chunks.ts` réflexion coupée par défaut, budget configurable `generation.gemini_thinking_budget`, règle de forme et garde de répétition ; modèle en production `gemini-3.8-flash` depuis le 27/09 ; repli OpenAI gpt-6-luna avant le premier token ou sur réponse vide ; réglages de réflexion par `generation/gemini-thinking.ts` : profil sans réflexion = budget 0 → minimal → low, minimal d'abord pour les *-lite, profil agent = low, le suivant sur un 400) ; tokens captés (`generation/usage.ts`) → `query_logs.counts.tokens_in/out/llm_calls/runaway`, payload `sources.usage`/`model` ; `eval_overrides` (`llm_model`, `gemini_thinking_budget`, `enable_reranking`) accepté en service_role seulement (banc)
  │
  └── Phase B: Agentic (if fast path insufficient)
        → gemini-3.8-flash orchestrator (tool-calling, ReAct loop, réflexion basse ; la part d'appel d'outil est rendue avec sa `thoughtSignature`, exigée par Gemini 3)
        │   ├── Tool: search_documents (hybrid search with reformulated query)
        │   ├── Tool: list_project_files (list available documents)
        │   └── Tool: search_in_file (targeted search in specific file)
        → Max 3 iterations, budget 8 s compté depuis le début de la Phase B ; réponse texte de la boucle streamée telle quelle (pas de second appel)
        → Lecture intégrale à la demande (« Approfondir » : generation_mode gemini explicite → fichiers des documents nommés, search/named-files.ts)
        → SSE events: agent_thinking, agent_searching, agent_found
        → Streaming final generation via Gemini
```

#### baikal-retrieval v2.5.1 File Structure
```
supabase/functions/baikal-retrieval/
  index.ts              ← Main handler: Phase A + quality gate + agentic decision
  config.ts             ← DB config loader (brain, librarian, features, agentic)
  types.ts              ← All TypeScript interfaces
  utils.ts              ← Timer, hashing utilities
  context.ts            ← Agent context loader (conversation, project identity)
  auth.ts               ← Identité du jeton (service_role / utilisateur / anon) + décision d'accès (rag.resolve_access)
  sources.ts            ← Source citation builder
  eval-overrides.ts      ← Surcharges eval_overrides v2 (llm_model, gemini_thinking_budget, enable_reranking ; service_role seulement, A/B du banc)
  agentic/
    orchestrator.ts     ← ReAct loop (runAgenticLoop) : budget dédié, réponse directe streamée
    gate.ts             ← Gate agentique (n_vector, max_sim), raison tracée dans rag.query_logs
    tools.ts            ← 3 tool declarations + execution + file resolution
    gemini-agent.ts     ← gemini-3.8-flash client (tool-calling + streaming, thoughtSignature conservée)
  search/
    retrieval.ts        ← executeSearch (calls match_documents_v15)
    targeted.ts         ← Recherche ciblée par document nommé + fusion (Sprint 2)
    named-files.ts      ← Fichiers des documents nommés pour la lecture intégrale (Approfondir)
    embedding.ts        ← OpenAI text-embedding-3-small
    memory.ts           ← QA memory search/increment
    reranker.ts         ← Cohere (flag false ; extraits ciblés préservés, gate agentique lue avant rerank, `cohere_candidates`)
  routing/
    router.ts           ← Route resolution + conversational handling
    analyzer.ts         ← Analyse heuristique (intent par mots-clés)
    condenser.ts        ← Condensation des questions de suivi (gemini-3.5-flash-lite, garde anti-recopie)
    named-documents.ts  ← Documents nommés : extraction, résolution (projet puis couche application), bloc de prompt
    cross-ref.ts        ← Cross-document reference detection
    safety.ts           ← Safety checks
  generation/
    prompt.ts           ← System prompt builder + context formatting
    openai.ts           ← OpenAI streaming generation (fast path)
    gemini.ts           ← Gemini streaming generation (fast path, file-based)
    usage.ts            ← TokenUsage : capture des tokens de chaque appel de génération (Sprint 3)
    chunks.ts           ← Dispatch génération sur extraits par fournisseur (providerFor), repli OpenAI (Sprint 3)
    gemini-chunks.ts    ← Génération Gemini sur extraits, réflexion coupée, garde de répétition (Sprint 3)
    gemini-thinking.ts  ← Réglages de réflexion Gemini (profils, essais successifs sur 400)
```

### Document Hierarchy

Chunks have two levels:
- **Level 0 (sections):** AI-generated summaries of document sections
- **Level 1 (details):** Original text content, linked to parent L0 via `parent_chunk_id`

Each chunk can have:
- `embedding` (vector 1536d) for semantic search
- `fts` (tsvector) for full-text search
- `qqoqccp` (JSONB) for structured BTP metadata (Qui/Quoi/Ou/Quand/Comment/Combien/Pourquoi)
- `document_concepts` links for GraphRAG expansion
- Denormalized columns: `quand_phase`, `quand_date`, `qui_lots`, `comment_normes`, `contenu_types`

## Configuration

RAG behavior is configured in `config.agent_prompts` (DB table), JSONB `parameters`:
- `brain_v3`: Intent detection config (model, routing, analysis)
- `librarian_v3`: Retrieval + generation config (search, scoring, generation, prompts, agentic)

Key parameters (current values):
- `parameters.search`: match_count, intent_config, max_context_length (30000)
- `parameters.generation`: model, temperature, max_tokens, intent_overrides
- `parameters.prompts`: identity, behavior, restrictions
- `parameters.features`: enable_reranking (false), cohere_model, adaptive_threshold
- `parameters.agentic`: Agentic RAG configuration (see below)

#### Agentic Config (`parameters.agentic`)
| Parameter | Default | Description |
|-----------|---------|-------------|
| `enabled` | `true` | Enable/disable agentic mode |
| `model` | `gemini-3.8-flash` | LLM for orchestration (tool-calling) |
| `max_iterations` | `3` | Maximum tool calls per query |
| `timeout_ms` | `8000` | Total time budget for agentic loop |
| `temperature` | `0.2` | Orchestrator reasoning temperature |
| `quality_threshold` | `3` | Min chunks to use fast path (skip agentic) |
| `similarity_threshold` | `0.45` | Min avg similarity to use fast path |

## Development Notes

### Commands
```bash
npm run dev          # Start Vite dev server
npm run build        # Production build
npx supabase functions deploy <name>  # Deploy edge function
```

Gotcha migrations : l'historique `supabase_migrations` du projet Baikal ne correspond pas aux
fichiers locaux ; appliquer une migration isolée par `npx supabase db query --linked -f <fichier>`
puis `npx supabase migration repair --linked --status applied <version>`, jamais `db push`
(il rejouerait des dizaines de migrations).

### Known Issues / Tech Debt
- FLUX 4 (Excel ingestion) not implemented - Excel files routed to FLUX 3 will fail
- `baikal-brain-v3` and `baikal-librarian-v4` are legacy - use `baikal-retrieval` v2.0 instead
- Some older chunks (pre v5.0.0 pipeline) lack QQOQCCP enrichment
- Les 8 fichiers ré-ingérés (les 6 PDF du projet Bessières + CCAG + NFP03-001) sont en FLUX 3 réparé (version n8n active 646c84e4 : chunking v5.1.0, QQOQCCP v1.1.0) depuis le 26-27/09 ; leurs anciens chunks sont en `status = 'rejected'` avec `metadata.archive` (raison `reingestion-flux3-repare`). Référence d'éval : `eval/reports/baseline-v2.5.1{,-synth}`
- Les env `SUPABASE_ANON_KEY` / `SUPABASE_SERVICE_ROLE_KEY` injectées dans les Edge Functions ne sont plus les JWT legacy envoyés par les clients : `baikal-retrieval/auth.ts` reconnaît le rôle par la claim `role` du JWT (signature vérifiée par la passerelle, `verify_jwt = true`)
- FLUX 3 (646c84e4) : 3.8b lit `inserted.rag_documents` (`processing_status`, `chunk_count`, `processed_at` de `sources.files` sont renseignés), retry 3 × 5 s sur 3.6d/3.6i, 3.6f tout-ou-rien, réparation du JSON Gemini dans 3.6e/3.6j. Toujours comparer `versionId` et `activeVersionId` avant de dire quelle version tourne ; ne jamais réécrire le workflow par le SDK n8n (identifiants masqués)
- Cohere reranking is implemented but disabled for MVP (`enable_reranking: false`)
- Frontend admin settings page not yet updated for baikal-retrieval agentic config
- Gemini 2.5 coupé par Google à partir du 16/10/2026 : ARPET est en 3.x depuis le 27/09 ; FLUX 3 (n8n, nœuds 3.6d/3.6i) reste en gemini-2.5-flash tant qu'Eric n'a pas publié la bascule en gemini-3.8-flash. Tarif 3.8-flash garanti jusqu'au 31/12/2026. Lecture intégrale lente en 3.8-flash (20-24 s)
- Cohere dormant faute de `COHERE_API_KEY` ; activation = clé + migration `features.enable_reranking`
- `fts` de `rag.documents` pondéré depuis le Sprint 4 (`rag.update_fts` : A normes/lots, B localisations/titre de section, D contenu ; trigger sur content, comment_normes, qui_lots, qqoqccp, metadata)
- FLUX 3 v5.0.0 produit parfois des sous-sections rattachées à un L1 (niveaux 2/3) ; `rag.resolve_chunk_hierarchy` ne lie que L1→L0 : la migration `rag_rattache_sous_sections_v5` les a rattachées au L0 — à rejouer après toute nouvelle ingestion
- Un rejeu (retry idempotent) de l'ingestion d'un fichier déjà rattaché remet ses sous-sections en niveau 2/3 (l'upsert écrit `hierarchy_level`, pas `parent_chunk_id`) et la migration de rattachement les ignore alors (`parent_chunk_id` déjà posé) — Sprint 5 : porter le rattachement dans `rag.resolve_chunk_hierarchy` ou élargir le filtre à `parent_chunk_id IS NULL OR hierarchy_level >= 2`
- `ingest-documents` v8.2.0 n'est plus tout-ou-rien : si le lot k échoue, les lots 1…k-1 restent `approved` sans hiérarchie ni concepts (le message d'erreur nomme le lot ; un nouvel appel du même payload répare) — vérifier `rag.documents` après tout échec
- La passe 1 Gemini de FLUX 3 réécrit le contenu : deux ingestions du même fichier ne donnent ni le même découpage ni le même volume de texte
- Les événements SSE agentiques ont un traitement UI dédié dans ARPET depuis v2.2.0 (T8) ; les
  nouveaux steps `search_named`, `full_document_unavailable`, `agentic_failed` sont rendus comme
  des steps génériques. L'événement SSE `analysis` (intent, rewritten_query) reste non consommé côté front.

### Conventions
- Edge Functions use Deno runtime with TypeScript
- Frontend is React JSX (no TypeScript)
- Database uses multi-schema architecture with RLS on all tables
- Public schema functions are SECURITY DEFINER wrappers calling schema-specific functions
- Config is DB-driven via `config.agent_prompts.parameters` (JSONB)
- French language throughout UI, prompts, and documentation
- **Ce dépôt GitHub est public** (`Ricou-IA/Frontend-Baikal`) : aucune donnée ni structure d'une
  base de production n'y entre, même masquée. Les relevés de structure des sites
  (`_shared/recette/essai/structures/`) et les comptes rendus d'essai citant des lignes réelles
  (`docs/onboarding/prive/`) sont ignorés par git et restent sur le poste ; les tests qui s'en
  servent sont ignorés quand ils manquent. Relire `git diff origin/main..<branche>` avant tout push.

## Modules admin multi-sites (2026-08-20, consolidé le 2026-09-17)

`config.apps` est le **registre des sites administrés** (12 produits déclarés, 7 actifs ;
zelty, linktrack, cosette, legifrance, snapstudio et karedas en `is_active = false` — retirés
le 25/10/2026, rien à y administrer, réversible ; Baikal lui-même y figure : `id = 'baikal'`, withbaikal.io, modèle « clients »,
`sort_order` 0 — SEO dès que `gsc_propriete` est renseigné, Finances au Stripe, pas de
vue `baikal_dossiers` donc Clients fermé jusqu'à l'étage locataire). Colonnes propres au
site : `domaine`, `gsc_propriete`, `env_url`, `env_secret_ref` (NOM du secret, jamais la
valeur), `env_anon_key`, `env_dossiers_fn`, `db_schema` (schéma des données du produit),
`db_ro_secret_ref` (nom du secret DSN lecture seule des produits sur base dédiée :
`ADMIN_RO_MAJORDHOME_DSN`, `ADMIN_RO_PACKVENDEUR_DSN`), `funnel_etapes`,
`categories_client`, `modele_comptes`, `repo_github`, `fuseau` (calendrier des mesures,
défaut Europe/Paris ; Baikal y pose ses bornes de fenêtre), `env_admin_fn` (nom de l'EF
d'administration du site, ex. `baikal-admin` ; un champ par canal comme `env_dossiers_fn` /
`env_prospects_fn`, tous partagent `env_url`, `env_anon_key`, `env_secret_ref`), `nom_public`
(marque lue par le destinataire des mails : pied et `{{site}}` ; NULL = `name`, le nom de la
console ; jamais `expediteur_nom`, qui peut être une personne). Créer une app = un simple INSERT,
fait par migration (le trigger `tr_create_documents_cles_on_app_insert` a été supprimé
par `20260824150000_registre_sites_hub.sql`). La vue `public.apps` expose `domaine`,
`db_schema`, `heberge_dedie` — jamais `db_ro_secret_ref`. Règle de partage : les
credentials mutualisés de l'outil vivent dans les secrets Edge Functions, tout ce qui est
propre au site vit dans le registre. Specs et plans : `docs/superpowers/specs/` et
`docs/superpowers/plans/` (2026-08-20-admin-multi-sites-*, 2026-08-24-hub-baikal-acces-
sites-design.md).

- **Lecture des données d'un site** : `supabase/functions/_shared/sites.ts` (`chargerSite`
  + `lecteurSite`, SQL lecture seule via postgres-js — DSN `baikal_reader` sur base dédiée,
  `SUPABASE_DB_URL` en local). Règle d'exploitation : dans chaque projet dédié, le rôle
  `baikal_reader` n'a que des policies SELECT posées par migration — rejouer la boucle
  `CREATE POLICY baikal_read` quand une nouvelle table apparaît. Hosts pooler :
  `aws-1-eu-west-3` (org principale), `aws-0-eu-west-3` (org Pré-état-daté).
- **Console** : enveloppée par `src/components/console/ConsoleLayout.jsx` (header +
  sélecteur de site global `AppProvider`/`AppSelector` + navigation). Onglets contextuels :
  modules ARPET (Dashboard, Connaissances, Prompts, Indexation — `/admin?tab=…`) visibles
  seulement quand le site sélectionné est arpet ; SEO / Partenariats / Utilisateurs / Sites
  sont transverses ; `ConsoleLayout` masque les modules fermés par les droits. Les RPC
  `get_pending_users` / `get_users_for_admin` prennent `p_app_id`.
- **Mesures par chapitre** : contrat `docs/contrats/mesures-v1.sql` — le site publie une
  vue `baikal_mesures` (une ligne par jour, clé et fenêtre ; `agregation` somme|dernier ;
  `chapitre` clients|finances|comptes_pro ; `rendu` tuiles|entonnoir), Baikal la lit par
  l'action `mesures` de l'EF `admin-site-stats` et affiche les tuiles en tête du chapitre
  (`src/components/console/BandeauMesures.jsx`). Pas d'écran des statistiques. Tout ce qui
  décide d'un nombre affiché est dans `admin-site-stats/mesures.ts`, pur et testé. Bornes de
  fenêtre calculées en TypeScript, jamais en SQL (postgres.js envoie ses paramètres sans
  type : `$1::date - $2` a été résolu en soustraction de deux dates). L'action `overview`
  et `stats-sites.ts` survivent pour voirie et majordhome jusqu'à leur
  bascule, ce qui garde `VueSite` dans `Admin.jsx`. Brancher un site = publier sa vue et
  passer la recette du contrat, aucun code Baikal. Branché : monsieurdpe, pack-vendeur
  (15/11/2026, quinze séries, parité vérifiée avec le funnel de son `/admin`). Spec :
  `docs/superpowers/specs/2026-09-23-contrat-mesures-design.md`.
- Les règles communes à tous les contrats (grant ET policy `baikal_read` sur toute table
  source — invisible sur la base partagée lue en `postgres` BYPASSRLS ; colonne qu'on ne
  sait pas remplir = absente ; donnée partagée par deux vues = dérivée, jamais recalculée)
  sont dans `docs/contrats/README.md`.
- Module événements (`docs/contrats/evenements-v1.md`) : le mouchard standard des sites,
  vocabulaire fermé de treize gestes, aucun site branché au 02/11/2026. Spec :
  `docs/superpowers/specs/2026-11-02-contrat-evenements-design.md`.

### Comptes, droits, étages

- **Deux populations de comptes, jamais mélangées.** `config.apps.modele_comptes` ∈
  organisations|clients (éditable dans `/sites`). *organisations* (arpet, majordhome,
  linktrack) : les comptes sont des membres d'organisations, vivent dans `core.profiles`,
  page Utilisateurs. *clients* (monsieurdpe, voirie, pack-vendeur) : les comptes sont les
  clients du site, vivent dans le schéma du site, page Clients — `handle_new_user` ne crée
  AUCUN `core.profiles` pour eux. Résolution du site d'un compte : `core.resoudre_app(meta)`
  traduit `raw_user_meta_data.source` ou `.application` en id du registre (par l'id ou par
  `db_schema` : 'dpe' → monsieurdpe) ; `core.app_du_profil(app_id, meta)` = `app_id`
  explicite, sinon marqueur résolu, sinon 'arpet'. Les RPC users excluent les sites en
  modèle clients. Un nouveau site à clients = une ligne du registre + son marqueur
  d'inscription (`source` ou `application` = son id ou son `db_schema`), aucun code Baikal.
- **Règle « utilisateur = client »** (décision d'Eric du 08/09/2026) : un compte appartient
  à celui qui le vend. Les clients de Baikal = ceux qui administrent des sites depuis la
  console (super admins, admins délégués de `admin.droits_sites`, comptes créés dans Comptes
  avec `core.profiles.app_id = 'baikal'`) : étage Baikal, onglet Comptes. Les clients de
  chaque site se gèrent dans ce site, jamais dans l'étage : page Clients (modèle
  « clients ») ou page Utilisateurs (modèle « organisations »), où l'org_admin ne voit que
  son organisation (jamais un autre org_admin) et le propriétaire (super admin ou module
  `users` en écriture) tout le site. Le sélecteur « voir comme » (ProfileSwitcher) ne liste
  que les profils du site courant et n'apparaît pas dans l'étage.
- **Droits par site et par module** : table `admin.droits_sites` (service_role only),
  colonne `modules` jsonb `{module: lecture|ecriture}`, absent = fermé (modules :
  `core.modules_console()` = clients, comptes_pro, prospects, finances, rapports, seo, partenariats,
  users, modules — listes à maintenir en parité : `admin-droits/index.ts` MODULES et
  `ModulesDroits.jsx` MODULES_CONSOLE). Source de vérité `core.droits_modules(uid)` / `public.mes_droits_modules()`
  (sites : `core.sites_autorises(uid)` / `public.mes_droits_sites()`), consommée par
  `AuthContext` (`sitesAdmin`, `niveauModule`, `peutEcrire`), le hook `useDroitModule(module)`,
  le bandeau `LectureSeule`, et par les EF via `_shared/droits.ts` (`sitesAutorises`,
  `exigerSite`, `droitsModules`, `exigerModule(droits, appId, module, 'lecture'|'ecriture')`
  appliqué dans chaque EF admin-* — lecture = consultation, écriture = tout ce qui modifie,
  envoie, génère ou coûte). Deux notions étanches : appartenance org = modules du site ;
  droit délégué = modules transverses. Les org_admin sans droit délégué n'accèdent pas à
  SEO/Partenariats. Défaut à la création : tout en écriture. super_admin = tout, basé sur
  le profil réel ; les super admins n'appartiennent à aucun site (`get_users_for_admin`
  les exclut dès qu'un site est demandé). EF `admin-droits` : list/grant/revoke, grant par
  email d'un compte existant.
- **Deux étages.** Étage site (par site) : modules métier + Utilisateurs + Paramétrage
  (`/sites` : domaine, GSC, env, expéditeur des campagnes, modèle de comptes, accès console
  du site — page super_admin). Étage Baikal (`/baikal`, super_admin, entrée « Baikal » en
  tête du sélecteur, page `src/pages/ConsoleBaikal.jsx`) = étage locataire, deux onglets :
  `/baikal?tab=comptes` (`SectionComptes.jsx` : tout le compte client de Baikal en une
  carte — création, ses sites et le niveau par module via `admin-droits`, statut super admin,
  mot de passe/lien/email/blocage via `admin-comptes` ; « c'est la gestion des comptes qui
  dit quel site on voit ») et `/baikal?tab=sites` (`SectionSites.jsx` : tableau de bord du
  portefeuille, action `sites` d'`admin-comptes` — comptes, organisations, admins délégués,
  SEO/Stripe branchés ; métiers repliés en bas). Anciens onglets redirigés ;
  `/baikal?tab=demandes` redirige vers `/prospect` sur le site Baikal (demandes = prospects
  du site Baikal : vue `admin.baikal_prospects` sur `admin.demandes` + `admin.prospect_action`,
  migration `20260908130000`, métier `fondateur`). Promotion/rétrogradation super admin
  journalisées dans `core.role_changes_log`, jamais soi-même ni le dernier.
  Depuis le 2026-10-06, un site sur base dédiée écrit par le relais HTTP `env_prospects_fn`
  (`_shared/relais.ts`, passe-plat de référence `docs/contrats/prospects-relais-v1.ts`,
  installé chez pack-vendeur sous `pv-admin-prospects`) ; `actionsDispo` vaut
  `relaisConfigure(site, env_prospects_fn)` pour ces sites. La validation d'une action est
  commune aux deux transports (`admin-prospects/actions.ts`, pur, testé). Métier `presse`
  ajouté à `admin.metier` (contacts presse et créateurs de pack-vendeur) — à exclure de tout
  envoi commercial le jour du lot mailing. Le réceptacle des sites accepte les huit métiers de `admin.metier` ; ajouter un métier = une ligne ici ET la contrainte `prospect.metier` du contrat chez chaque site.
- **EF `admin-comptes`** (`scope: 'baikal' | <app_id>`, modales partagées
  `src/components/console/comptes/ModalesCompte.jsx`) : mot de passe (généré 14 car.
  lisibles ou saisi, affiché une fois), lien de réinitialisation `generateLink(recovery)` à
  transmettre soi-même (ne dépend pas de l'email Supabase), renommer, changer l'email
  (confirmé d'office), bloquer/débloquer (`ban_duration` 100 ans / none), créer (périmètre
  baikal seulement). Suppression : EF `delete-user`. Jamais soi-même pour bloquer, jamais
  mot de passe/lien/email d'un autre super admin. Journal `core.role_changes_log`
  (`change_type = account_*`).
- **Les comptes d'un site sur base dédiée vivent chez le site** (20/11/2026, spec
  `docs/superpowers/specs/2026-11-20-contrat-membres-design.md`). Baikal n'en crée ni n'en
  stocke aucun : `core.app_sur_base_dediee` / `core.compte_sur_base_dediee` font refuser
  (409 `site_base_dediee`) `create-user`, `delete-user`, `admin-comptes` en périmètre site
  et les RPC `assign_user_to_org`, `update_user_role`, `remove_user_from_org`. La page
  Utilisateurs d'un tel site affiche `MembresSite.jsx`, qui passe par le canal Membres
  d'`admin-comptes` (`{ canal: "membres" }`, `admin-comptes/membres.ts`, règles
  `membres-regles.ts`) : relais vers `env_admin_fn`, contrat `docs/contrats/membres-relais-v1.ts`,
  capacité lue dans le bloc `membres` du manifeste du site. Droit : super admin ou `users`
  délégué. Branché : majordhome (lister, créer, mot de passe, bloquer ; recette de bout en
  bout NON jouée au 20/11). Le projet a atteint son nombre maximal d'Edge Functions : un
  nouveau canal se loge dans une fonction existante. Les profils et organisations
  « majordhome » encore présents dans la base de Baikal sont une copie figée, à retirer
  (lot 3) une fois établi qui s'y connecte encore.
- **Fonctions du socle d'organisation et de rôle : garde positive** (migration `20261220100000`, essais
  `supabase/essais/gardes-socle/`) : `create_organization` / `update_organization` = super admin ou `service_role` ;
  `update_user_role` exige un profil, une cible de la même organisation (sauf super admin) et un rôle pris dans
  `org_admin | team_leader | user` ; les neuf fonctions (avec `delete_organization`, `update_member_role`,
  `get_admin_stats`, `get_invitations`, `get_pending_users`, `get_users_for_admin`) sont fermées à `anon`, et leurs
  versions `core` au `service_role` seul : la console passe par les enveloppes `public` (le schéma `core` est servi
  par l'API, et l'appeler directement sautait le refus `site_base_dediee`). Une cible super admin est refusée. Une garde
  s'écrit `IF (autorisé) IS NOT TRUE THEN RAISE … USING ERRCODE = '42501'`, jamais `IF rôle != … THEN` (NULL sans
  profil : le refus est sauté) ; un `REVOKE … FROM anon` sans `PUBLIC` ne retire rien — vérifier par
  `has_function_privilege`. Un compte connecté sans profil est un appelant à essayer à part.
- Gotcha `auth.users` : des comptes insérés en SQL avec `confirmation_token` /
  `recovery_token` / `email_change*` NULL font échouer `auth.admin.listUsers` (« Database
  error finding users ») ; corrigé le 08/09 en mettant `''` sur les 5 comptes `@test.com`.

### Modules métier

- **SEO** : page `/seo` (`src/pages/Seo.jsx`) en 4 blocs (vue d'ensemble avec buckets de
  position cliquables et top 50, comparatif période/période avec statuts
  régression/disparue/nouvelle/progression/stable — logique PV ±1 rang, bruit
  < 10 impressions écarté —, Bing vs Google, tous-sites) + EF `admin-seo` — proxy Search
  Console multi-propriétés, droits par site, fenêtres ancrées à J-3. Actions : overview
  (top 50 requêtes par clics ET par impressions, top pages, buckets), compare (période vs
  période), serie (série quotidienne site depuis l'archive), serie-requete (historique
  quotidien d'UNE requête en direct de l'API GSC, filtre query equals — l'archive par
  requête est mensuelle), bing-vs-google (archive `admin.seo_snapshots`), all-sites.
  Helpers `_shared/gsc.ts` (OAuth via `GOOGLE_GSC_OAUTH_*` avec repli `GOOGLE_ADS_OAUTH_*` —
  un seul client Google, projet GCP pre-etat-date-ads) et `_shared/bing-webmaster.ts` (clé
  `BING_WEBMASTER_API_KEY`, propriété = `https://domaine/` vérifiée dans Bing). Archive
  `admin.seo_snapshots` (unique app_id+source+période+dimension+clé, `is_noise` = phrases
  exactes) alimentée par l'EF `admin-seo-snapshot` (`X-Cron-Secret` = `ADMIN_SEO_CRON_SECRET`,
  aussi dans Vault) via 2 crons pg_cron : quotidien 04h15 (série Bing datée + refresh mois
  courant Google), mensuel le 4 à 05h00 (mois civil précédent + tops Bing non datés).
  Backfill : POST `{start,end}`. Limites Bing : aucun historique interrogeable, positions =
  relevé ponctuel. L'archive est l'export : analysable en SQL.
- **Partenariats** : page `/partenariats` + EF `admin-partenariats` — prospects, import
  CSV, sync diagnostiqueurs (fonction SQL `admin.sync_diagnostiqueurs`, INSERT…SELECT depuis
  `dpe.diag_certifie` ON CONFLICT DO NOTHING, cron `admin-sync-diag-prospects` 03h30 +
  bouton console ; source amont synchronisée à 02h30 par le projet DPE), campagnes Resend
  par lots de 50 avec reprise (`restants`), lien de désinscription HMAC (EF
  `admin-desinscription`, verify_jwt off, GET affiche / POST exécute). Tables
  `admin.prospects|campagnes|campagne_envois`, RLS forcée sans policy, accès service_role
  uniquement. `verify_jwt` est ancré dans `config.toml` (admin-partenariats true,
  admin-desinscription false).
- **Clients** : page `/clients` (`src/pages/Clients.jsx`) + EF `admin-dossiers` —
  liste et fiche des clients d'un site, lues EN DIRECT (jamais d'archive : aucune
  donnée nominative n'entre dans `admin`) dans les vues contractuelles du site :
  `baikal_dossiers` (obligatoire), `baikal_dossier_emails`, `baikal_dossier_events`
  (optionnelles). L'EF cherche `<db_schema>.baikal_dossiers` puis `public` en repli
  (les projets dédiés exposent dans `public`, les schémas de la base partagée chez
  eux). **La capacité d'un site se lit à la PRÉSENCE des vues et des colonnes** :
  pas de vue → pas de module (`disponible:false`, jamais une erreur) ; pas de
  colonnes `abo_*` → pas d'abonnement affiché. Branchés à ce jour : pack-vendeur
  (complet), monsieurdpe (publie `attribution` depuis le 24/10/2026 : premier contact
  capté par le site, lead partenaire lu « Référent · pre-etat-date.ai »), voirie.
  Ajouter un site = publier sa vue + poser son funnel, aucun code Baikal.
  - **Funnel** : `config.apps.funnel_etapes` (jsonb, NULL = pas de funnel, la vue
    dérive alors Payé/— de `paye_le`). Forme :
    `[{slug, libelle, couleur, masquee_par_defaut, apres_paiement}]`. `couleur` ∈
    slate|blue|amber|emerald|red|violet|sky (`sky` = neutre froid, ajouté le 23/09). `apres_paiement: true` marque un état
    d'APRÈS-VENTE (voirie `envoye`/`a_traiter`, dpe `abonne`) : la liste affiche
    alors `Payé` + l'état, sinon un client payant se lit comme non converti.
  - **Client payant = `paye_le` renseigné, JAMAIS un slug d'étape** (filtre
    « Ont payé » de la liste). Même règle pour les KPI : `admin-site-stats` se
    joint à `baikal_dossiers` pour exclure tests et supprimés au lieu de
    redéfinir ses filtres — c'est ce qui évite que deux écrans annoncent deux
    nombres (voirie affichait 5 payées pour 2 réelles, sessions `TEST_SKIP_`).
  - **Catégorie de client** : `config.apps.categories_client` (jsonb,
    `[{slug, libelle, couleur}]`, même mécanique que le funnel) ; la vue du site porte le
    slug dans la colonne optionnelle `categorie`. Registre rempli mais colonne absente →
    la console retombe sur B2C/B2B ; slug publié mais absent du registre → le slug brut
    dans un badge neutre. `perimetre` reste au contrat (Financier). Branché :
    monsieurdpe (particulier, agent_immo, diagnostiqueur, entreprise_rge), pack-vendeur
    (particulier, pro), voirie (particulier, entreprise).
  - **Grain de la liste = l'événement commercial**, pas la personne : un compte qui
    évolue (inscrit → abonné), un achat (toujours un acte, même chez un abonné), un lead
    absorbé par le premier compte ou achat de la même adresse. La catégorie est celle de
    la PERSONNE, identique sur toutes ses lignes ; `libelle` porte le produit de la
    ligne. Définitions (Eric, 02/09/2026) : Lead = service gratuit consommé contre un
    email, Inscrit = fiche partenaire, Payé = service payant consommé — coupon 100 %
    compris (un achat à 0 € est un « Payé », pas un test).
  - **Actions et onglets par site** (actif pour pack-vendeur) : canal relais vers l'EF
    d'administration du site (`config.apps.env_dossiers_fn` = nom de l'EF, NULL =
    interrupteur ouvert, ni boutons ni onglets). Auth : `env_anon_key` (clé PUBLIQUE en
    clair, pour passer `verify_jwt` du site) + en-tête `X-Baikal-Key` = secret nommé par
    `env_secret_ref`. Actions : resend-email, re-extract, reset-extractions,
    add-pro-credits et purge-documents (ces deux dernières super_admin, vérifié côté EF).
    Extensions de fiche : `src/components/console/extensions/<site>.jsx` branchées par
    `EXTENSIONS_FICHE` ; elles consomment le `detail` du site, chargé une fois par fiche.
  - « Supprimer » n'existe pas : c'est **purge documentaire** (documents et données
    extraites détruits ; email, emails envoyés et transaction conservés au titre de
    l'obligation comptable).
  - Cascade d'attribution portée en TS dans `admin-dossiers/canal.ts` — à maintenir en
    parité avec la fonction SQL `admin.canal_vente`.
  - Spec : `docs/superpowers/specs/2026-08-26-baikal-clients-design.md`.
- **Comptes** (libellé « Comptes » depuis le 2026-10-06, id de module `comptes_pro`, route
  `/comptes-pro`) : page `src/pages/ComptesPro.jsx` + EF `admin-comptes-pro` — ceux qui ont
  un compte chez le site (Clients liste l'acte, Comptes le compte). Liste : contrat
  `docs/contrats/comptes-pro-v1.sql` (`baikal_comptes_pro`, noyau + blocs par colonne pivot
  `credits_stock`, `ca_ttc`, `abo_statut`). Fiche
  (`src/components/console/compte/FicheCompte.jsx`, action `fiche`) : tuiles, dossiers du
  compte (`baikal_dossiers.compte_id`, colonne optionnelle), historique
  (`docs/contrats/comptes-historique-v1.sql`, `baikal_compte_historique`), et barre d'actions
  du manifeste du site (`env_admin_fn`, clé `compte_id`, actions `manifeste` / `site-action`
  de l'EF, droit `comptes_pro` en écriture). Le manifeste et le relais d'une action sont
  partagés avec les dossiers dans `_shared/actions-site.ts` (`chargerManifeste`,
  `preparerActionSite`, testés) : un troisième objet n'a rien à écrire. `BarreActions` reçoit
  `executer` et `module` de la fiche qui la porte. Une liste ne porte jamais d'agrégat : les
  tuiles viennent de `baikal_mesures`. Branchés : monsieurdpe (liste), pack-vendeur (liste,
  fiche, actions créditer / désactiver / réactiver / supprimer via `pv-admin-pros`).
- **Modules clients** : page `/modules` (`src/pages/ModulesSite.jsx`) + EF `admin-modules` —
  une ligne par organisation cliente, une case par module du catalogue lu chez le site
  (jamais recopié), enregistrement par ligne. Relais `_shared/relais.ts` (partagé avec
  admin-dossiers, paramétré par la fonction du canal) ; droit `modules` (lecture =
  consulter, écriture = modifier), `auteur` = email du jeton ; erreurs du site remontées en
  502 avec `canal: {statut_site, code, detail}`. Branché : majordhome
  (`ADMIN_ENV_MAJORDHOME_KEY` = `MDH_BAIKAL_KEY` côté site). Spec côté Majord'home :
  `docs/superpowers/specs/2026-09-26-baikal-admin-modules-majordhome-design.md`.
- **Rapports** : page `/rapports` (`src/pages/Rapports.jsx`) + EF `admin-rapport` —
  rapport mensuel PDF au partenaire SEO du site (décompte du partenariat, ventes du mois
  sans donnée nominative, SEO Google/Bing, highlights par règles fixes, évolutions du
  logiciel depuis les commits GitHub, commentaire assisté par OpenAI et relu avant
  génération). PDF fabriqué côté navigateur (@react-pdf/renderer, chargé à la demande),
  archivé versionné dans `admin.rapports` + bucket privé `rapports`. Dépôt du site dans
  `config.apps.repo_github`, jeton `ADMIN_GITHUB_TOKEN` (lecture seule Contents). Spec :
  `docs/superpowers/specs/2026-09-06-rapport-mensuel-ia-media-design.md`.

- **Mailing** : page `/mailing` (`src/pages/Mailing.jsx`) + EF `admin-mailing` (console),
  `admin-mailing-worker` (pg_cron chaque minute si une campagne est `en_cours`, `X-Cron-Secret`
  = `ADMIN_SEO_CRON_SECRET`), `admin-mailing-webhook` (Resend/Svix ; `?site=` = webhook du
  compte du site, sinon tag `app_id` + `MAILING_RESEND_WEBHOOK_SECRET`), `mailing-desinscription`
  (page publique `/desinscription` + List-Unsubscribe-Post). Campagnes dans
  `admin.mail_campagnes` (rien de nominatif) ; journal `<schema>.mail_envoi` et opt-out
  `baikal_mail_optout` chez le site (module `docs/contrats/mailing-v1.sql`). Ciblage :
  `_shared/mailing/segment.ts` est la SEULE source du WHERE (compteur = envoi). Registre :
  `resend_key_ref` (= `DPE_RESEND_API_KEY` pour tous les sites : compte Resend commun),
  `resend_webhook_secret_ref`, `mailing_plafond_jour` (NULL = 200), `env_mailing_fn`.
  Coupe-circuit : ≥ 50 envois et rebonds définitifs > 5 % ou plaintes > 0,3 %. Spec :
  `docs/superpowers/specs/2026-10-13-baikal-mailing-design.md`.
  - **Lot 2** (spec `2026-10-14-baikal-mailing-lot2-design.md`) : entonnoir commun (Eric,
    14/10) a_conquerir → lead → engage → client → recurrent → perdu, une étape par adresse,
    publié par le site dans `baikal_audience` (contrat `audience-v1`, matérialisable) ;
    population `audience` prioritaire, prospects/clients/comptes en repli ; presse exclue par
    défaut. Stats : `baikal_mail_stats` (contrat `mail-stats-v1`) + campagnes Baikal tirées de
    `mail_envoi`. Rédaction : action `rediger` (`_shared/mailing/redaction.ts`,
    `ADMIN_MAILING_MODELE`, défaut gemini-3.8-flash, ~12 s), corps nettoyé par liste blanche
    (`nettoyerCorps`). Campagnes continues : `continue`, `plafond_jour`, `attente_jusqu_au`
    (1 h sans entrant).
  - **Lot 3** (spec `2026-10-14-baikal-mailing-lot3-sequences-design.md`) : séquences —
    `admin.mail_campagnes.relances` `[{delai_jours, objet, corps_html}]` (5 max),
    `jours_ouvres` ; journal `mail_envoi.touche`, clé (campagne_id, email, touche), module
    `mailing-v1.1-sequences.sql`. Relance k due si le mail k-1 est envoyé depuis `delai_jours`
    et que l'adresse est toujours dans la cible (`segment.ts`, option `touche`) : changer
    d'étape ou se désinscrire fait sortir de la séquence. Le worker sert les relances avant
    les nouveaux entrants (`ordreDeService`). Prospection de PV reprise dans Baikal : le bloc
    prospection de `pv-email-cron` reste à `send_enabled: false`.
  - Branchés : monsieurdpe (module dans `dpe`), pack-vendeur (module dans `public`, relais
    `pv-admin-mailing-relais`).

### Secrets attendus

`GOOGLE_GSC_OAUTH_CLIENT_ID|CLIENT_SECRET|REFRESH_TOKEN` (repli `GOOGLE_ADS_OAUTH_*`),
`BING_WEBMASTER_API_KEY`, `ADMIN_SEO_CRON_SECRET`, `RESEND_API_KEY` (clé commune du projet
— `ADMIN_RESEND_API_KEY` n'existe plus), `ADMIN_UNSUBSCRIBE_SECRET`, `ADMIN_GITHUB_TOKEN`,
`ADMIN_RO_MAJORDHOME_DSN`, `ADMIN_RO_PACKVENDEUR_DSN`, `ADMIN_ENV_PACKVENDEUR_KEY` (même
valeur que `BAIKAL_ADMIN_KEY` côté projet Pré-état-daté : c'est le secret partagé du canal
d'administration). `ADMIN_ENV_MAJORDHOME_KEY` (même valeur que `MDH_BAIKAL_KEY` côté
Majord'home, canal `baikal-admin`). `ADMIN_ENV_MONSIEURDPE_KEY` n'est plus nécessaire (connecteur SQL).
`COHERE_API_KEY` (optionnel, reranking). Mailing : `DPE_RESEND_API_KEY` (compte Resend commun),
`MAILING_RESEND_WEBHOOK_SECRET`, `ADMIN_MAILING_MODELE` (optionnel).
