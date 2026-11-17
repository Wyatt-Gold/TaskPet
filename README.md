Contributions:
Wyatt Golden - Built the Settings screen, added Calendar Sync, added Rings feature.

Gayatri Nunna - Designed Base function for tasks list and added delete feature

Taylor Johnson - Created Shop screen, added the purchasing functionality, created the feed screen and did the functionality for it, and connected the points from tasks to the shop.

Saraya Patel - Designed the Pet/Home screen, added the walk screen with pedometer functionality, added the bath screen with shake-to-bathe functionality, and firebase connections for both

Differences: 
There is no deviation from the beta. If anything, we are ahead in how much we have done. From here on out,
it will mainly just be fixing bugs and polishing things up. We also need to get profile pictures figured out,
as that proved to be more challenging than expected, so it is being pushed to final release. We have
been given code to do so, but it is taking more time to implement than expected.

Update: profile pictures are now implemented. Tapping the avatar in Settings lets you pick a photo,
which is uploaded to UTCS web space by `server/upload.php` (deployed to `~wyatt/public_html/eoy/`)
and its URL is saved in the user's Firestore `photoURL` field.

