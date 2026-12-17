# TRAP MASTER - Online setup (Phase 17)

Eta ekbar korlei hobe. Pura jinish free (Supabase er free plan). Game er code ager moto thakbe, sudhu 2 ta jinish boshate hobe: **Project URL** ar **anon key**.

Jodi eta na koro, game ager moto offline cholbe (kono jhamela hobe na). Online screen e likha thakbe "Online is not set up".

---

## Step 1: Supabase account ar project

1. https://supabase.com e jao, **Start your project** > GitHub ba email diye account kholo.
2. **New project** chapo.
   - Name: `trapmaster`
   - Database Password: ekta shokto password dao ar **kothao likhe rakho** (eta game e lagbe na, kintu hariye gele dorkar hote pare).
   - Region: tomar kache ja (jemon *Singapore*).
3. 1-2 minute opekkha koro, project toiri hobe.

## Step 2: Database toiri (SQL)

1. Bam dike **SQL Editor** > **New query**.
2. Project er `supabase/schema.sql` file ta khule **shob text copy** kore paste koro > **Run** chapo. Niche "Success" dekhabe.
3. Abar **New query** > `supabase/level_limits.sql` er shob text paste koro > **Run**.

(Pore game update hole notun `schema.sql` ekhane abar Run korte paro. Ager data muche jabe na.)

## Step 3: Login system

1. **Authentication** > **Sign In / Providers** > **Email** chalu ache kina dekho.
2. Shohoj korte: **Confirm email** bondho (OFF) korte paro. Tahole account khulei khela jay.
   Chalu rakhle player ke ekta email confirm korte hobe (game seta bole dey).
3. Password reset: **Authentication** > **URL Configuration** e *Site URL* e tomar project URL boshaw.

## Step 4: Duita key niye game e boshano

1. **Project Settings** (gear) > **API** (ba **Data API**).
2. Duita jinish copy koro:
   - **Project URL** (`https://xxxxxxxx.supabase.co`)
   - **anon public** key (lomba text, `eyJ...` diye shuru)
3. Project er `data/online_config.json` file e boshao:

```json
{
  "url": "https://xxxxxxxx.supabase.co",
  "anon_key": "eyJ......"
}
```

4. GitHub e commit koro, build cholbe. Build er check ta **service_role key** dhorle build fail korbe (eta nirapotta).

> **GURUTTOPURNO:** shudhu **anon** key dao. **service_role** key (secret) kokhono game e, GitHub e, ba amake pathabe na. Oi key diye shob database khola jay.

## Step 5: Test

1. Game e **Leaderboard** > **ACCOUNT** > email, password, nam dao > **CREATE ACCOUNT**.
2. Ekta level khelo ar shesh koro. "You are number 1" notification asbe.
3. **Leaderboard** > **LEVEL** tab e tomar time dekhabe.
4. Onno phone e sign in kore **LOAD FROM CLOUD** diye progress niye dekho.

## Kichu ki ki kora jay (Supabase dashboard > SQL Editor)

```sql
-- shondehojonok run gulo (game "flagged" kore rakhe, board e dekhay na)
select id, user_id, level, time_ms, reason, created_at from run_log where status = 'flagged' order by id desc;

-- thik mone hole board e tulo
select public.approve_run(123);        -- 123 = oi run er id

-- keu cheat korle tar account bondho
update profiles set banned = true where name = 'PlayerName';

-- report hoye lukano level gulo
select id, name, reports from shared_levels where hidden;

-- level abar dekhano ba muche felo
update shared_levels set hidden = false, reports = 0 where id = '...';
delete from shared_levels where id = '...';
```

## Sotorko kotha

- **Free plan:** Supabase free project 1 shaptaho keu na dhukle **pause** hoy (dashboard theke ek click e abar chalu hoy). Game release er por paid plan (mashe prai 25 dollar) nite paro.
- **Cheating:** score er shathe game er run record jay, server shomoy, jaygay mile ki na dekhe. Eta shohoj cheat atkay, kintu 100% noy. Shondehojonok score hide hoye thake, tumi upore er moto dekhe approve korte paro.
- **Play Store:** online account thakle **Privacy Policy** lagbe (email jomа thake). Game e **DELETE MY ACCOUNT** button ache (Google eta chay). Phase 20 e eta niye kaj korbo.
- Game er 41-100 level toiri hole: `tools/make_online_limits.py` e solver time boshiye script chalaw ar notun `level_limits.sql` Run koro.
