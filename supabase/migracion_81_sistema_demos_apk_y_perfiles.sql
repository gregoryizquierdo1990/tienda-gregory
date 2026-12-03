-- ==============================================================================
-- MIGRACIÓN 81: SISTEMA DE DEMOS Y PRUEBAS PARA APK Y PERFILES (PANTALLAS)
-- Fecha: 2026-12-02
-- Autor: Antigravity & Gregory Izquierdo
-- Descripción:
--   1. Crea la tabla public.demos para gestionar demos de APK y Perfiles/Pantallas.
--   2. Registra: cliente_nombre, vendedor_id/vendedor_nombre (si aplica),
--      duracion_valor y duracion_unidad ('horas' | 'dias'), estado y datos_acceso.
--   3. Para Perfiles (Pantallas), solo permite asignar membresías con perfiles
--      en estado 'disponible' (reservando el perfil mientras dure el demo).
--   4. Una vez aprobado por Admin, el revendedor visualiza los datos de acceso
--      completos en su portal.
--   5. Incluye RPCs seguras: aprobar_demo() y finalizar_demo().
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.demos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tipo text NOT NULL CHECK (tipo IN ('perfil', 'apk')),
  product_id uuid REFERENCES public.products(id) ON DELETE SET NULL,
  servicio_nombre text NOT NULL,
  profile_id uuid REFERENCES public.profiles_inventory(id) ON DELETE SET NULL,
  cliente_nombre text NOT NULL,
  cliente_telefono text,
  vendedor_id uuid REFERENCES public.customers(id) ON DELETE SET NULL,
  vendedor_nombre text,
  duracion_valor integer NOT NULL CHECK (duracion_valor > 0),
  duracion_unidad text NOT NULL CHECK (duracion_unidad IN ('horas', 'dias')),
  estado text NOT NULL DEFAULT 'pendiente' CHECK (estado IN ('pendiente', 'activo', 'vencido', 'rechazado', 'convertido', 'cancelado')),
  datos_acceso jsonb DEFAULT '{}'::jsonb,
  inicia_at timestamptz,
  vence_at timestamptz,
  notas text,
  solicitado_por uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  aprobado_por uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_demos_estado ON public.demos(estado);
CREATE INDEX IF NOT EXISTS idx_demos_vendedor ON public.demos(vendedor_id);
CREATE INDEX IF NOT EXISTS idx_demos_profile ON public.demos(profile_id);

ALTER TABLE public.demos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "demos_admin_all" ON public.demos;
CREATE POLICY "demos_admin_all" ON public.demos
  FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "demos_reseller_select" ON public.demos;
CREATE POLICY "demos_reseller_select" ON public.demos
  FOR SELECT USING (
    auth.uid() IS NOT NULL AND (vendedor_id = auth.uid() OR solicitado_por = auth.uid())
  );

DROP POLICY IF EXISTS "demos_reseller_insert" ON public.demos;
CREATE POLICY "demos_reseller_insert" ON public.demos
  FOR INSERT WITH CHECK (
    auth.uid() IS NOT NULL
    AND (vendedor_id = auth.uid() OR solicitado_por = auth.uid())
    AND estado = 'pendiente'
  );

