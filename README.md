# Enkaji

A responsive Flutter application for discovering affordable nearby stays with a swipe-first interface. Public inventory is loaded from approved Supabase listings.

## Run locally

```shell
flutter pub get
flutter run --dart-define-from-file=supabase.local.json
```

For web, run `flutter run -d chrome --dart-define-from-file=supabase.local.json`.
The ignored `supabase.local.json` contains this checkout's Supabase URL and
public publishable key. To recreate it in another checkout, use:

```json
{
  "SUPABASE_URL": "https://your-project-ref.supabase.co",
  "SUPABASE_ANON_KEY": "your-public-publishable-key"
}
```

Never put a Supabase `service_role` or secret key in the Flutter app.

## Supabase setup

Email/password sign-up, sign-in, and password reset use Supabase Auth. Host
listing submissions are stored in Supabase and remain pending until approved;
guest discovery only reads approved database listings. Apply
[`supabase/migrations/202612090001_enkaji_listings.sql`](./supabase/migrations/202612090001_enkaji_listings.sql)
in the Supabase SQL Editor (or with the Supabase CLI) before using host
submissions or remote listings. Without the migration, those database requests
will return an error.

**Important:** putting the project URL and public key in `supabase.local.json`
only connects the running app to your Supabase project. It does not create or
update tables, policies, storage buckets, or functions in the hosted dashboard.
The SQL migration files in this repository must be applied to that project
separately. For a fresh project, apply migrations in filename order:

1. `supabase/migrations/202612090001_enkaji_listings.sql`
2. `supabase/migrations/202612090002_enkaji_secure_listings_and_booking_activity.sql`
3. `supabase/migrations/202612100001_kenya_demo_listings.sql`

Migration 003 adds 50 clearly marked fictional demo stays in locations across
Kenya, with illustrative Unsplash photos and prices in Kenyan shillings. It has
been applied to the Supabase project connected by `supabase.local.json`. Demo
listings have no owner or contact details and are not real, available rentals.

For a fresh project, open **SQL Editor**, create a query, paste the full
contents of each migration in order, and run it. Do not expose a service-role
key in the Flutter app. Migrations 001 and 002 were already present in the
connected project; migration 003 has now been applied.

To grant reviewer access, a trusted project owner can add a signed-up user's
auth UUID in the SQL Editor. The same trusted context can approve submissions:

```sql
insert into public.listing_moderators (user_id)
values ('AUTH_USER_UUID');

update public.properties
set status = 'approved'
where id = 'LISTING_UUID';
```

Moderator management must remain outside the client app. A reviewer dashboard
and server-side identity verification are still needed before production.

## Features

- Tinder-style property discovery with save, pass, instant-details, and undo actions
- Timed photos on discovery cards and the stay detail gallery
- Desktop keyboard controls: left/right/up arrows and Ctrl/Cmd+Z to rewind
- Filters for nightly budget and search radius, with location permission support
- Browse approved Supabase stays with a single image per card, text search, sorting, host contact handoffs, details, and booking activity
- Stay details with a photo gallery, amenities, host information, area preview, Google Maps directions, and itemized pricing
- In-app Google Map centered on each stay, optional current-location recentering, and turn-by-turn handoff to Google Maps
- A guest profile with editable demo contact details, saved-stay stats, and travel preferences
- Profile host tools with a Supabase-backed listing submission form and review status
- Supabase Storage uploads for listing photos, with authenticated owner-folder policies
- Reviewer-only listing approval/rejection through a database-enforced review function
- Host inquiry inbox with host-only booking confirmation; affiliate clicks remain unconfirmed
- Supabase email/password sign-up, sign-in, and password reset
- Responsive Supabase sign-in/sign-up UI with a bundled Lottie animation
- A local-only conversation demo with an explicit notice that messages are not delivered
- Saved stays with removal and a price/distance comparison
- Booking handoff with date/guest selection, an estimated cost breakdown, prefilled WhatsApp inquiries or host calls, and affiliate checkout deep links when configured
- Account-scoped Supabase booking activity; a contact or affiliate handoff is never labeled confirmed by itself
- Responsive bottom navigation on smaller screens and a side navigation rail on wide screens

Public inventory is loaded only from approved Supabase rows; no hard-coded demo stays are merged into guest discovery. Listings, images, prices, coordinates, host contacts, and affiliate checkout URLs still require host verification before launch. Host submissions are associated with the signed-in Supabase user. Hosts can edit pending submissions but cannot set the listing status; only accounts inserted into `listing_moderators` can approve/reject through the guarded database function. Public listing reads return approved rows only. Uploaded photos use the private `enkaji-property-photos` bucket, restricted to authenticated uploads into the owner's pending-listing folder, with a 10 MB limit and JPEG/PNG/WebP content types. Guests receive time-limited signed URLs only for approved listings; owners and reviewers can view photos for their listings. The bucket policy and tables are created by migration 002. Add reviewer UUIDs only from a trusted Supabase admin context; do not expose service-role credentials in the client. Configure `hostPhoneE164` with a verified host number for WhatsApp/call handoff and `affiliateBookingUrl` with a verified HTTPS partner checkout URL. Templates may use `{checkin}`, `{checkout}`, `{guests}`, and `{nights}`. Handoffs are recorded to the signed-in user's activity before opening the external app. A host may mark a direct host inquiry confirmed only after independently agreeing availability and final terms with the guest. Affiliate clicks remain unconfirmed until a trusted partner callback is implemented; no such callback or payment integration exists yet. The app does not check availability, collect payment, process cancellations/refunds, or guarantee a booking. Previous local demo trip records are not imported as reservations. Google OAuth and in-app messaging remain unintegrated. The Google Maps key shared during setup must be revoked/rotated in Google Cloud and any replacement restricted by platform, origin, API, and quota; do not commit keys. Location access is optional; the discovery screen starts centered on Nairobi,
Kenya, and users can search near their current location by granting permission.

## Structure

- `lib/core/`: theme, router, and geographic/price utilities
- `lib/features/`: discovery, property details, saved stays, and booking
- `lib/shared/`: listing model and reusable UI components
