import { serve } from '../_shared/http.ts';
import { supabaseDb } from '../_shared/supabase_db.ts';
import { handleCommit } from '../_shared/handlers.ts';

const db = supabaseDb();
serve((req) => handleCommit(db, req));
