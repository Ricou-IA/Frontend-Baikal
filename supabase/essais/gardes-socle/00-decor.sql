-- 00-decor.sql — décor des essais de 20261220100000_gardes_socle_organisation.sql.
-- Postgres JETABLE uniquement : crée les rôles, les schémas `auth` et `core`, quatre tables réduites aux colonnes
-- que les fonctions lisent, et les neuf fonctions du socle SANS GARDE, aux signatures exactes de la base (types,
-- valeurs par défaut, type de retour — CREATE OR REPLACE refuse d'en changer). Sans garde et ouvertes à PUBLIC :
-- les essais joués sur ce décor seul doivent tous échouer ; la migration les fait passer.

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'service_role') THEN CREATE ROLE service_role NOLOGIN BYPASSRLS; END IF;
END $$;

CREATE SCHEMA auth;
CREATE SCHEMA core;
GRANT USAGE ON SCHEMA auth, core, public TO anon, authenticated, service_role;

-- Identité du jeton, comme Supabase la pose pour PostgREST
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
CREATE FUNCTION auth.role() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT nullif(current_setting('request.jwt.claim.role', true), '')
$$;

CREATE TABLE core.organizations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), name text NOT NULL, slug text, description text,
  plan text NOT NULL DEFAULT 'free', settings jsonb DEFAULT '{}'::jsonb, app_id text,
  is_active boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE core.profiles (
  id uuid PRIMARY KEY, org_id uuid REFERENCES core.organizations(id), email text, full_name text,
  app_role text NOT NULL DEFAULT 'user', business_role text, app_id text,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE core.role_changes_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), target_user_id uuid NOT NULL, target_user_email text, change_type text NOT NULL,
  old_app_role text, new_app_role text, old_business_role text, new_business_role text, old_org_id uuid, new_org_id uuid,
  changed_by uuid, changed_by_email text, changed_by_role text, reason text, created_at timestamptz DEFAULT now()
);
CREATE TABLE core.org_invitations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), org_id uuid NOT NULL REFERENCES core.organizations(id), code text NOT NULL UNIQUE,
  label text, max_uses integer DEFAULT 1, current_uses integer DEFAULT 0, expires_at timestamptz,
  default_app_role text DEFAULT 'user', default_business_role text, is_active boolean DEFAULT true, created_by uuid,
  created_at timestamptz DEFAULT now()
);

-- Aides que la migration appelle sans les remplacer
CREATE FUNCTION core.is_super_admin() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'core' AS $$
  SELECT EXISTS (SELECT 1 FROM core.profiles WHERE id = auth.uid() AND app_role = 'super_admin');
$$;
CREATE FUNCTION core.is_org_admin(p_org_id uuid) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'core', 'public' AS $$
BEGIN
  RETURN EXISTS (SELECT 1 FROM core.profiles WHERE id = auth.uid() AND org_id = p_org_id AND app_role = 'org_admin') OR core.is_super_admin();
