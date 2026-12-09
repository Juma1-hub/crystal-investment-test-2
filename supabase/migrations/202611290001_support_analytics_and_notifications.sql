-- CRYSTAL INVESTMENTS: investor support chat, administrator chat history,
-- database-backed site analytics and web-push subscriptions.
-- Forward-only additions. Does not update, delete, reconcile or rewrite any
-- existing investor, financial, allocation, ledger, payout or audit records.
-- Review prerequisites and apply to a staging clone before the live project.

DO $$
BEGIN
  IF to_regprocedure('public.crystal_admin_has_permission(text)') IS NULL
     OR to_regclass('public.crystal_admin_memberships') IS NULL
     OR to_regclass('public.investor_profiles') IS NULL
     OR to_regclass('public.crystal_admin_conversations') IS NULL
     OR to_regclass('public.crystal_admin_audit_log') IS NULL
     OR to_regclass('public.investor_ledger_entries') IS NULL
     OR to_regclass('public.investment_daily_accruals') IS NULL
     OR to_regclass('public.deposit_requests') IS NULL
     OR to_regclass('public.withdrawal_requests') IS NULL
     OR to_regclass('public.investment_distributions') IS NULL
     OR to_regclass('public.investment_allocations') IS NULL
     OR to_regclass('public.investment_opportunities') IS NULL
     OR to_regclass('public.admin_memberships') IS NULL
     OR to_regclass('storage.buckets') IS NULL
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_profiles' AND column_name='id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_profiles' AND column_name='full_name')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_memberships' AND column_name='role')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_memberships' AND column_name='user_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_memberships' AND column_name='is_active')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='admin_memberships' AND column_name='status')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_opportunities' AND column_name='status')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_opportunities' AND column_name='currency')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_daily_accruals' AND column_name='accrual_date')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_daily_accruals' AND column_name='investor_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_conversations' AND column_name='archived_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_conversations' AND column_name='sender_email')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_conversations' AND column_name='sender_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_conversations' AND column_name='message')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='crystal_admin_conversations' AND column_name='created_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='investor_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='effective_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='entry_type')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='amount')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='currency')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='source_type')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='source_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investor_ledger_entries' AND column_name='created_by')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_daily_accruals' AND column_name='currency')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_daily_accruals' AND column_name='amount')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='deposit_requests' AND column_name='currency')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='deposit_requests' AND column_name='status')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='deposit_requests' AND column_name='created_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='deposit_requests' AND column_name='id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='withdrawal_requests' AND column_name='currency')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='withdrawal_requests' AND column_name='status')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='withdrawal_requests' AND column_name='created_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='withdrawal_requests' AND column_name='id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='withdrawal_requests' AND column_name='amount')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='withdrawal_requests' AND column_name='investor_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='distribution_date')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='approved_by')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='paid_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='description')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='allocation_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='investor_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='amount')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='currency')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='status')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_distributions' AND column_name='created_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_allocations' AND column_name='project_name')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_allocations' AND column_name='status')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_allocations' AND column_name='amount')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_allocations' AND column_name='currency')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='investment_allocations' AND column_name='investor_id') THEN
    RAISE EXCEPTION 'CRYSTAL support and analytics prerequisites are missing. Inspect the live schema and migration history before applying.';
  END IF;
END $$;


-- The legacy crystal_is_supa_admin() helper reads the retired admin_memberships
-- table. Use the current crystal_admin_memberships table and require AAL2 for
-- Supa Admin-only aggregates and global announcements.
CREATE OR REPLACE FUNCTION public.crystal_is_supa_admin_v2()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT auth.jwt()->>'aal')='aal2',false)
    AND EXISTS (
      SELECT 1 FROM public.crystal_admin_memberships m
      WHERE m.user_id=(SELECT auth.uid()) AND m.role='Supa Admin' AND m.is_active=true
    );
$$;
REVOKE ALL ON FUNCTION public.crystal_is_supa_admin_v2() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.crystal_is_supa_admin_v2() TO authenticated;

-- ---------------------------------------------------------------------------
-- Investor support conversations
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.crystal_support_threads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  investor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  subject text NOT NULL CHECK (length(trim(subject)) BETWEEN 1 AND 180),
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open','closed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.crystal_support_thread_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id uuid NOT NULL REFERENCES public.crystal_support_threads(id) ON DELETE RESTRICT,
  sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  sender_role text NOT NULL CHECK (sender_role IN ('investor','support')),
  message text NOT NULL CHECK (length(trim(message)) BETWEEN 1 AND 5000),
  created_at timestamptz NOT NULL DEFAULT now(),
  edited_at timestamptz,
  deleted_at timestamptz,
  read_by_investor_at timestamptz,
  read_by_admin_at timestamptz
);

CREATE INDEX IF NOT EXISTS crystal_support_threads_investor_updated_idx
  ON public.crystal_support_threads(investor_id, updated_at DESC);
CREATE INDEX IF NOT EXISTS crystal_support_messages_thread_created_idx
  ON public.crystal_support_thread_messages(thread_id, created_at);
CREATE INDEX IF NOT EXISTS crystal_support_messages_unread_investor_idx
  ON public.crystal_support_thread_messages(thread_id, sender_role, read_by_investor_at)
  WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS crystal_support_messages_unread_admin_idx
  ON public.crystal_support_thread_messages(thread_id, sender_role, read_by_admin_at)
  WHERE deleted_at IS NULL;

ALTER TABLE public.crystal_support_threads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crystal_support_thread_messages ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Investors and support staff read support threads" ON public.crystal_support_threads;
CREATE POLICY "Investors and support staff read support threads"
  ON public.crystal_support_threads FOR SELECT TO authenticated
  USING (investor_id = (SELECT auth.uid()) OR public.crystal_admin_has_permission('support'));
DROP POLICY IF EXISTS "Thread participants read support messages" ON public.crystal_support_thread_messages;
CREATE POLICY "Thread participants read support messages"
  ON public.crystal_support_thread_messages FOR SELECT TO authenticated
  USING (EXISTS (
    SELECT 1 FROM public.crystal_support_threads t
    WHERE t.id = thread_id
      AND (t.investor_id = (SELECT auth.uid()) OR public.crystal_admin_has_permission('support'))
  ));
REVOKE ALL ON public.crystal_support_threads, public.crystal_support_thread_messages FROM anon, authenticated;
GRANT SELECT ON public.crystal_support_threads, public.crystal_support_thread_messages TO authenticated;
GRANT ALL ON public.crystal_support_threads, public.crystal_support_thread_messages TO service_role;

