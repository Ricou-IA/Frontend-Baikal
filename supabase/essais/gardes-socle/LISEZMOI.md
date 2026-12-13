# Essais de la migration « gardes du socle »

Jouent pour de vrai `supabase/migrations/20261220100000_gardes_socle_organisation.sql`
sur un Postgres JETABLE. Jamais sur une base de production : `00-decor.sql` crée
des rôles, les schémas `auth` et `core` et des fonctions sans garde.

```bash
createdb gardes_essai
psql -v ON_ERROR_STOP=1 gardes_essai -f supabase/essais/gardes-socle/00-decor.sql
psql -v ON_ERROR_STOP=1 --single-transaction gardes_essai -f supabase/migrations/20261220100000_gardes_socle_organisation.sql
psql gardes_essai -f supabase/essais/gardes-socle/90-essais.sql
dropdb gardes_essai
```

La dernière commande rend `gardes du socle : OK`, ou la liste des écarts. Sans la
deuxième commande (décor seul), elle doit en rendre 64 : c'est la preuve que
l'essai sait voir ce que la migration corrige.

Ce que le décor reproduit : les signatures exactes des neuf fonctions `core` et de
leurs enveloppes `public` (types, valeurs par défaut, type de retour), ouvertes à
tous et sans garde. Ce qu'il ne reproduit pas : le corps des cinq fonctions que la
migration ne réécrit pas (`delete_organization`, `update_member_role`,
`get_admin_stats`, `get_pending_users`, `get_users_for_admin`) — pour elles,
l'essai ne prouve que le droit d'exécuter. `delete_organization` et
`get_admin_stats` ont le même corps que dans la base de l'application (empreintes
comparées le 13/12/2026), où leurs gardes sont jouées pour de vrai.

Cas joués : anonyme, compte connecté SANS profil (ni anonyme, ni membre : c'est
lui que l'ancienne garde laissait passer), administrateur d'une autre
organisation, chef d'équipe, super administrateur depuis la console, super
administrateur visant un autre super administrateur, serveur.

Après application sur la base : vérifier le droit d'exécuter au catalogue
(`has_function_privilege('anon', …)` faux partout), jamais en relisant la migration.