END $$;
CREATE FUNCTION core.generate_slug(p_name text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT trim(both '-' from regexp_replace(lower(p_name), '[^a-z0-9]+', '-', 'g'))
$$;
CREATE FUNCTION core.compte_sur_base_dediee(p_user_id uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT false $$;
CREATE FUNCTION core.refus_base_dediee() RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT jsonb_build_object('success', false, 'code', 'site_base_dediee') $$;

-- ── Les neuf fonctions core, sans garde ──────────────────────────────────────────────────────────────────────
CREATE FUNCTION core.create_organization(p_name text, p_slug text DEFAULT NULL::text, p_description text DEFAULT NULL::text, p_plan text DEFAULT 'free'::text, p_settings jsonb DEFAULT NULL::jsonb, p_app_id text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public', 'pg_temp' AS $$
DECLARE v_id uuid;
BEGIN
  INSERT INTO core.organizations (name, slug, app_id) VALUES (p_name, COALESCE(p_slug, core.generate_slug(p_name) || '-' || left(gen_random_uuid()::text, 8)), p_app_id) RETURNING id INTO v_id;
  RETURN jsonb_build_object('success', true, 'org_id', v_id);
END $$;
CREATE FUNCTION core.update_organization(p_org_id uuid, p_name text DEFAULT NULL::text, p_description text DEFAULT NULL::text, p_plan text DEFAULT NULL::text, p_settings jsonb DEFAULT NULL::jsonb, p_is_active boolean DEFAULT NULL::boolean, p_app_id text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public', 'pg_temp' AS $$
BEGIN
  UPDATE core.organizations SET name = COALESCE(p_name, name), is_active = COALESCE(p_is_active, is_active) WHERE id = p_org_id;
  RETURN jsonb_build_object('success', true, 'org_id', p_org_id);
END $$;
CREATE FUNCTION core.delete_organization(p_org_id uuid, p_confirm boolean DEFAULT false)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public' AS $$
BEGIN
  DELETE FROM core.organizations WHERE id = p_org_id AND p_confirm;
  RETURN jsonb_build_object('success', true);
END $$;
CREATE FUNCTION core.update_user_role(p_target_user_id uuid, p_new_app_role text, p_new_business_role text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public' AS $$
BEGIN
  UPDATE core.profiles SET app_role = p_new_app_role WHERE id = p_target_user_id;
  RETURN jsonb_build_object('success', true);
END $$;
CREATE FUNCTION core.update_member_role(p_org_id uuid, p_user_id uuid, p_app_role text, p_business_role text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public' AS $$ BEGIN NULL; END $$;
CREATE FUNCTION core.get_admin_stats(p_org_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public' AS $$ BEGIN RETURN '{}'::jsonb; END $$;
CREATE FUNCTION core.get_invitations(p_org_id uuid DEFAULT NULL::uuid, p_include_inactive boolean DEFAULT false, p_include_expired boolean DEFAULT false)
 RETURNS TABLE(id uuid, org_id uuid, org_name text, code text, label text, max_uses integer, current_uses integer, expires_at timestamp with time zone, default_app_role text, default_business_role text, is_active boolean, is_expired boolean, is_exhausted boolean, created_by uuid, created_by_name text, created_at timestamp with time zone)
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public' AS $$ BEGIN RETURN; END $$;
CREATE FUNCTION core.get_pending_users(p_app_id text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, email text) LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public' AS $$ BEGIN RETURN; END $$;
CREATE FUNCTION core.get_users_for_admin(p_org_id uuid DEFAULT NULL::uuid, p_search text DEFAULT NULL::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0, p_app_id text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, email text) LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'core', 'public' AS $$ BEGIN RETURN; END $$;

-- ── Les neuf enveloppes public : passe-plats SECURITY DEFINER, que la migration ne touche pas ────────────────
CREATE FUNCTION public.create_organization(p_name text, p_slug text DEFAULT NULL::text, p_description text DEFAULT NULL::text, p_plan text DEFAULT 'free'::text, p_settings jsonb DEFAULT NULL::jsonb, p_app_id text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE sql SECURITY DEFINER AS $$ SELECT core.create_organization(p_name, p_slug, p_description, p_plan, p_settings, p_app_id); $$;
CREATE FUNCTION public.update_organization(p_org_id uuid, p_name text DEFAULT NULL::text, p_description text DEFAULT NULL::text, p_plan text DEFAULT NULL::text, p_settings jsonb DEFAULT NULL::jsonb, p_is_active boolean DEFAULT NULL::boolean, p_app_id text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE sql SECURITY DEFINER AS $$ SELECT core.update_organization(p_org_id, p_name, p_description, p_plan, p_settings, p_is_active, p_app_id); $$;
CREATE FUNCTION public.delete_organization(p_org_id uuid, p_confirm boolean DEFAULT false)
 RETURNS jsonb LANGUAGE sql SECURITY DEFINER AS $$ SELECT core.delete_organization(p_org_id, p_confirm); $$;
CREATE FUNCTION public.update_user_role(p_target_user_id uuid, p_new_app_role text, p_new_business_role text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER AS $$
begin
  if core.compte_sur_base_dediee(p_target_user_id) then return core.refus_base_dediee(); end if;
  return core.update_user_role(p_target_user_id, p_new_app_role, p_new_business_role, p_reason);
end $$;
CREATE FUNCTION public.update_member_role(p_org_id uuid, p_user_id uuid, p_app_role text, p_business_role text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$ BEGIN PERFORM core.update_member_role(p_org_id, p_user_id, p_app_role, p_business_role, p_reason); END $$;
CREATE FUNCTION public.get_admin_stats(p_org_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb LANGUAGE sql SECURITY DEFINER AS $$ SELECT core.get_admin_stats(p_org_id); $$;
CREATE FUNCTION public.get_invitations(p_org_id uuid DEFAULT NULL::uuid, p_include_inactive boolean DEFAULT false, p_include_expired boolean DEFAULT false)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN RETURN (SELECT jsonb_agg(row_to_json(r)) FROM core.get_invitations(p_org_id, p_include_inactive, p_include_expired) AS r); END $$;
CREATE FUNCTION public.get_pending_users(p_app_id text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN RETURN (SELECT jsonb_agg(row_to_json(r)) FROM core.get_pending_users(p_app_id) AS r); END $$;
CREATE FUNCTION public.get_users_for_admin(p_org_id uuid DEFAULT NULL::uuid, p_search text DEFAULT NULL::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0, p_app_id text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN RETURN (SELECT jsonb_agg(row_to_json(r)) FROM core.get_users_for_admin(p_org_id, p_search, p_limit, p_offset, p_app_id) AS r); END $$;