-- RPC para aprobar o activar un Demo (solo Admin)
CREATE OR REPLACE FUNCTION public.aprobar_demo(
  p_demo_id uuid,
  p_profile_id uuid DEFAULT NULL,
  p_datos_acceso jsonb DEFAULT NULL,
  p_duracion_valor integer DEFAULT NULL,
  p_duracion_unidad text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_demo record;
  v_prof record;
  v_enc_key text;
  v_clave text := '';
  v_pin text := '';
  v_val integer;
  v_uni text;
  v_inicia timestamptz := now();
  v_vence timestamptz;
  v_datos jsonb;
  v_target_prof uuid;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'No autorizado';
  END IF;

  SELECT * INTO v_demo FROM public.demos WHERE id = p_demo_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Demo no encontrado';
  END IF;

  v_val := coalesce(p_duracion_valor, v_demo.duracion_valor);
  v_uni := coalesce(p_duracion_unidad, v_demo.duracion_unidad);

  IF v_uni = 'horas' THEN
    v_vence := v_inicia + (v_val || ' hours')::interval;
  ELSE
    v_vence := v_inicia + (v_val || ' days')::interval;
  END IF;

  IF v_demo.tipo = 'perfil' THEN
    v_target_prof := coalesce(p_profile_id, v_demo.profile_id);
    IF v_target_prof IS NULL THEN
      RAISE EXCEPTION 'Debes seleccionar un perfil disponible para aprobar este demo de pantalla';
    END IF;

    SELECT p.*, ma.correo, ma.clave, ma.plataforma
    INTO v_prof
    FROM public.profiles_inventory p
    LEFT JOIN public.mother_accounts ma ON ma.id = p.mother_id
    WHERE p.id = v_target_prof
    FOR UPDATE OF p;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Perfil no encontrado en inventario';
    END IF;

    IF v_prof.estado != 'disponible' AND NOT (v_prof.estado = 'reservado' AND v_demo.profile_id = v_target_prof) THEN
      RAISE EXCEPTION 'El perfil seleccionado ya no está disponible (estado actual: %)', v_prof.estado;
    END IF;

    SELECT enc_key INTO v_enc_key FROM public.secrets LIMIT 1;
    IF v_enc_key IS NOT NULL AND v_prof.clave IS NOT NULL AND v_prof.clave != '' THEN
      BEGIN
        v_clave := pgp_sym_decrypt(decode(v_prof.clave, 'base64'), v_enc_key);
      EXCEPTION WHEN OTHERS THEN
        v_clave := v_prof.clave;
      END;
    END IF;
    IF v_enc_key IS NOT NULL AND v_prof.pin IS NOT NULL AND v_prof.pin != '' THEN
      BEGIN
        v_pin := pgp_sym_decrypt(decode(v_prof.pin, 'base64'), v_enc_key);
      EXCEPTION WHEN OTHERS THEN
        v_pin := v_prof.pin;
      END;
    END IF;

    -- Reservar el perfil durante el tiempo del demo
    UPDATE public.profiles_inventory
    SET estado = 'reservado',
        vendedor_id = v_demo.vendedor_id,
        vendedor = coalesce(v_demo.vendedor_nombre, 'Demo Sede Central'),
        cliente_final = '[DEMO] ' || v_demo.cliente_nombre,
        cliente_telefono = v_demo.cliente_telefono,
        inicia = v_inicia::date,
        vence = v_vence::date
    WHERE id = v_target_prof;

    v_datos := jsonb_build_object(
      'plataforma', coalesce(v_prof.plataforma, v_demo.servicio_nombre),
      'correo', coalesce(v_prof.correo, ''),
      'clave', coalesce(v_clave, ''),
      'nombre_perfil', coalesce(v_prof.nombre_perfil, ''),
      'pin', coalesce(v_pin, '')
    ) || coalesce(p_datos_acceso, '{}'::jsonb);

    UPDATE public.demos
    SET profile_id = v_target_prof,
        duracion_valor = v_val,
        duracion_unidad = v_uni,
        estado = 'activo',
        datos_acceso = v_datos,
        inicia_at = v_inicia,
        vence_at = v_vence,
        aprobado_por = auth.uid()
    WHERE id = p_demo_id;
  ELSE
    -- Demo APK
    v_datos := coalesce(p_datos_acceso, v_demo.datos_acceso, '{}'::jsonb);
    UPDATE public.demos
    SET duracion_valor = v_val,
        duracion_unidad = v_uni,
        estado = 'activo',
        datos_acceso = v_datos,
        inicia_at = v_inicia,
        vence_at = v_vence,
        aprobado_por = auth.uid()
    WHERE id = p_demo_id;
  END IF;

  RETURN jsonb_build_object('ok', true, 'demo_id', p_demo_id, 'vence_at', v_vence, 'datos_acceso', v_datos);
END;
$$;

GRANT EXECUTE ON FUNCTION public.aprobar_demo(uuid, uuid, jsonb, integer, text) TO authenticated;

-- RPC para finalizar, vencer, cancelar o marcar como convertido un Demo (solo Admin)
CREATE OR REPLACE FUNCTION public.finalizar_demo(
  p_demo_id uuid,
  p_nuevo_estado text DEFAULT 'vencido'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_demo record;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'No autorizado';
  END IF;

  IF p_nuevo_estado NOT IN ('vencido', 'rechazado', 'convertido', 'cancelado') THEN
    RAISE EXCEPTION 'Estado destino inválido';
  END IF;

  SELECT * INTO v_demo FROM public.demos WHERE id = p_demo_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Demo no encontrado';
  END IF;

  UPDATE public.demos
  SET estado = p_nuevo_estado
  WHERE id = p_demo_id;

  -- Si tenía un perfil reservado y no fue convertido a venta definitiva, liberarlo
  IF v_demo.profile_id IS NOT NULL AND p_nuevo_estado != 'convertido' THEN
    UPDATE public.profiles_inventory
    SET estado = 'disponible',
        vendedor_id = NULL,
        vendedor = NULL,
        cliente_final = NULL,
        cliente_telefono = NULL,
        assigned_customer_id = NULL,
        inicia = NULL,
        vence = NULL
    WHERE id = v_demo.profile_id
      AND estado = 'reservado';
  END IF;

  RETURN jsonb_build_object('ok', true, 'demo_id', p_demo_id, 'estado', p_nuevo_estado);
END;
$$;

GRANT EXECUTE ON FUNCTION public.finalizar_demo(uuid, text) TO authenticated;