CREATE OR REPLACE FUNCTION public.investor_list_support_threads()
RETURNS TABLE(id uuid, subject text, status text, unread_count bigint, last_message text, updated_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  RETURN QUERY
  SELECT t.id, t.subject, t.status,
    (SELECT count(*) FROM public.crystal_support_thread_messages m
      WHERE m.thread_id=t.id AND m.sender_role='support' AND m.read_by_investor_at IS NULL AND m.deleted_at IS NULL),
    (SELECT left(m.message,180) FROM public.crystal_support_thread_messages m
      WHERE m.thread_id=t.id AND m.deleted_at IS NULL ORDER BY m.created_at DESC LIMIT 1),
    t.updated_at
  FROM public.crystal_support_threads t
  WHERE t.investor_id=(SELECT auth.uid())
  ORDER BY t.updated_at DESC;
END;
$$;
REVOKE ALL ON FUNCTION public.investor_list_support_threads() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_list_support_threads() TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_create_support_thread(p_subject text, p_message text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_thread uuid; v_user uuid := (SELECT auth.uid());
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF length(trim(coalesce(p_subject,''))) NOT BETWEEN 1 AND 180
     OR length(trim(coalesce(p_message,''))) NOT BETWEEN 2 AND 5000 THEN
    RAISE EXCEPTION 'Enter a subject and message';
  END IF;
  INSERT INTO public.crystal_support_threads(investor_id,subject)
  VALUES(v_user,trim(p_subject)) RETURNING id INTO v_thread;
  INSERT INTO public.crystal_support_thread_messages(thread_id,sender_id,sender_role,message)
  VALUES(v_thread,v_user,'investor',trim(p_message));
  UPDATE public.crystal_support_threads SET updated_at=now() WHERE id=v_thread;
  RETURN v_thread;
END;
$$;
REVOKE ALL ON FUNCTION public.investor_create_support_thread(text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_create_support_thread(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_send_support_message(p_thread_id uuid, p_message text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_id uuid; v_user uuid := (SELECT auth.uid());
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF length(trim(coalesce(p_message,''))) NOT BETWEEN 1 AND 5000 THEN RAISE EXCEPTION 'Message is required'; END IF;
  PERFORM 1 FROM public.crystal_support_threads t
    WHERE t.id=p_thread_id AND t.investor_id=v_user FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Support conversation not found'; END IF;
  INSERT INTO public.crystal_support_thread_messages(thread_id,sender_id,sender_role,message)
  VALUES(p_thread_id,v_user,'investor',trim(p_message)) RETURNING id INTO v_id;
  UPDATE public.crystal_support_threads SET status='open',updated_at=now() WHERE id=p_thread_id;
  RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.investor_send_support_message(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_send_support_message(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_list_support_thread_messages(p_thread_id uuid)
RETURNS TABLE(id uuid,sender_id uuid,sender_role text,message text,created_at timestamptz,edited_at timestamptz,deleted_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS(SELECT 1 FROM public.crystal_support_threads t WHERE t.id=p_thread_id AND t.investor_id=(SELECT auth.uid())) THEN
    RAISE EXCEPTION 'Support conversation not found';
  END IF;
  RETURN QUERY SELECT m.id,m.sender_id,m.sender_role,
    CASE WHEN m.deleted_at IS NULL THEN m.message ELSE 'This message was removed.' END,
    m.created_at,m.edited_at,m.deleted_at
  FROM public.crystal_support_thread_messages m
  WHERE m.thread_id=p_thread_id ORDER BY m.created_at;
END;
$$;
REVOKE ALL ON FUNCTION public.investor_list_support_thread_messages(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_list_support_thread_messages(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_mark_support_thread_read(p_thread_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_count integer;
BEGIN
  IF NOT EXISTS(SELECT 1 FROM public.crystal_support_threads t WHERE t.id=p_thread_id AND t.investor_id=(SELECT auth.uid())) THEN
    RAISE EXCEPTION 'Support conversation not found';
  END IF;
  UPDATE public.crystal_support_thread_messages SET read_by_investor_at=now()
  WHERE thread_id=p_thread_id AND sender_role='support' AND read_by_investor_at IS NULL AND deleted_at IS NULL;
  GET DIAGNOSTICS v_count=ROW_COUNT;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.investor_mark_support_thread_read(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_mark_support_thread_read(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_get_support_unread_count()
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT count(*) FROM public.crystal_support_thread_messages m
  JOIN public.crystal_support_threads t ON t.id=m.thread_id
  WHERE t.investor_id=(SELECT auth.uid()) AND m.sender_role='support'
    AND m.read_by_investor_at IS NULL AND m.deleted_at IS NULL;
$$;
REVOKE ALL ON FUNCTION public.investor_get_support_unread_count() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_get_support_unread_count() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_support_threads()
RETURNS TABLE(id uuid,subject text,investor_name text,investor_email text,status text,unread_count bigint,last_message text,updated_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN RAISE EXCEPTION 'Support permission required'; END IF;
  RETURN QUERY
  SELECT t.id,t.subject,coalesce(nullif(p.full_name,''),'Investor'),coalesce(u.email,''),t.status,
    (SELECT count(*) FROM public.crystal_support_thread_messages m
      WHERE m.thread_id=t.id AND m.sender_role='investor' AND m.read_by_admin_at IS NULL AND m.deleted_at IS NULL),
    (SELECT left(m.message,180) FROM public.crystal_support_thread_messages m
      WHERE m.thread_id=t.id AND m.deleted_at IS NULL ORDER BY m.created_at DESC LIMIT 1),t.updated_at
  FROM public.crystal_support_threads t
  LEFT JOIN public.investor_profiles p ON p.id=t.investor_id
  LEFT JOIN auth.users u ON u.id=t.investor_id
  ORDER BY t.updated_at DESC;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_list_support_threads() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_support_threads() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_support_thread_messages(p_thread_id uuid)
RETURNS TABLE(id uuid,sender_id uuid,sender_role text,message text,created_at timestamptz,edited_at timestamptz,deleted_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN RAISE EXCEPTION 'Support permission required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.crystal_support_threads t WHERE t.id=p_thread_id) THEN RAISE EXCEPTION 'Support conversation not found'; END IF;
  RETURN QUERY SELECT m.id,m.sender_id,m.sender_role,
    CASE WHEN m.deleted_at IS NULL THEN m.message ELSE 'This message was removed.' END,
    m.created_at,m.edited_at,m.deleted_at
  FROM public.crystal_support_thread_messages m WHERE m.thread_id=p_thread_id ORDER BY m.created_at;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_list_support_thread_messages(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_support_thread_messages(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_mark_support_thread_read(p_thread_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_count integer;
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN RAISE EXCEPTION 'Support permission required'; END IF;
  UPDATE public.crystal_support_thread_messages SET read_by_admin_at=now()
  WHERE thread_id=p_thread_id AND sender_role='investor' AND read_by_admin_at IS NULL AND deleted_at IS NULL;
  GET DIAGNOSTICS v_count=ROW_COUNT;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_mark_support_thread_read(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_mark_support_thread_read(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_get_support_unread_count()
RETURNS bigint LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN RAISE EXCEPTION 'Support permission required'; END IF;
  RETURN (SELECT count(*) FROM public.crystal_support_thread_messages m
    WHERE m.sender_role='investor' AND m.read_by_admin_at IS NULL AND m.deleted_at IS NULL);
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_support_unread_count() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_support_unread_count() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_send_support_reply(p_thread_id uuid,p_message text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_id uuid; v_user uuid := (SELECT auth.uid());
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN RAISE EXCEPTION 'Support permission required'; END IF;
  IF length(trim(coalesce(p_message,''))) NOT BETWEEN 1 AND 5000 THEN RAISE EXCEPTION 'Message is required'; END IF;
  PERFORM 1 FROM public.crystal_support_threads t WHERE t.id=p_thread_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Support conversation not found'; END IF;
  INSERT INTO public.crystal_support_thread_messages(thread_id,sender_id,sender_role,message)
  VALUES(p_thread_id,v_user,'support',trim(p_message)) RETURNING id INTO v_id;
  UPDATE public.crystal_support_threads SET status='open',updated_at=now() WHERE id=p_thread_id;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id)
  VALUES(v_user,'support_reply_sent','support_thread_message',v_id::text);
  RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_send_support_reply(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_send_support_reply(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_update_support_thread_message(p_message_id uuid,p_message text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_thread uuid;
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN RAISE EXCEPTION 'Support permission required'; END IF;
  IF length(trim(coalesce(p_message,''))) NOT BETWEEN 1 AND 5000 THEN RAISE EXCEPTION 'Message is required'; END IF;
  UPDATE public.crystal_support_thread_messages SET message=trim(p_message),edited_at=now()
  WHERE id=p_message_id AND sender_id=(SELECT auth.uid()) AND sender_role='support' AND deleted_at IS NULL
  RETURNING thread_id INTO v_thread;
  IF NOT FOUND THEN RAISE EXCEPTION 'Only your own active support messages can be edited'; END IF;
  UPDATE public.crystal_support_threads SET updated_at=now() WHERE id=v_thread;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id)
  VALUES((SELECT auth.uid()),'support_message_edited','support_thread_message',p_message_id::text);
END;
$$;
REVOKE ALL ON FUNCTION public.admin_update_support_thread_message(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_support_thread_message(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_soft_delete_support_thread_message(p_message_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_thread uuid;
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN RAISE EXCEPTION 'Support permission required'; END IF;
  UPDATE public.crystal_support_thread_messages SET deleted_at=now()
  WHERE id=p_message_id AND sender_id=(SELECT auth.uid()) AND sender_role='support' AND deleted_at IS NULL
  RETURNING thread_id INTO v_thread;
  IF NOT FOUND THEN RAISE EXCEPTION 'Only your own active support messages can be removed'; END IF;
  UPDATE public.crystal_support_threads SET updated_at=now() WHERE id=v_thread;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id)
  VALUES((SELECT auth.uid()),'support_message_soft_deleted','support_thread_message',p_message_id::text);
END;
$$;
REVOKE ALL ON FUNCTION public.admin_soft_delete_support_thread_message(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_soft_delete_support_thread_message(uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- Administrator conversation history with sender IDs for chat alignment.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_list_conversation_history_v2()
RETURNS TABLE(id uuid,sender_id uuid,sender_label text,message text,created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_supa boolean;
BEGIN
  IF NOT public.crystal_admin_has_permission('admin_conversations') THEN
    RAISE EXCEPTION 'Administrator conversations permission required';
  END IF;
  v_supa:=public.crystal_is_supa_admin_v2();
  RETURN QUERY
  SELECT c.id,c.sender_id,
    CASE WHEN v_supa THEN coalesce(nullif(p.full_name,''),nullif(c.sender_email,''),'Administrator')
      ELSE CASE WHEN coalesce(c.sender_email,'')='' THEN 'Administrator'
        ELSE left(split_part(c.sender_email,'@',1),1)||repeat('*',greatest(length(split_part(c.sender_email,'@',1))-2,1))||right(split_part(c.sender_email,'@',1),1)||'@'||split_part(c.sender_email,'@',2) END END,
    c.message,c.created_at
  FROM public.crystal_admin_conversations c
  LEFT JOIN public.investor_profiles p ON p.id=c.sender_id
  WHERE c.archived_at IS NULL
  ORDER BY c.created_at ASC LIMIT 500;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_list_conversation_history_v2() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_conversation_history_v2() TO authenticated;

-- ---------------------------------------------------------------------------
-- Supabase-backed traffic and authentication analytics.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.crystal_site_traffic_events (
  id bigint GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  session_id uuid NOT NULL,
  path text NOT NULL CHECK (length(path) BETWEEN 1 AND 512),
  visited_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS crystal_site_traffic_visited_idx ON public.crystal_site_traffic_events(visited_at DESC);
CREATE INDEX IF NOT EXISTS crystal_site_traffic_session_idx ON public.crystal_site_traffic_events(session_id,visited_at DESC);

CREATE TABLE IF NOT EXISTS public.crystal_auth_activity_events (
  id bigint GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL CHECK (event_type IN ('sign_up','sign_in')),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS crystal_auth_activity_date_idx ON public.crystal_auth_activity_events(event_type,created_at DESC);
ALTER TABLE public.investment_daily_accruals
  ADD COLUMN IF NOT EXISTS redeemed_amount numeric(20,6) NOT NULL DEFAULT 0;
ALTER TABLE public.crystal_site_traffic_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crystal_auth_activity_events ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Supa Admins read site traffic events" ON public.crystal_site_traffic_events;
CREATE POLICY "Supa Admins read site traffic events" ON public.crystal_site_traffic_events
  FOR SELECT TO authenticated USING (public.crystal_is_supa_admin_v2());
DROP POLICY IF EXISTS "Supa Admins read authentication activity events" ON public.crystal_auth_activity_events;
CREATE POLICY "Supa Admins read authentication activity events" ON public.crystal_auth_activity_events
  FOR SELECT TO authenticated USING (public.crystal_is_supa_admin_v2());
REVOKE ALL ON public.crystal_site_traffic_events,public.crystal_auth_activity_events FROM anon,authenticated;
GRANT SELECT ON public.crystal_site_traffic_events,public.crystal_auth_activity_events TO authenticated;
GRANT ALL ON public.crystal_site_traffic_events,public.crystal_auth_activity_events TO service_role;

CREATE OR REPLACE FUNCTION public.track_public_site_visit(p_path text,p_session_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_path text:=left(trim(coalesce(p_path,'')),512);
BEGIN
  IF p_session_id IS NULL OR v_path !~ '^/' OR v_path LIKE '/admin%' OR v_path LIKE '/investor%' OR v_path LIKE '/login%' OR v_path LIKE '/register%' THEN
    RETURN;
  END IF;
  IF EXISTS(SELECT 1 FROM public.crystal_site_traffic_events e
    WHERE e.session_id=p_session_id AND e.path=v_path AND e.visited_at>now()-interval '15 seconds') THEN
    RETURN;
  END IF;
  INSERT INTO public.crystal_site_traffic_events(session_id,path) VALUES(p_session_id,v_path);
END;
$$;
REVOKE ALL ON FUNCTION public.track_public_site_visit(text,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.track_public_site_visit(text,uuid) TO anon,authenticated;

CREATE OR REPLACE FUNCTION public.track_authenticated_sign_in()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_user uuid:=(SELECT auth.uid());
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.crystal_auth_activity_events e
    WHERE e.user_id=v_user AND e.event_type='sign_in' AND e.created_at>now()-interval '10 minutes') THEN
    INSERT INTO public.crystal_auth_activity_events(user_id,event_type) VALUES(v_user,'sign_in');
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.track_authenticated_sign_in() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.track_authenticated_sign_in() TO authenticated;

CREATE OR REPLACE FUNCTION public.crystal_record_signup_analytics()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.crystal_auth_activity_events(user_id,event_type) VALUES(NEW.id,'sign_up');
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.crystal_record_signup_analytics() FROM PUBLIC,anon,authenticated;
DROP TRIGGER IF EXISTS crystal_record_signup_analytics_after_auth_insert ON auth.users;
CREATE TRIGGER crystal_record_signup_analytics_after_auth_insert
AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.crystal_record_signup_analytics();

-- Reservation-aware investor balances. This read-only RPC subtracts active
-- allocations and outstanding withdrawal reservations and excludes redeemed earnings.
CREATE OR REPLACE FUNCTION public.investor_get_account_balances_v2()
RETURNS TABLE(currency text,available_balance numeric,invested_capital numeric,accumulated_interest numeric,total_account_value numeric)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH currencies AS (
    SELECT l.currency FROM public.investor_ledger_entries l WHERE l.investor_id=(SELECT auth.uid())
    UNION SELECT a.currency FROM public.investment_allocations a WHERE a.investor_id=(SELECT auth.uid())
    UNION SELECT d.currency FROM public.investment_daily_accruals d WHERE d.investor_id=(SELECT auth.uid())
    UNION SELECT w.currency FROM public.withdrawal_requests w WHERE w.investor_id=(SELECT auth.uid())
  ), balances AS (
    SELECT c.currency,
      coalesce((SELECT sum(CASE WHEN l.entry_type='Credit' THEN l.amount ELSE -l.amount END)
        FROM public.investor_ledger_entries l WHERE l.investor_id=(SELECT auth.uid()) AND l.currency=c.currency),0)::numeric AS ledger_cash,
      coalesce((SELECT sum(a.amount) FROM public.investment_allocations a
        WHERE a.investor_id=(SELECT auth.uid()) AND a.currency=c.currency AND lower(a.status)='active'),0)::numeric AS principal,
      coalesce((SELECT sum(a.amount) FROM public.investment_allocations a
        WHERE a.investor_id=(SELECT auth.uid()) AND a.currency=c.currency AND lower(a.status) IN ('pending','approved','active')),0)::numeric AS reserved_allocations,
      coalesce((SELECT sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0)) FROM public.investment_daily_accruals d
        WHERE d.investor_id=(SELECT auth.uid()) AND d.currency=c.currency),0)::numeric AS interest,
      coalesce((SELECT sum(w.amount) FROM public.withdrawal_requests w
        WHERE w.investor_id=(SELECT auth.uid()) AND w.currency=c.currency
          AND lower(w.status) IN ('pending','submitted','under review','under_review','approved','processing')),0)::numeric AS reserved_withdrawals
    FROM currencies c
  )
  SELECT b.currency,b.ledger_cash-b.reserved_allocations-b.reserved_withdrawals+b.interest,
    b.principal,b.interest,b.ledger_cash+b.interest
  FROM balances b ORDER BY b.currency;
$$;
REVOKE ALL ON FUNCTION public.investor_get_account_balances_v2() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.investor_get_account_balances_v2() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_get_platform_analytics()
RETURNS TABLE(
  site_traffic_today bigint,
  unique_visitors_today bigint,
  signups_today bigint,
  signins_today bigint,
  transactions_today bigint,
  total_platform_balance_kes numeric,
  total_investor_account_value_kes numeric,
  net_ledger_cash_kes numeric,
  generated_at timestamptz
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_supa boolean;
BEGIN
  v_supa:=public.crystal_is_supa_admin_v2();
  IF NOT v_supa AND NOT public.crystal_admin_has_permission('analytics') THEN
    RAISE EXCEPTION 'Analytics permission required';
  END IF;
  RETURN QUERY
  WITH kenya_day AS (SELECT (now() AT TIME ZONE 'Africa/Nairobi')::date AS d),
  traffic AS (
    SELECT count(*)::bigint AS visits,count(DISTINCT e.session_id)::bigint AS visitors
    FROM public.crystal_site_traffic_events e,kenya_day k
    WHERE (e.visited_at AT TIME ZONE 'Africa/Nairobi')::date=k.d
  ), auth_events AS (
    SELECT count(*) FILTER(WHERE e.event_type='sign_up')::bigint AS signups,
           count(*) FILTER(WHERE e.event_type='sign_in')::bigint AS signins
    FROM public.crystal_auth_activity_events e,kenya_day k
    WHERE (e.created_at AT TIME ZONE 'Africa/Nairobi')::date=k.d
  ), transactions AS (
    SELECT count(*)::bigint AS n FROM (
      SELECT 'deposit:'||d.id::text AS transaction_key
      FROM public.deposit_requests d,kenya_day k
      WHERE (d.created_at AT TIME ZONE 'Africa/Nairobi')::date=k.d
      UNION
      SELECT 'withdrawal:'||w.id::text
      FROM public.withdrawal_requests w,kenya_day k
      WHERE (w.created_at AT TIME ZONE 'Africa/Nairobi')::date=k.d
      UNION
      SELECT coalesce(l.source_type,'ledger')||':'||coalesce(l.source_id::text,l.id::text)
      FROM public.investor_ledger_entries l,kenya_day k
      WHERE (l.effective_at AT TIME ZONE 'Africa/Nairobi')::date=k.d
        AND (l.source_type NOT IN ('Deposit','Withdrawal') OR l.source_id IS NULL)
    ) activity
  ), ledger AS (
    SELECT coalesce(sum(CASE WHEN lower(l.entry_type)='credit' THEN l.amount ELSE -l.amount END),0)::numeric AS cash
    FROM public.investor_ledger_entries l WHERE l.currency='KES'
  ), earnings AS (
    SELECT coalesce(sum(d.amount),0)::numeric AS amount
    FROM public.investment_daily_accruals d WHERE d.currency='KES'
  )
  SELECT t.visits,t.visitors,a.signups,a.signins,x.n,
    CASE WHEN v_supa THEN l.cash+e.amount ELSE NULL END,
    CASE WHEN v_supa THEN l.cash+e.amount ELSE NULL END,
    CASE WHEN v_supa THEN l.cash ELSE NULL END,
    now()
  FROM traffic t CROSS JOIN auth_events a CROSS JOIN transactions x CROSS JOIN ledger l CROSS JOIN earnings e;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_platform_analytics() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_platform_analytics() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_get_analytics_summary()
RETURNS TABLE(currency text,approved_deposits numeric,approved_withdrawals numeric,pending_deposits bigint,pending_withdrawals bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT public.crystal_admin_has_permission('analytics') THEN RAISE EXCEPTION 'Analytics permission required'; END IF;
  RETURN QUERY
  WITH currencies AS (
    SELECT l.currency FROM public.investor_ledger_entries l
    UNION SELECT d.currency FROM public.deposit_requests d WHERE lower(d.status) IN ('pending','submitted','under review','under_review','processing')
    UNION SELECT w.currency FROM public.withdrawal_requests w WHERE lower(w.status) IN ('pending','submitted','under review','under_review','processing')
  ), posted AS (
    SELECT l.currency,
      coalesce(sum(l.amount) FILTER(WHERE l.source_type='Deposit' AND l.entry_type='Credit'),0)::numeric AS deposits,
      coalesce(sum(l.amount) FILTER(WHERE l.source_type='Withdrawal' AND l.entry_type='Debit'),0)::numeric AS withdrawals
    FROM public.investor_ledger_entries l GROUP BY l.currency
  ), pending AS (
    SELECT r.currency,count(*) FILTER(WHERE r.kind='deposit')::bigint AS deposits,
      count(*) FILTER(WHERE r.kind='withdrawal')::bigint AS withdrawals
    FROM (
      SELECT d.currency,'deposit'::text AS kind FROM public.deposit_requests d WHERE lower(d.status) IN ('pending','submitted','under review','under_review','processing')
      UNION ALL
      SELECT w.currency,'withdrawal'::text FROM public.withdrawal_requests w WHERE lower(w.status) IN ('pending','submitted','under review','under_review','processing')
    ) r GROUP BY r.currency
  )
  SELECT c.currency,coalesce(pst.deposits,0),coalesce(pst.withdrawals,0),coalesce(pnd.deposits,0),coalesce(pnd.withdrawals,0)
  FROM currencies c LEFT JOIN posted pst ON pst.currency=c.currency LEFT JOIN pending pnd ON pnd.currency=c.currency
  ORDER BY c.currency;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_analytics_summary() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_analytics_summary() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_get_daily_transaction_history(p_days integer DEFAULT 30)
RETURNS TABLE(transaction_date date,currency text,transaction_count bigint,deposit_total numeric,withdrawal_total numeric)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT public.crystal_admin_has_permission('analytics') THEN RAISE EXCEPTION 'Analytics permission required'; END IF;
  IF p_days IS NULL OR p_days<1 OR p_days>365 THEN RAISE EXCEPTION 'History window must be between 1 and 365 days'; END IF;
  RETURN QUERY
  SELECT (l.effective_at AT TIME ZONE 'Africa/Nairobi')::date,l.currency,count(*)::bigint,
    coalesce(sum(l.amount) FILTER(WHERE l.source_type='Deposit' AND l.entry_type='Credit'),0)::numeric,
    coalesce(sum(l.amount) FILTER(WHERE l.source_type='Withdrawal' AND l.entry_type='Debit'),0)::numeric
  FROM public.investor_ledger_entries l
  WHERE l.effective_at>=(((now() AT TIME ZONE 'Africa/Nairobi')::date-p_days)::timestamp AT TIME ZONE 'Africa/Nairobi')
  GROUP BY (l.effective_at AT TIME ZONE 'Africa/Nairobi')::date,l.currency
  ORDER BY 1 DESC,l.currency;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_daily_transaction_history(integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_daily_transaction_history(integer) TO authenticated;

-- ---------------------------------------------------------------------------
-- Push subscriptions and administrator announcements.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.crystal_push_subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  endpoint text NOT NULL UNIQUE,
  subscription jsonb NOT NULL CHECK (jsonb_typeof(subscription)='object'),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  disabled_at timestamptz
);
CREATE INDEX IF NOT EXISTS crystal_push_subscriptions_active_user_idx
  ON public.crystal_push_subscriptions(user_id) WHERE disabled_at IS NULL;
ALTER TABLE public.crystal_push_subscriptions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.crystal_push_subscriptions FROM anon,authenticated;
GRANT ALL ON public.crystal_push_subscriptions TO service_role;

CREATE TABLE IF NOT EXISTS public.crystal_general_notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  title text NOT NULL CHECK (length(trim(title)) BETWEEN 3 AND 120),
  body text NOT NULL CHECK (length(trim(body)) BETWEEN 3 AND 1000),
  audience text NOT NULL DEFAULT 'all_investors' CHECK (audience='all_investors'),
  status text NOT NULL DEFAULT 'queued' CHECK (status IN ('queued','sending','sent','partial','failed')),
  queued_count integer NOT NULL DEFAULT 0,
  delivered_count integer NOT NULL DEFAULT 0,
  failed_count integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz
);
ALTER TABLE public.crystal_general_notifications ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.crystal_general_notifications FROM anon,authenticated;
GRANT ALL ON public.crystal_general_notifications TO service_role;

CREATE OR REPLACE FUNCTION public.investor_register_push_subscription(p_subscription jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_id uuid; v_endpoint text;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  v_endpoint:=trim(coalesce(p_subscription->>'endpoint',''));
  IF v_endpoint !~ '^https://' OR length(v_endpoint)>2048
     OR coalesce(p_subscription->'keys'->>'p256dh','')='' OR coalesce(p_subscription->'keys'->>'auth','')='' THEN
    RAISE EXCEPTION 'Invalid push subscription';
  END IF;
  INSERT INTO public.crystal_push_subscriptions(user_id,endpoint,subscription,disabled_at,updated_at)
  VALUES((SELECT auth.uid()),v_endpoint,p_subscription,NULL,now())
  ON CONFLICT(endpoint) DO UPDATE SET user_id=EXCLUDED.user_id,subscription=EXCLUDED.subscription,disabled_at=NULL,updated_at=now()
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.investor_register_push_subscription(jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.investor_register_push_subscription(jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_remove_push_subscription(p_endpoint text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  UPDATE public.crystal_push_subscriptions SET disabled_at=now(),updated_at=now()
  WHERE user_id=(SELECT auth.uid()) AND endpoint=p_endpoint AND disabled_at IS NULL;
END;
$$;
REVOKE ALL ON FUNCTION public.investor_remove_push_subscription(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.investor_remove_push_subscription(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_send_general_notification(p_title text,p_body text,p_audience text DEFAULT 'all_investors')
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_id uuid; v_count integer;
BEGIN
  IF NOT public.crystal_is_supa_admin_v2() THEN RAISE EXCEPTION 'Supa Admin permission required'; END IF;
  IF length(trim(coalesce(p_title,''))) NOT BETWEEN 3 AND 120
     OR length(trim(coalesce(p_body,''))) NOT BETWEEN 3 AND 1000
     OR coalesce(p_audience,'')<>'all_investors' THEN
    RAISE EXCEPTION 'Invalid notification details';
  END IF;
  SELECT count(*) INTO v_count FROM public.crystal_push_subscriptions s WHERE s.disabled_at IS NULL;
  INSERT INTO public.crystal_general_notifications(created_by,title,body,audience,queued_count)
  VALUES((SELECT auth.uid()),trim(p_title),trim(p_body),p_audience,v_count)
  RETURNING id INTO v_id;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES((SELECT auth.uid()),'general_investor_notification_queued','notification',v_id::text,jsonb_build_object('queued_count',v_count));
  RETURN jsonb_build_object('notification_id',v_id,'queued_count',v_count);
END;
$$;
REVOKE ALL ON FUNCTION public.admin_send_general_notification(text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_send_general_notification(text,text,text) TO authenticated;



-- ---------------------------------------------------------------------------
-- Investment distribution review and verified manual payout workflow.
-- These definitions add capabilities only; no existing distribution is changed
-- until an authorised administrator deliberately invokes an RPC.
-- ---------------------------------------------------------------------------
ALTER TABLE public.investment_distributions
  ADD COLUMN IF NOT EXISTS provider_reference text,
  ADD COLUMN IF NOT EXISTS payment_confirmation_source text,
  ADD COLUMN IF NOT EXISTS payment_confirmed_at timestamptz;

CREATE OR REPLACE FUNCTION public.crystal_require_admin_mfa()
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF coalesce((SELECT auth.jwt()->>'aal'),'aal1') <> 'aal2' THEN
    RAISE EXCEPTION 'Multi-factor authentication is required';
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.crystal_require_admin_mfa() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.crystal_require_admin_mfa() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_investment_distributions()
RETURNS TABLE(
  id uuid, investor_name text, investor_email text, project_name text, amount numeric,
  currency text, distribution_date date, status text, description text
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT public.crystal_admin_has_permission('distributions') THEN RAISE EXCEPTION 'Distribution permission required'; END IF;
  RETURN QUERY
    SELECT d.id,coalesce(p.full_name,'Investor'),coalesce(u.email,''),coalesce(a.project_name,'Investment'),
      d.amount,d.currency,d.distribution_date,d.status,d.description
    FROM public.investment_distributions d
    LEFT JOIN public.investment_allocations a ON a.id=d.allocation_id
    LEFT JOIN public.investor_profiles p ON p.id=d.investor_id
    LEFT JOIN auth.users u ON u.id=d.investor_id
    ORDER BY d.distribution_date DESC,d.created_at DESC;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_list_investment_distributions() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_investment_distributions() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_update_distribution_status(p_distribution_id uuid,p_status text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_old text; v_amount numeric; v_currency text;
BEGIN
  IF NOT public.crystal_admin_has_permission('distributions') THEN RAISE EXCEPTION 'Distribution permission required'; END IF;
  PERFORM public.crystal_require_admin_mfa();
  IF p_status IS NULL OR p_status NOT IN ('Approved','Cancelled') THEN RAISE EXCEPTION 'Invalid distribution status'; END IF;
  SELECT status,amount,currency INTO v_old,v_amount,v_currency
  FROM public.investment_distributions WHERE id=p_distribution_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Distribution not found'; END IF;
  IF p_status='Approved' AND v_old<>'Draft' THEN RAISE EXCEPTION 'Only Draft distributions can be approved'; END IF;
  IF p_status='Approved' AND (v_amount<=0 OR v_currency<>'KES') THEN RAISE EXCEPTION 'New distribution approvals must be positive KES amounts'; END IF;
  IF p_status='Cancelled' AND v_old NOT IN ('Draft','Approved') THEN RAISE EXCEPTION 'Only Draft or Approved distributions can be cancelled'; END IF;
  UPDATE public.investment_distributions
    SET status=p_status,approved_by=CASE WHEN p_status='Approved' THEN (SELECT auth.uid()) ELSE approved_by END
    WHERE id=p_distribution_id;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES((SELECT auth.uid()),'investment_distribution_status_changed','distribution',p_distribution_id::text,
    jsonb_build_object('previous_status',v_old,'new_status',p_status));
END;
$$;
REVOKE ALL ON FUNCTION public.admin_update_distribution_status(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_update_distribution_status(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_confirm_distribution_payout_manual(
  p_distribution_id uuid,p_provider_reference text,p_confirmation_note text
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_row public.investment_distributions%rowtype; v_now timestamptz:=now();
BEGIN
  IF NOT public.crystal_admin_has_permission('distributions') THEN RAISE EXCEPTION 'Distribution permission required'; END IF;
  PERFORM public.crystal_require_admin_mfa();
  IF length(trim(coalesce(p_provider_reference,'')))<4 OR length(trim(coalesce(p_confirmation_note,'')))<20 THEN
    RAISE EXCEPTION 'Provider reference and independent payment-verification note are required';
  END IF;
  SELECT * INTO v_row FROM public.investment_distributions WHERE id=p_distribution_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Distribution not found'; END IF;
  IF v_row.status<>'Approved' THEN RAISE EXCEPTION 'Only Approved distributions can be manually confirmed'; END IF;
  IF v_row.currency<>'KES' OR v_row.amount<=0 THEN RAISE EXCEPTION 'Only positive KES distributions can be confirmed'; END IF;
  IF EXISTS(SELECT 1 FROM public.investor_ledger_entries l
    WHERE l.source_type='Distribution' AND l.source_id=p_distribution_id AND l.entry_type='Credit'
      AND (l.investor_id<>v_row.investor_id OR l.amount<>v_row.amount OR l.currency<>v_row.currency)) THEN
    RAISE EXCEPTION 'An existing distribution ledger entry conflicts with this payout';
  END IF;
  UPDATE public.investment_distributions SET status='Paid',paid_at=v_now,
    provider_reference=left(trim(p_provider_reference),160),payment_confirmation_source='manual',payment_confirmed_at=v_now
  WHERE id=p_distribution_id AND status='Approved';
  INSERT INTO public.investor_ledger_entries(
    investor_id,source_type,source_id,entry_type,amount,currency,effective_at,description,created_by
  ) VALUES(v_row.investor_id,'Distribution',p_distribution_id,'Credit',v_row.amount,v_row.currency,v_now,
    'Manually verified investment distribution payout',(SELECT auth.uid()))
  ON CONFLICT(source_type,source_id,entry_type) WHERE source_id IS NOT NULL DO NOTHING;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES((SELECT auth.uid()),'investment_distribution_manual_paid','distribution',p_distribution_id::text,
    jsonb_build_object('provider_reference',left(trim(p_provider_reference),160),'confirmation_note',left(trim(p_confirmation_note),1000),
      'amount',v_row.amount,'currency',v_row.currency));
END;
$$;
REVOKE ALL ON FUNCTION public.admin_confirm_distribution_payout_manual(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_confirm_distribution_payout_manual(uuid,text,text) TO authenticated;

-- ---------------------------------------------------------------------------
-- Preserve permanent audit evidence. The website's Clear view controls only
-- the displayed list; it must not archive historical audit rows.
-- Also close the previously confirmed authenticated TRUNCATE grants on legacy
-- tables, because TRUNCATE bypasses row-level security.
-- ---------------------------------------------------------------------------
DO $$
BEGIN
  IF to_regprocedure('public.admin_clear_activity_feed()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.admin_clear_activity_feed() FROM PUBLIC, anon, authenticated, service_role';
  END IF;
  IF to_regclass('public.admin_audit_logs') IS NOT NULL THEN
    EXECUTE 'REVOKE TRUNCATE ON TABLE public.admin_audit_logs FROM PUBLIC, anon, authenticated';
  END IF;
  IF to_regclass('public.admin_memberships') IS NOT NULL THEN
    EXECUTE 'REVOKE TRUNCATE ON TABLE public.admin_memberships FROM PUBLIC, anon, authenticated';
  END IF;
END $$;

-- ---------------------------------------------------------------------------
-- Supa Admin processing controls and system-health summary.
-- Manual review remains enabled; the eight-division allocation path is required.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.crystal_provider_capabilities (
  category text NOT NULL CHECK(category IN ('deposits','withdrawals','allocations','distributions','referral_commissions','refunds','reversals')),
  provider_key text NOT NULL,
  is_active boolean NOT NULL DEFAULT false,
  verified_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(category,provider_key)
);
ALTER TABLE public.crystal_provider_capabilities ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.crystal_provider_capabilities FROM PUBLIC,anon,authenticated;
GRANT SELECT,INSERT,UPDATE,DELETE ON public.crystal_provider_capabilities TO service_role;

CREATE TABLE IF NOT EXISTS public.crystal_transaction_processing_settings (
  category text PRIMARY KEY CHECK(category IN ('deposits','withdrawals','allocations','distributions','referral_commissions','refunds','reversals')),
  automatic_enabled boolean NOT NULL DEFAULT false,
  manual_enabled boolean NOT NULL DEFAULT true,
  updated_by uuid REFERENCES auth.users(id),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK(manual_enabled=true)
);
ALTER TABLE public.crystal_transaction_processing_settings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Supa Admins read processing settings" ON public.crystal_transaction_processing_settings;
CREATE POLICY "Supa Admins read processing settings" ON public.crystal_transaction_processing_settings
  FOR SELECT TO authenticated USING (public.crystal_is_supa_admin_v2());
REVOKE ALL ON public.crystal_transaction_processing_settings FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.crystal_transaction_processing_settings TO authenticated;
GRANT ALL ON public.crystal_transaction_processing_settings TO service_role;
INSERT INTO public.crystal_transaction_processing_settings(category,automatic_enabled,manual_enabled)
VALUES ('deposits',false,true),('withdrawals',false,true),('allocations',true,true),
       ('distributions',false,true),('referral_commissions',false,true),('refunds',false,true),('reversals',false,true)
ON CONFLICT(category) DO NOTHING;

CREATE OR REPLACE FUNCTION public.admin_get_transaction_processing_settings()
RETURNS TABLE(category text,automatic_enabled boolean,manual_enabled boolean,provider_ready boolean)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT public.crystal_is_supa_admin_v2() THEN RAISE EXCEPTION 'Supa Admin permission required'; END IF;
  RETURN QUERY SELECT s.category,s.automatic_enabled,s.manual_enabled,
    (s.category='allocations' OR EXISTS(
      SELECT 1 FROM public.crystal_provider_capabilities p
      WHERE p.category=s.category AND p.is_active=true AND p.verified_at>now()-interval '24 hours'
    ))
  FROM public.crystal_transaction_processing_settings s ORDER BY s.category;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_transaction_processing_settings() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_transaction_processing_settings() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_set_transaction_processing_modes(p_category text,p_automatic_enabled boolean,p_manual_enabled boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_ready boolean;
BEGIN
  IF NOT public.crystal_is_supa_admin_v2() THEN RAISE EXCEPTION 'Supa Admin permission required'; END IF;
  PERFORM public.crystal_require_admin_mfa();
  IF p_category IS NULL OR p_category NOT IN ('deposits','withdrawals','allocations','distributions','referral_commissions','refunds','reversals') THEN
    RAISE EXCEPTION 'Unsupported transaction category';
  END IF;
  IF p_automatic_enabled IS NULL OR p_manual_enabled IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Manual verification must remain enabled';
  END IF;
  IF p_category='allocations' AND p_automatic_enabled IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'The eight-division allocation workflow must remain enabled';
  END IF;
  SELECT EXISTS(SELECT 1 FROM public.crystal_provider_capabilities p
    WHERE p.category=p_category AND p.is_active=true AND p.verified_at>now()-interval '24 hours') INTO v_ready;
  IF p_automatic_enabled AND p_category<>'allocations' AND NOT v_ready THEN
    RAISE EXCEPTION 'Automatic processing requires a verified provider';
  END IF;
  INSERT INTO public.crystal_transaction_processing_settings(category,automatic_enabled,manual_enabled,updated_by,updated_at)
  VALUES(p_category,p_automatic_enabled,true,(SELECT auth.uid()),now())
  ON CONFLICT(category) DO UPDATE SET automatic_enabled=EXCLUDED.automatic_enabled,manual_enabled=true,
    updated_by=EXCLUDED.updated_by,updated_at=now();
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES((SELECT auth.uid()),'transaction_processing_modes_changed','processing_setting',p_category,
    jsonb_build_object('automatic_enabled',p_automatic_enabled,'manual_enabled',true,'provider_ready',v_ready));
END;
$$;
REVOKE ALL ON FUNCTION public.admin_set_transaction_processing_modes(text,boolean,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_set_transaction_processing_modes(text,boolean,boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_get_system_health()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_result jsonb; v_mpesa boolean:=false; v_distribution boolean:=false; v_auto text[]:=ARRAY[]::text[];
BEGIN
  IF NOT public.crystal_admin_has_permission('system_health') THEN RAISE EXCEPTION 'System health permission required'; END IF;
  SELECT EXISTS(SELECT 1 FROM public.crystal_provider_capabilities p
    WHERE p.category='deposits' AND p.provider_key='mpesa' AND p.is_active=true AND p.verified_at>now()-interval '24 hours') INTO v_mpesa;
  SELECT EXISTS(SELECT 1 FROM public.crystal_provider_capabilities p
    WHERE p.category='distributions' AND p.is_active=true AND p.verified_at>now()-interval '24 hours') INTO v_distribution;
  SELECT coalesce(array_agg(s.category ORDER BY s.category),ARRAY[]::text[])
    INTO v_auto FROM public.crystal_transaction_processing_settings s WHERE s.automatic_enabled=true;
  SELECT jsonb_build_object(
    'database_time',now(),
    'last_kes_accrual_date',(SELECT max(a.accrual_date) FROM public.investment_daily_accruals a WHERE a.currency='KES'),
    'pending_deposit_requests',(SELECT count(*) FROM public.deposit_requests d WHERE lower(d.status) IN ('pending','submitted','under review','under_review')),
    'pending_withdrawal_requests',(SELECT count(*) FROM public.withdrawal_requests w WHERE lower(w.status) IN ('pending','submitted','under review','under_review','processing')),
    'approved_unposted_deposit_count',(SELECT count(*) FROM public.deposit_requests d WHERE lower(d.status)='approved' AND NOT EXISTS(
      SELECT 1 FROM public.investor_ledger_entries l WHERE l.source_type='Deposit' AND l.source_id=d.id AND l.entry_type='Credit')),
    'approved_unposted_withdrawal_count',(SELECT count(*) FROM public.withdrawal_requests w WHERE lower(w.status)='approved' AND NOT EXISTS(
      SELECT 1 FROM public.investor_ledger_entries l WHERE l.source_type='Withdrawal' AND l.source_id=w.id AND l.entry_type='Debit')),
    'active_divisions',(SELECT count(*) FROM public.investment_opportunities o WHERE o.status='Active' AND o.currency='KES'),
    'active_admin_count',(SELECT count(*) FROM public.crystal_admin_memberships m WHERE m.is_active=true),
    'legacy_admin_membership_count',(SELECT count(*) FROM public.admin_memberships m WHERE m.status='Active'),
    'kyc_bucket_private',EXISTS(SELECT 1 FROM storage.buckets b WHERE b.id='investor-documents' AND b.public=false),
    'deposit_approval_paused',to_regprocedure('public.admin_review_financial_request_v2(text,uuid,text,text)') IS NULL,
    'withdrawal_payout_paused',to_regprocedure('public.admin_confirm_withdrawal_payout_manual(uuid,text,text)') IS NULL,
    'allocation_mutations_paused',to_regprocedure('public.admin_review_financial_request_v2(text,uuid,text,text)') IS NULL,
    'mpesa_provider_ready',v_mpesa,
    'distribution_provider_ready',v_distribution,
    'automatic_categories_enabled',to_jsonb(v_auto)
  ) INTO v_result;
  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_system_health() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_system_health() TO authenticated;

-- Let the investor UI know whether the complete reserve/review/verified-payout
-- workflow is available. This reports readiness only; it does not submit money.
CREATE OR REPLACE FUNCTION public.investor_get_withdrawal_workflow_status()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT (SELECT auth.uid()) IS NOT NULL
    AND to_regprocedure('public.investor_submit_withdrawal_v2(numeric,text,jsonb)') IS NOT NULL
    AND to_regprocedure('public.admin_review_financial_request_v2(text,uuid,text,text)') IS NOT NULL
    AND to_regprocedure('public.admin_confirm_withdrawal_payout_manual(uuid,text,text)') IS NOT NULL
    AND to_regprocedure('public.admin_cancel_approved_withdrawal(uuid,text)') IS NOT NULL;
$$;
REVOKE ALL ON FUNCTION public.investor_get_withdrawal_workflow_status() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.investor_get_withdrawal_workflow_status() TO authenticated;


-- Publish the new realtime tables only after all have been created.
DO $$
BEGIN
  IF EXISTS(SELECT 1 FROM pg_publication WHERE pubname='supabase_realtime') THEN
    IF NOT EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='crystal_support_thread_messages') THEN
      EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.crystal_support_thread_messages';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='crystal_site_traffic_events') THEN
      EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.crystal_site_traffic_events';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='crystal_auth_activity_events') THEN
      EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.crystal_auth_activity_events';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='crystal_transaction_processing_settings') THEN
      EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.crystal_transaction_processing_settings';
    END IF;
  END IF;
END $$;
