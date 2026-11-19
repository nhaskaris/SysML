-- Makes DELETE /projects/{id} work on the SysML v2 API Services database.
--
-- Cause: the API deletes only the `project` row, but `commit`, `branch`, `tag`, ... rows still
-- reference it, so PostgreSQL rejects it ("violates foreign key constraint ... on table commit")
-- and the API answers HTTP 500. This turns the project-owned foreign keys into ON DELETE CASCADE.
--
-- project.defaultbranch_id -> branch stays as it is; branch.head_id -> commit becomes ON DELETE SET NULL
-- (otherwise the commits cannot be removed while a branch still points at them).
-- Element data (dataversion / dataidentity) is not removed: identities can be shared between
-- projects (e.g. user projects cloned from the library), so it is never deleted here.
--
-- Safe to run more than once. Run once per database:
--   docker exec -i sysml2-postgres psql -U postgres -d sysml2 < scripts/enable-project-delete.sql
DO $$
DECLARE
  r record;
  parents text[] := ARRAY['project', 'branch', 'commit', 'tag'];
  seen text[] := ARRAY[]::text[];
  changed boolean := true;
BEGIN
  -- repeat until no more tables hang (directly or through other tables) below project/commit/branch/tag
  WHILE changed LOOP
    changed := false;
    FOR r IN
      SELECT c.oid, c.conname, c.conrelid::regclass::text AS tbl, c.confrelid::regclass::text AS ref,
             pg_get_constraintdef(c.oid) AS def
      FROM pg_constraint c
      WHERE c.contype = 'f' AND c.confrelid::regclass::text = ANY(parents)
        AND NOT (c.conrelid::regclass::text = 'project' AND c.confrelid::regclass::text = 'branch')
    LOOP
      IF NOT (r.conname::text = ANY(seen)) THEN
        seen := seen || r.conname::text;
        changed := true;
        IF r.tbl <> ALL(parents) THEN parents := parents || r.tbl; END IF;
        IF r.def NOT LIKE '%ON DELETE%' THEN
          EXECUTE format('ALTER TABLE %I DROP CONSTRAINT %I', r.tbl, r.conname);
          EXECUTE format('ALTER TABLE %I ADD CONSTRAINT %I %s ON DELETE %s', r.tbl, r.conname, r.def,
                         CASE WHEN r.tbl = 'branch' AND r.def LIKE '%head_id%' THEN 'SET NULL' ELSE 'CASCADE' END);
          RAISE NOTICE 'updated: % on %', r.conname, r.tbl;
        END IF;
      END IF;
    END LOOP;
  END LOOP;
END $$;
