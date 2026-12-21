-- Migración 87: los combos solo tienen stock si TODAS sus plataformas tienen
-- al menos un perfil disponible en cuentas madre activas.
-- Se amplía stock(): agrega filas para los productos "COMBO ..." con
-- disponibles = mínimo de perfiles disponibles entre las plataformas del combo.
-- Si el combo no menciona ninguna plataforma reconocida, se deja visible (1).
CREATE OR REPLACE FUNCTION public.stock()
 RETURNS TABLE(product_id uuid, disponibles bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  RETURN QUERY
  WITH family_counts AS (
    SELECT
      coalesce(public._platform_family(m.plataforma), public._platform_family(p_sub.nombre)) AS fam,
      count(pi.id)::bigint AS cnt
    FROM public.profiles_inventory pi
    JOIN public.mother_accounts m ON m.id = pi.mother_id
    LEFT JOIN public.products p_sub ON p_sub.id = pi.product_id
    WHERE pi.estado = 'disponible'
      AND COALESCE(m.activa, true) IS TRUE
      AND coalesce(public._platform_family(m.plataforma), public._platform_family(p_sub.nombre)) IS NOT NULL
    GROUP BY 1
  ),
  max_full_count AS (
    SELECT count(*)::bigint AS cnt
    FROM public.mother_accounts m
    WHERE COALESCE(m.activa, true) IS TRUE
      AND public._platform_family(m.plataforma) = 'MAX'
      AND (
        SELECT count(*) FROM public.profiles_inventory pi
        WHERE pi.mother_id = m.id AND pi.estado = 'disponible'
      ) >= COALESCE(m.max_perfiles, 5)
      AND NOT EXISTS (
        SELECT 1 FROM public.profiles_inventory pi
        WHERE pi.mother_id = m.id AND pi.estado <> 'disponible'
      )
  ),
  combo_fam AS (
    SELECT pr.id, f.fam
    FROM public.products pr
    JOIN (VALUES
      ('NETFLIX','%NETFLIX%'), ('DISNEY','%DISNEY%'), ('VIX','%VIX%'),
      ('MAX','%MAX%'), ('PARAMOUNT','%PARAMOUNT%'), ('CRUNCHYROLL','%CRUNCHY%'),
      ('PRIME','%PRIME%'), ('TELELATINO','%TELELATINO%'), ('FLUJOTV','%FLUJO%')
    ) AS f(fam, pat) ON upper(pr.nombre) LIKE f.pat
    WHERE pr.activo IS TRUE AND upper(pr.nombre) LIKE '%COMBO%'
  )
  SELECT pr.id AS product_id, COALESCE(fc.cnt, 0)::bigint AS disponibles
  FROM public.products pr
  LEFT JOIN family_counts fc ON fc.fam = public._platform_family(pr.nombre)
  WHERE pr.activo IS TRUE
    AND pr.tipo = 'pantalla'
    AND public._platform_family(pr.nombre) IS NOT NULL
    AND COALESCE(fc.cnt, 0) > 0

  UNION ALL

  SELECT pr.id AS product_id, mfc.cnt AS disponibles
  FROM public.products pr
  CROSS JOIN max_full_count mfc
  WHERE pr.activo IS TRUE
    AND pr.tipo = 'cuenta_completa'
    AND UPPER(pr.nombre) LIKE '%MAX%'
    AND UPPER(pr.nombre) NOT LIKE '%3 CUENTAS%'
    AND mfc.cnt > 0

  UNION ALL

  SELECT pi.product_id, COUNT(*)::bigint AS disponibles
  FROM public.profiles_inventory pi
  JOIN public.mother_accounts m ON m.id = pi.mother_id
  JOIN public.products pr ON pr.id = pi.product_id
  WHERE pi.estado = 'disponible'
    AND pi.product_id IS NOT NULL
    AND pr.activo IS TRUE
    AND COALESCE(m.activa, true) IS TRUE
    AND NOT (pr.tipo = 'pantalla' AND public._platform_family(pr.nombre) IS NOT NULL)
    AND NOT (pr.tipo = 'cuenta_completa' AND UPPER(pr.nombre) LIKE '%MAX%' AND UPPER(pr.nombre) NOT LIKE '%3 CUENTAS%')
  GROUP BY pi.product_id

  UNION ALL

  -- Combos: stock = mínimo entre las plataformas que lo componen
  SELECT cf.id AS product_id, min(COALESCE(fc.cnt, 0))::bigint AS disponibles
  FROM combo_fam cf
  LEFT JOIN family_counts fc ON fc.fam = cf.fam
  GROUP BY cf.id
  HAVING min(COALESCE(fc.cnt, 0)) > 0

  UNION ALL

  -- Combos sin plataforma reconocida en el nombre: se mantienen visibles
  SELECT pr.id AS product_id, 1::bigint AS disponibles
  FROM public.products pr
  WHERE pr.activo IS TRUE AND upper(pr.nombre) LIKE '%COMBO%'
    AND NOT EXISTS (SELECT 1 FROM combo_fam cf WHERE cf.id = pr.id);
END;
$function$;
